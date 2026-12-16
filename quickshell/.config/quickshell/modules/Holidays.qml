pragma Singleton
import QtQuick

// Feriados nacionais brasileiros, calculados localmente (sem rede).
// optional: true => ponto facultativo (Carnaval, Corpus Christi).
QtObject {
    id: root

    property var _cache: ({})

    function _key(year, month, day) {
        return year * 10000 + month * 100 + day
    }

    // Domingo de Páscoa (algoritmo de Meeus/Jones/Butcher, calendário gregoriano)
    function easter(year) {
        const a = year % 19
        const b = Math.floor(year / 100)
        const c = year % 100
        const d = Math.floor(b / 4)
        const e = b % 4
        const f = Math.floor((b + 8) / 25)
        const g = Math.floor((b - f + 1) / 3)
        const h = (19 * a + b - d - g + 15) % 30
        const i = Math.floor(c / 4)
        const k = c % 4
        const l = (32 + 2 * e + 2 * i - h - k) % 7
        const m = Math.floor((a + 11 * h + 22 * l) / 451)
        const month = Math.floor((h + l - 7 * m + 114) / 31)
        const day = ((h + l - 7 * m + 114) % 31) + 1
        return new Date(year, month - 1, day, 12)
    }

    function forYear(year) {
        if (root._cache[year]) return root._cache[year]

        const map = {}
        const add = (month, day, name, optional) => {
            map[root._key(year, month, day)] = { name: name, optional: !!optional }
        }
        const addFromEaster = (offset, name, optional) => {
            const e = root.easter(year)
            const d = new Date(e.getFullYear(), e.getMonth(), e.getDate() + offset, 12)
            map[root._key(d.getFullYear(), d.getMonth() + 1, d.getDate())] = { name: name, optional: !!optional }
        }

        add(1, 1, "Confraternização Universal")
        addFromEaster(-48, "Carnaval", true)
        addFromEaster(-47, "Carnaval", true)
        addFromEaster(-2, "Sexta-feira Santa")
        add(4, 21, "Tiradentes")
        add(5, 1, "Dia do Trabalho")
        addFromEaster(60, "Corpus Christi", true)
        add(9, 7, "Independência do Brasil")
        add(10, 12, "Nossa Senhora Aparecida")
        add(11, 2, "Finados")
        add(11, 15, "Proclamação da República")
        if (year >= 2024) add(11, 20, "Consciência Negra")
        add(12, 25, "Natal")
        add(10, 29, "Aniversário de João Câmara") // feriado municipal
        add(12, 08, "Dia de Nossa Senhora Mãe dos Homens") // feriado municipal

        root._cache[year] = map
        return map
    }

    // Retorna { name, optional } ou null
    function holidayAt(date) {
        const year = date.getFullYear()
        return root.forYear(year)[root._key(year, date.getMonth() + 1, date.getDate())] || null
    }
}
