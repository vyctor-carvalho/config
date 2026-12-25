// Notificações no tema: avisos no canto superior direito e uma central que
// desliza da direita (SUPER + SHIFT + N) com o histórico, "não perturbe" e
// "limpar tudo". Substitui o dunst no Hyprland.
//   quickshell -c shell ipc call notificacoes toggle | limpar | naoPerturbe
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications

Scope {
    id: raiz

    property bool centralAberta: false
    property bool naoPerturbe: false
    // 0 = central na tela, 1 = escondida (animado ao abrir/fechar)
    property real fora: centralAberta ? 0 : 1
    Behavior on fora { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
    property var popups: [] // as que estão aparecendo no canto agora
    property var chegada: ({}) // id da notificação -> "HH:mm" em que chegou
    readonly property var todas: servidor.trackedNotifications.values

    function tirarPopup(n) {
        popups = popups.filter(function (p) { return p !== n })
    }
    function limpar() {
        todas.slice().forEach(function (n) { n.dismiss() })
        popups = []
    }

    NotificationServer {
        id: servidor
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: function (n) {
            n.tracked = true // guarda na central até ser apagada
            raiz.chegada[n.id] = Qt.formatTime(new Date(), "HH:mm")
            if (raiz.centralAberta)
                return
            if (raiz.naoPerturbe && n.urgency !== NotificationUrgency.Critical)
                return
            raiz.popups = [n].concat(raiz.popups).slice(0, 5)
        }
    }

    IpcHandler {
        target: "notificacoes"
        function toggle(): void { raiz.centralAberta = !raiz.centralAberta }
        function limpar(): void { raiz.limpar() }
        function naoPerturbe(): void { raiz.naoPerturbe = !raiz.naoPerturbe }
        function quantas(): int { return raiz.todas.length }
    }

    onCentralAbertaChanged: if (centralAberta) popups = []

    // ── Avisos no canto ──────────────────────────────────────────────────
    PanelWindow {
        visible: raiz.popups.length > 0
        anchors { top: true; right: true }
        margins { top: 12; right: 12 }
        implicitWidth: 380
        implicitHeight: Math.max(1, coluna.implicitHeight)
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-notificacoes"

        Column {
            id: coluna
            width: parent.width
            spacing: 8

            Repeater {
                model: raiz.popups
                Cartao {
                    id: aviso
                    required property var modelData
                    notificacao: modelData
                    hora: raiz.chegada[modelData.id] || ""
                    popup: true
                    onFechou: raiz.tirarPopup(modelData)

                    // Entra deslizando da direita
                    x: 0
                    opacity: 1
                    Component.onCompleted: entrada.start()
                    ParallelAnimation {
                        id: entrada
                        NumberAnimation { target: aviso; property: "x"; from: 60; to: 0; duration: 300; easing.type: Easing.OutCubic }
                        NumberAnimation { target: aviso; property: "opacity"; from: 0; to: 1; duration: 250 }
                    }

                    // Some sozinho (as críticas ficam até fechar); com o mouse em cima, espera
                    Timer {
                        running: !aviso.critica && !passando.hovered
                        interval: aviso.modelData.expireTimeout > 0 ? aviso.modelData.expireTimeout : 5000
                        onTriggered: raiz.tirarPopup(aviso.modelData)
                    }
                    HoverHandler { id: passando }

                    Connections {
                        target: aviso.modelData
                        function onClosed() { raiz.tirarPopup(aviso.modelData) }
                    }
                }
            }
        }
    }

    // ── Central ──────────────────────────────────────────────────────────
    PanelWindow {
        visible: raiz.centralAberta || raiz.fora < 1
        anchors { top: true; bottom: true; right: true }
        margins { top: 12; bottom: 12; right: 12 }
        implicitWidth: 400
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-central"
        // Fixo enquanto a janela existe: trocar para None com ela ainda na tela
        // deixava o teclado preso nela (só voltava trocando de workspace)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            id: painel
            width: parent.width
            height: parent.height
            x: raiz.fora * 440 // desliza para fora pela direita
            radius: 20
            color: Tema.alfa(Tema.fundo, 0.94)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)
            focus: raiz.centralAberta
            Keys.onEscapePressed: raiz.centralAberta = false

            // Cabeçalho
            Item {
                id: topo
                x: 18
                y: 16
                width: parent.width - 36
                height: 36

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Notificações"
                    color: Tema.texto
                    font.family: Tema.fonte
                    font.pixelSize: 20
                    font.weight: Font.Bold
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    BotaoTopo {
                        icone: raiz.naoPerturbe ? 0xF009B : 0xF009A
                        ligado: raiz.naoPerturbe
                        dica: raiz.naoPerturbe ? "Não perturbe: ligado" : "Não perturbe: desligado"
                        onClicked: raiz.naoPerturbe = !raiz.naoPerturbe
                    }
                    BotaoTopo {
                        icone: 0xF0A79
                        dica: "Limpar tudo"
                        onClicked: raiz.limpar()
                    }
                    BotaoTopo {
                        icone: 0xF0156
                        dica: "Fechar (Esc)"
                        onClicked: raiz.centralAberta = false
                    }
                }
            }

            // Lista
            ListView {
                id: lista
                anchors {
                    top: topo.bottom; topMargin: 14
                    bottom: parent.bottom; bottomMargin: 16
                    left: parent.left; leftMargin: 14
                    right: parent.right; rightMargin: 14
                }
                clip: true
                spacing: 8
                model: raiz.todas.slice().reverse() // mais nova em cima
                delegate: Cartao {
                    required property var modelData
                    width: lista.width
                    notificacao: modelData
                    hora: raiz.chegada[modelData.id] || ""
                }
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            }

            // Vazia
            Column {
                anchors.centerIn: parent
                visible: raiz.todas.length === 0
                spacing: 10
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: String.fromCodePoint(0xF009C)
                    color: Tema.alfa(Tema.primaria, 0.6)
                    font.family: Tema.icones
                    font.pixelSize: 52
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Nada por aqui"
                    color: Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 15
                }
            }
        }
    }

    component BotaoTopo: Rectangle {
        id: b
        property int icone: 0
        property bool ligado: false
        property string dica: ""
        signal clicked()
        width: 34
        height: 34
        radius: 17
        color: ligado ? Tema.alfa(Tema.primaria, 0.3) : area.containsMouse ? Tema.alfa(Tema.texto, 0.12) : "transparent"
        Text {
            anchors.centerIn: parent
            text: String.fromCodePoint(b.icone)
            color: b.ligado ? Tema.primaria : Tema.texto
            font.family: Tema.icones
            font.pixelSize: 16
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: b.clicked()
        }
        ToolTip.visible: area.containsMouse && dica !== ""
        ToolTip.text: dica
        ToolTip.delay: 500
    }
}
