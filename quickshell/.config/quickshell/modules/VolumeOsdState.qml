pragma Singleton

import QtQuick

// Elo entre o módulo de volume da barra e a pílula (VolumeOsd): a barra avisa
// quando ela mesma muda o volume, e a pílula ignora essas mudanças.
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
}
