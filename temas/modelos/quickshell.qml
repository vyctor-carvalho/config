// Gerado pelo comando `tema`: edite o modelo em ~/.config/temas/modelos/quickshell.qml
pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property color primaria: "{{primaria}}"
    readonly property color secundaria: "{{secundaria}}"
    readonly property color terciaria: "{{terciaria}}"
    readonly property color texto: "{{texto}}"
    readonly property color apagado: "{{apagado}}"
    readonly property color fundo: "{{cor0}}"
    readonly property color superficie: "{{superficie}}"
    readonly property color borda: "{{borda}}"
    readonly property color selecao: "{{selecao}}"
    readonly property color critico: "{{cor1}}"
    readonly property color aviso: "{{cor3}}"

    readonly property string fonte: "Ubuntu Sans"
    readonly property string icones: "JetBrainsMono Nerd Font"

    // Cor com transparência (0 = invisível, 1 = sólida)
    function alfa(cor, a) {
        return Qt.rgba(cor.r, cor.g, cor.b, a)
    }
}
