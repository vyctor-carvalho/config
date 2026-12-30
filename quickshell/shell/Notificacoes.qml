// Notificações no tema: avisos no canto superior direito e uma central que
// desliza da direita (SUPER + SHIFT + N) com o histórico, "não perturbe" e
// "limpar tudo". Substitui o dunst no Hyprland.
// Na central, pelo teclado:
//   j/k ou ↑↓  anda    g/G  primeira/última    Espaço  recolhe/expande
//   e  recolhe/expande todas    Enter  abre (ação do app)
//   x ou Delete  apaga    Shift + X ou Shift + Delete  apaga todas    Esc  fecha
//   quickshell -c shell ipc call notificacoes toggle | limpar | naoPerturbe | descartar
// As que vêm do celular (KDE Connect), ao serem apagadas aqui, somem do celular também.
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Notifications

Scope {
    id: raiz

    property bool centralAberta: false
    property bool mouseEntrou: false // fecha ao tirar o mouse só se ele chegou a entrar
    property bool naoPerturbe: false
    // 0 = central na tela, 1 = escondida (animado ao abrir/fechar)
    property real fora: centralAberta ? 0 : 1
    Behavior on fora { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
    property var popups: [] // as que estão aparecendo no canto agora
    property var chegada: ({}) // id da notificação -> "HH:mm" em que chegou
    readonly property var todas: servidor.trackedNotifications.values
    // Avisos temporários (hint transient, ex.: token copiado) só passam pelo canto:
    // ficam fora da central e da contagem e são apagados quando somem da tela
    readonly property var guardadas: todas.filter(function (n) { return !n.transient })
    readonly property var lista: guardadas.slice().reverse() // mais nova em cima
    // Começam recolhidas; a seta (ou Espaço) expande e mostra imagem e botões
    property var expandidas: ({}) // id -> true
    property int sel: 0 // escolhida pelo teclado na central

    function expandida(n) {
        return !!expandidas[n.id]
    }
    function alternar(n) {
        var m = Object.assign({}, expandidas)
        if (m[n.id]) delete m[n.id]
        else m[n.id] = true
        expandidas = m
    }
    function alternarTodas() {
        // se alguma está expandida, recolhe todas; senão expande todas
        var algumaAberta = lista.some(function (n) { return expandidas[n.id] })
        var m = {}
        if (!algumaAberta)
            lista.forEach(function (n) { m[n.id] = true })
        expandidas = m
    }
    function mover(delta) {
        if (lista.length === 0) return
        sel = Math.max(0, Math.min(lista.length - 1, sel + delta))
    }
    function apagarEscolhida() {
        var n = lista[sel]
        if (!n) return
        n.dismiss()
        sel = Math.max(0, Math.min(sel, lista.length - 2))
    }
    function abrirEscolhida() {
        var n = lista[sel]
        if (!n) return
        for (var i = 0; i < n.actions.length; i++) {
            if (n.actions[i].identifier === "default") {
                n.actions[i].invoke()
                return
            }
        }
    }

    function tirarPopup(n) {
        popups = popups.filter(function (p) { return p !== n })
        if (n.transient) n.expire()
    }
    // Apaga o aviso mais recente da tela (e da central): atalho SUPER + BackSpace
    function descartar() {
        if (popups.length > 0)
            popups[0].dismiss()
    }
    // Avisos que vieram do celular (KDE Connect): apagar aqui apaga lá também.
    // Só quando você apaga (Dismissed); quando o próprio celular tira a
    // notificação, o KDE Connect fecha o aviso aqui com outro motivo.
    readonly property string celular: Quickshell.env("HOME") + "/.config/eww/bar/scripts/celular"
    function doCelular(n) {
        return /kde ?connect/i.test(n.appName || "") || /kdeconnect/i.test(n.desktopEntry || "")
    }
    function ligarAoCelular(n) {
        var app = n.summary, corpo = n.body
        n.closed.connect(function (motivo) {
            if (motivo === NotificationCloseReason.Dismissed)
                Quickshell.execDetached([raiz.celular, "dispensar-por", app, corpo])
        })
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
            if (raiz.doCelular(n))
                raiz.ligarAoCelular(n)
            raiz.chegada[n.id] = Qt.formatTime(new Date(), "HH:mm")
            // Sem aviso na tela: o temporário não teria onde aparecer, então vai embora
            if (raiz.centralAberta || (raiz.naoPerturbe && n.urgency !== NotificationUrgency.Critical)) {
                if (n.transient) n.expire()
                return
            }
            raiz.popups = [n].concat(raiz.popups).slice(0, 5)
        }
    }

    IpcHandler {
        target: "notificacoes"
        function toggle(): void { raiz.centralAberta = !raiz.centralAberta }
        function limpar(): void { raiz.limpar() }
        function naoPerturbe(): void { raiz.naoPerturbe = !raiz.naoPerturbe }
        function quantas(): int { return raiz.guardadas.length }
        function descartar(): void { raiz.descartar() }
    }

    onCentralAbertaChanged: if (centralAberta) {
        mouseEntrou = false
        popups.forEach(function (n) { if (n.transient) n.expire() })
        popups = []; sel = 0
    }
    onSelChanged: listaView.positionViewAtIndex(sel, ListView.Contain)
    onListaChanged: if (sel > lista.length - 1) sel = Math.max(0, lista.length - 1)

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
                    expandido: raiz.expandida(modelData)
                    onFechou: raiz.tirarPopup(modelData)
                    onAlternar: raiz.alternar(modelData)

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

            // Saiu com o mouse: fecha depois de um tempinho (voltar a tempo cancela).
            // Só depois de o mouse ter entrado: aberto pelo teclado, não fecha sozinho
            HoverHandler {
                onHoveredChanged: {
                    if (hovered) { raiz.mouseEntrou = true; fecharAoSair.stop() }
                    else if (raiz.mouseEntrou && raiz.centralAberta) fecharAoSair.restart()
                }
            }
            Timer { id: fecharAoSair; interval: 500; onTriggered: raiz.centralAberta = false }

            Keys.onPressed: function (e) {
                if (!raiz.centralAberta) { e.accepted = true; return } // saindo da tela
                var shift = e.modifiers & Qt.ShiftModifier
                var n = raiz.lista[raiz.sel]
                if (e.key === Qt.Key_Escape) raiz.centralAberta = false
                else if (e.key === Qt.Key_J || e.key === Qt.Key_Down) raiz.mover(1)
                else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) raiz.mover(-1)
                else if (e.key === Qt.Key_G && !shift || e.key === Qt.Key_Home) raiz.sel = 0
                else if (e.key === Qt.Key_G || e.key === Qt.Key_End) raiz.sel = Math.max(0, raiz.lista.length - 1)
                else if (e.key === Qt.Key_Space) { if (n) raiz.alternar(n) }
                else if (e.key === Qt.Key_E) raiz.alternarTodas()
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) raiz.abrirEscolhida()
                else if ((e.key === Qt.Key_X || e.key === Qt.Key_Delete) && shift) raiz.limpar()
                else if (e.key === Qt.Key_X || e.key === Qt.Key_Delete) raiz.apagarEscolhida()
                else return
                e.accepted = true
            }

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
                id: listaView
                anchors {
                    top: topo.bottom; topMargin: 14
                    bottom: dicas.top; bottomMargin: 10
                    left: parent.left; leftMargin: 14
                    right: parent.right; rightMargin: 14
                }
                clip: true
                spacing: 8
                model: raiz.lista
                delegate: Cartao {
                    required property var modelData
                    required property int index
                    width: listaView.width
                    notificacao: modelData
                    hora: raiz.chegada[modelData.id] || ""
                    expandido: raiz.expandida(modelData)
                    selecionado: index === raiz.sel
                    onAlternar: raiz.alternar(modelData)
                }
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
            }

            Text {
                id: dicas
                anchors { bottom: parent.bottom; bottomMargin: 12; horizontalCenter: parent.horizontalCenter }
                text: "j/k anda · Espaço expande · e todas · x apaga · ⇧X apaga todas · Enter abre"
                color: Tema.alfa(Tema.apagado, 0.85)
                font.family: Tema.fonte
                font.pixelSize: 10
            }

            // Vazia
            Column {
                anchors.centerIn: parent
                visible: raiz.guardadas.length === 0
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
