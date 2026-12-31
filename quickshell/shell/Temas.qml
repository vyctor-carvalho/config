// Seletor de tema (SUPER + T): o conteúdo (TemasConteudo.qml) numa janela no
// centro da tela. Esc/q cancelam, Enter aplica. O mesmo conteúdo está no menu
// central (SUPER + Espaço).
//   quickshell -c shell ipc call temas toggle
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: tem

    property bool aberto: false
    function abrir() { aberto = true }
    function fechar() { aberto = false }

    IpcHandler {
        target: "temas"
        function toggle(): void { tem.aberto ? tem.fechar() : tem.abrir() }
        function abrir(): void { tem.abrir() }
        function fechar(): void { tem.fechar() }
    }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    PanelWindow {
        visible: tem.aberto || tem.saida < 1
        implicitWidth: 1000
        implicitHeight: 600
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-temas"
        // Fixo enquanto a janela existe (trocar com ela na tela prendia o teclado)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Rectangle {
            anchors.fill: parent
            scale: 0.97 + 0.03 * (1 - tem.saida)
            opacity: 1 - tem.saida
            radius: 22
            color: Tema.alfa(Tema.fundo, 0.985)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)

            FocusScope {
                anchors.fill: parent
                focus: tem.aberto
                Keys.onPressed: function (e) {
                    if (!tem.aberto) { e.accepted = true; return } // saindo da tela
                    if (e.key === Qt.Key_Escape || e.key === Qt.Key_Q) { tem.fechar(); e.accepted = true }
                }
                TemasConteudo {
                    anchors.fill: parent
                    ativo: tem.aberto
                    onAplicou: tem.fechar()
                }
            }
        }
    }
}
