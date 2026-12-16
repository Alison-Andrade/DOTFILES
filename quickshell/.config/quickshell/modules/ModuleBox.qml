import QtQuick
import QtQuick.Shapes

Shape {
    id: root

    default property alias content: contentItem.data
    property int padding: 8

    // Mede o tamanho natural, sem depender das posições calculadas por anchors.
    readonly property real naturalContentWidth: {
        let result = 0
        for (const child of contentItem.children) {
            result = Math.max(result, child.implicitWidth)
        }
        return result
    }
    property real contentW: naturalContentWidth + padding * 2
    property real contentH: 28

    implicitWidth: contentW + (cornerRadius * 2)
    implicitHeight: contentH
    
    // Raio dos cantos da curva
    property real cornerRadius: 6

    property color currentColor: Theme.backgroundColor

    Behavior on currentColor {
        ColorAnimation {
            duration: 150
        }
    }

    // As curvas são suavizadas sem recriar uma textura a cada redimensionamento.
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: root.currentColor
        strokeColor: "transparent"

        // Ponto inicial: canto superior esquerdo (preso ao topo)
        startX: 0
        startY: 0

        // 1. Curva côncava descendo do topo
        PathQuad { 
            x: root.cornerRadius
            y: root.cornerRadius
            controlX: root.cornerRadius
            controlY: 0 
        }

        // 2. Linha vertical esquerda
        PathLine { 
            x: root.cornerRadius
            y: root.contentH - root.cornerRadius
        }

        // 3. Canto inferior esquerdo (convexo)
        PathQuad { 
            x: root.cornerRadius * 2
            y: root.contentH 
            controlX: root.cornerRadius
            controlY: root.contentH 
        }

        // 4. Linha horizontal da base
        PathLine { 
            x: root.contentW
            y: root.contentH 
        }

        // 5. Canto inferior direito (convexo)
        PathQuad { 
            x: root.contentW + root.cornerRadius
            y: root.contentH - root.cornerRadius
            controlX: root.contentW + root.cornerRadius
            controlY: root.contentH 
        }

        // 6. Linha vertical direita
        PathLine { 
            x: root.contentW + root.cornerRadius
            y: root.cornerRadius
        }

        // 7. Curva côncava subindo para o topo
        PathQuad { 
            x: root.contentW + (root.cornerRadius * 2)
            y: 0 
            controlX: root.contentW + root.cornerRadius
            controlY: 0 
        }

        // Fechamento do caminho
        PathLine { x: 0; y: 0 }
    }

    Item {
        id: contentItem
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.leftMargin: root.cornerRadius + root.padding
        
        width: Math.max(0, root.contentW - root.padding * 2)
        clip: true
    }
}
