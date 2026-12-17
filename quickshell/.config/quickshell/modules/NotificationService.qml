pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// Servidor de notificações do shell (no lugar do dunst). Guarda o histórico,
// decide o que vira popup e controla o modo "não perturbe".
Singleton {
    id: root

    property int maxPopups: 4
    // Notificações críticas ficam na tela até serem fechadas; as demais somem sozinhas.
    property int normalTimeout: 6000
    property int lowTimeout: 4000

    // Mais recentes primeiro.
    readonly property var history: server.trackedNotifications.values.slice().reverse()
    readonly property int count: server.trackedNotifications.values.length
    property var popups: []
    property alias unread: persist.unread
    // A central (menu da barra) aberta zera as não lidas e não acumula novas.
    property bool centerOpen: false
    property alias dnd: persist.dnd
    // Hora de chegada (ms) de cada notificação, pelo id.
    readonly property var receivedAt: {
        try {
            return JSON.parse(persist.receivedAtJson)
        } catch (e) {
            return {}
        }
    }

    onCenterOpenChanged: if (centerOpen) root.unread = 0

    PersistentProperties {
        id: persist
        reloadableId: "notificationService"
        property bool dnd: false
        property int unread: 0
        // Em JSON porque só tipos simples sobrevivem às recargas, como as notificações.
        property string receivedAtJson: "{}"
    }

    NotificationServer {
        id: server

        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: notification => root.receive(notification)
    }

    function receive(n) {
        // Sem "tracked", o servidor descarta a notificação (inclusive as que voltam de uma recarga).
        n.tracked = true

        // Ao recarregar o shell, as notificações guardadas chegam de novo: só voltam ao histórico.
        if (n.lastGeneration) {
            n.closed.connect(() => root.forget(n))
            return
        }

        // Uma notificação que substitui outra chega com o mesmo id: só volta a aparecer.
        const replacing = root.receivedAt[n.id] !== undefined
        root.setReceivedAt(n.id, Date.now())

        if (!replacing) {
            n.closed.connect(() => root.forget(n))
            if (!n.transient && !root.centerOpen) root.unread += 1
        }

        if (root.dnd && n.urgency !== NotificationUrgency.Critical) {
            if (n.transient) n.expire()
            return
        }

        const next = [n].concat(root.popups.filter(p => p !== n))
        // Popups que saem pelo limite continuam no histórico, menos os transitórios.
        for (const old of next.slice(root.maxPopups)) {
            if (old.transient) old.expire()
        }
        root.popups = next.slice(0, root.maxPopups)
    }

    function popupTimeout(n) {
        if (!n || n.urgency === NotificationUrgency.Critical) return 0
        // expireTimeout vem em ms (o -t do notify-send); zero ou negativo é o padrão do servidor.
        if (n.expireTimeout > 0) return Math.max(2000, Math.min(30000, n.expireTimeout))
        return n.urgency === NotificationUrgency.Low ? root.lowTimeout : root.normalTimeout
    }

    // Tira da tela sem apagar do histórico.
    function hidePopup(n) {
        if (!root.popups.includes(n)) return
        root.popups = root.popups.filter(p => p !== n)
        if (n.transient) n.expire()
    }

    // Chamado quando a notificação é fechada, por aqui ou pelo próprio aplicativo.
    function forget(n) {
        root.popups = root.popups.filter(p => p !== n)
        root.setReceivedAt(n.id, undefined)
    }

    function setReceivedAt(id, time) {
        const times = Object.assign({}, root.receivedAt)
        if (time === undefined) delete times[id]
        else times[id] = time
        persist.receivedAtJson = JSON.stringify(times)
    }

    function dismiss(n) {
        n?.dismiss()
    }

    function clearAll() {
        for (const n of server.trackedNotifications.values.slice()) n.dismiss()
        root.unread = 0
    }

    function toggleDnd() {
        root.dnd = !root.dnd
        if (root.dnd) {
            for (const n of root.popups.filter(p => p.urgency !== NotificationUrgency.Critical))
                root.hidePopup(n)
        }
    }

    function defaultAction(n) {
        return n?.actions.find(a => a.identifier === "default") ?? null
    }

    function invoke(n, action) {
        if (!n || !action) return
        action.invoke()
        // Sem "resident", a notificação termina ao executar uma ação.
        if (!n.resident && n.tracked) n.dismiss()
    }

    // Clique no corpo: executa a ação padrão; sem ela, só tira o popup da tela.
    function activate(n) {
        const action = root.defaultAction(n)
        if (action) root.invoke(n, action)
        else root.hidePopup(n)
    }

    function timeText(n) {
        const time = n ? root.receivedAt[n.id] : undefined
        return time ? Qt.formatTime(new Date(time), "hh:mm") : ""
    }

    function iconSource(n) {
        for (const name of [n?.image, n?.appIcon]) {
            const source = root.resolveIcon(name)
            if (source) return source
        }
        const entry = n?.desktopEntry ? DesktopEntries.heuristicLookup(n.desktopEntry) : null
        return entry?.icon ? root.resolveIcon(entry.icon) : ""
    }

    function resolveIcon(name) {
        if (!name) return ""
        if (name.startsWith("/")) return "file://" + name
        if (name.includes("://")) return name
        return Quickshell.iconPath(name, true)
    }
}
