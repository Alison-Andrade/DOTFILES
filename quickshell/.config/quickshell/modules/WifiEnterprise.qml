pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls

Item {
    id: root
    required property var controller
    readonly property bool saved: !!controller.enterpriseProfile?.uuid
    readonly property bool supported: controller.enterpriseProfile?.supported ?? false
    property bool advanced: false
    implicitHeight: Math.min(form.implicitHeight, 340)

    function clearPassword() { password.clear() }
    function reset() {
        identity.clear()
        password.clear()
        anonymousIdentity.clear()
        domain.clear()
        caCert.clear()
        eap.currentIndex = 0
        phase2.currentIndex = 0
        caMode.currentIndex = 0
        advanced = false
    }
    function loadProfile(profile) {
        identity.text = profile.identity || ""
        eap.currentIndex = profile.eap === "ttls" ? 1 : 0
        if (visible) {
            if (identity.text) password.forceActiveFocus()
            else identity.forceActiveFocus()
        }
    }
    function submit() {
        if (!identity.text.trim() || !password.text || controller.busy || !supported) return
        controller.connectEnterprise({
            identity: identity.text.trim(), password: password.text,
            eap: eap.currentIndex === 0 ? "peap" : "ttls",
            phase2: phase2.currentText.toLowerCase(), anonymousIdentity: anonymousIdentity.text,
            domain: domain.text, caMode: ["system", "file", "none"][caMode.currentIndex], caCert: caCert.text
        })
    }

    component Label: Text {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        color: Theme.foregroundColor
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 2
    }
    component Field: Controls.TextField {
        Layout.fillWidth: true
        implicitHeight: 32
        color: Theme.foregroundColor
        placeholderTextColor: Qt.alpha(Theme.foregroundColor, 0.6)
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 2
        selectByMouse: true
        background: Rectangle {
            radius: 4
            color: "transparent"
            border.color: parent.activeFocus ? Theme.foregroundColor : Theme.hoverColor
        }
    }
    component Selector: Controls.ComboBox {
        Layout.fillWidth: true
        implicitHeight: 32
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 2
        palette.buttonText: Theme.foregroundColor
        palette.text: Theme.foregroundColor
        palette.button: Theme.hoverColor
        palette.base: Theme.backgroundColor
        palette.window: Theme.backgroundColor
        palette.windowText: Theme.foregroundColor
        palette.highlight: Theme.hoverColor
    }
    component Button: Controls.Button {
        implicitHeight: 28
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 2
        palette.buttonText: Theme.foregroundColor
        palette.button: Theme.hoverColor
    }

    Flickable {
        id: scroll
        anchors.fill: parent
        contentHeight: form.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Controls.ScrollBar.vertical: Controls.ScrollBar { }

        ColumnLayout {
            id: form
            width: scroll.width - 10
            spacing: 8

            Label { text: "802.1X · " + (root.controller.selectedNetwork?.name || "Rede oculta") }
            Label {
                visible: root.controller.enterpriseLoading
                text: "Consultando o perfil salvo…"
            }
            Label {
                visible: !!root.controller.enterpriseProfile && !root.supported
                text: "Este método EAP requer o gerenciador de conexões do sistema."
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.supported
                spacing: 8

                Field {
                    id: identity
                    objectName: "wifiIdentityInput"
                    placeholderText: "Identidade (usuário@instituição)"
                    onAccepted: password.forceActiveFocus()
                }
                Field {
                    id: password
                    objectName: "wifiEnterprisePasswordInput"
                    placeholderText: "Senha da instituição"
                    echoMode: TextInput.Password
                    onAccepted: root.submit()
                }
                Label {
                    visible: root.saved
                    text: "Método EAP e certificados mantidos do perfil salvo."
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: !root.saved
                    spacing: 8
                    Label { text: "Método EAP" }
                    Selector {
                        id: eap
                        objectName: "wifiEapMethod"
                        model: ["PEAP", "TTLS"]
                    }
                    Label { text: "Autenticação interna" }
                    Selector {
                        id: phase2
                        objectName: "wifiPhase2Method"
                        model: eap.currentIndex === 0 ? ["MSCHAPV2", "GTC"]
                            : ["MSCHAPV2", "PAP", "CHAP", "MSCHAP", "GTC"]
                    }
                    Button {
                        text: root.advanced ? "Ocultar opções" : "Certificado e opções"
                        onClicked: root.advanced = !root.advanced
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.advanced
                        spacing: 8
                        Field { id: anonymousIdentity; placeholderText: "Identidade anônima (opcional)" }
                        Field { id: domain; placeholderText: "Domínio do servidor da instituição" }
                        Label { text: "Certificado CA" }
                        Selector {
                            id: caMode
                            objectName: "wifiCaMode"
                            model: ["Certificados do sistema", "Arquivo da instituição", "Sem validar certificado"]
                        }
                        Field {
                            id: caCert
                            visible: caMode.currentIndex === 1
                            placeholderText: "/caminho/certificado-ca.pem"
                        }
                        Label {
                            visible: caMode.currentIndex === 2
                            text: "Sem validação, um ponto de acesso falso pode capturar suas credenciais."
                            color: Theme.dangerColor
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Button {
                    text: "Gerenciador"
                    enabled: !root.controller.busy && !root.controller.demoMode
                    onClicked: root.controller.editEnterpriseProfile()
                }
                Item { Layout.fillWidth: true }
                Button {
                    text: "Cancelar"
                    onClicked: root.controller.cancelPassword()
                }
                Button {
                    objectName: "wifiEnterpriseConnectButton"
                    text: "Conectar"
                    visible: root.supported
                    enabled: !!identity.text.trim() && password.text.length > 0
                        && !root.controller.busy && (root.saved || caMode.currentIndex !== 1 || !!caCert.text.trim())
                    onClicked: root.submit()
                }
            }
        }
    }
}
