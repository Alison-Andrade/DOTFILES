pragma Singleton

import QtQuick

// Elo entre o módulo de volume da barra e a pílula (VolumeOsd): a barra avisa
// quando ela mesma muda o volume, e a pílula ignora essas mudanças. Guarda
// também o que os dois (e o mixer) mostram em comum, como o ícone do volume.
QtObject {
    // Momento (ms) da última mudança feita pela barra.
    property real lastBarChange: 0

    function markBarChange() {
        lastBarChange = Date.now()
    }

    // O PipeWire confirma a mudança de forma assíncrona; esta janela cobre a demora.
    function changedByBar() {
        return Date.now() - lastBarChange < 500
    }

    function iconFor(vol, isMuted) {
        if (isMuted || vol === 0) return ""
        if (vol < 0.25) return ""
        if (vol < 0.6) return ""
        return ""
    }
}
