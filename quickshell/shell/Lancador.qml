// Lançador (SUPER + R, SUPER + F1 abre nos atalhos), no lugar do rofi: o conteúdo
// (LancadorConteudo.qml) numa caixa no centro, com o fundo escurecido. Clique
// fora ou Esc fecham. O mesmo conteúdo está no menu central (SUPER + Espaço).
//   quickshell -c shell ipc call lancador toggle
//   quickshell -c shell ipc call lancador abrir atalhos
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: lanc

    property bool aberto: false
    function abrir(aba) {
        conteudo.abaInicial = aba || "apps"
        if (aberto) conteudo.abrir(conteudo.abaInicial)
        aberto = true
    }
    function fechar() { aberto = false }

    IpcHandler {
        target: "lancador"
        function toggle(): void { lanc.aberto ? lanc.fechar() : lanc.abrir("apps") }
        function abrir(aba: string): void { lanc.abrir(aba) }
        function fechar(): void { lanc.fechar() }
    }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    PanelWindow {
        visible: lanc.aberto || lanc.saida < 1
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-lancador"
        // Fixo enquanto a janela existe: trocar para None com ela ainda na tela
        // deixava o teclado preso nela (só voltava trocando de workspace)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        onVisibleChanged: if (visible) conteudo.focar()

        // Fundo escurecido; clique fora fecha
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.35 * (1 - lanc.saida))
            MouseArea { anchors.fill: parent; onClicked: lanc.fechar() }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.18 + lanc.saida * 20
            width: 700
            height: 560
            radius: 22
            color: Tema.alfa(Tema.fundo, 0.95)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.4)
            opacity: 1 - lanc.saida
            scale: 1 - lanc.saida * 0.04

            LancadorConteudo {
                id: conteudo
                anchors.fill: parent
                ativo: lanc.aberto
                onPediuFechar: lanc.fechar()
            }
        }
    }
}
