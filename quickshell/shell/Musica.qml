// O que está tocando (SUPER + M ou clique na pílula de música da barra):
// capa, título, artista, tempo e controles, tudo pelo teclado.
//   Espaço/Enter  tocar/pausar     h/l  anterior/próxima     ←/→  voltar/avançar 5 s (Shift: 30 s)
//   Tab  trocar de player (quando há mais de um)               Esc  fechar
// Também fecha clicando de novo na pílula ou tirando o mouse de cima (depois de ter
// passado por ele: aberto pelo teclado, não fecha sozinho)
// Usa o MPRIS direto pelo Quickshell (Firefox, Chrome, Spotify, mpv...).
//   quickshell -c shell ipc call musica toggle | tocarPausar | proxima | anterior
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland

Scope {
    id: mus

    property bool aberto: false
    readonly property var players: Mpris.players.values
    property int escolhido: -1 // índice escolhido com Tab; -1 = automático
    // Automático: o que está tocando; se nenhum, o primeiro
    readonly property var player: {
        if (players.length === 0) return null
        if (escolhido >= 0 && escolhido < players.length) return players[escolhido]
        for (var i = 0; i < players.length; i++) if (players[i].isPlaying) return players[i]
        return players[0]
    }

    property bool mouseEntrou: false // só fecha ao sair se o mouse chegou a entrar
    function abrir() { escolhido = -1; mouseEntrou = false; aberto = true }
    function fechar() { aberto = false }
    function tocarPausar() { if (player && player.canTogglePlaying) player.togglePlaying() }
    function proxima() { if (player && player.canGoNext) player.next() }
    function anterior() { if (player && player.canGoPrevious) player.previous() }
    function pular(s) {
        if (!player || !player.canSeek) return
        player.position = Math.max(0, Math.min(player.position + s, player.lengthSupported ? player.length : player.position + s))
    }
    function trocarPlayer() {
        if (players.length < 2) return
        var atual = players.indexOf(player)
        escolhido = (atual + 1) % players.length
    }
    function tempo(s) {
        if (!(s >= 0)) return "0:00"
        s = Math.floor(s)
        var h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60), seg = s % 60
        return (h > 0 ? h + ":" + (m < 10 ? "0" : "") : "") + m + ":" + (seg < 10 ? "0" : "") + seg
    }

    // A posição do MPRIS não avisa sozinha quando muda: atualiza a cada segundo
    Timer {
        running: mus.aberto && mus.player !== null && mus.player.isPlaying
        interval: 1000
        repeat: true
        onTriggered: mus.player.positionChanged()
    }

    IpcHandler {
        target: "musica"
        function toggle(): void { mus.aberto ? mus.fechar() : mus.abrir() }
        function abrir(): void { mus.abrir() }
        function fechar(): void { mus.fechar() }
        function tocarPausar(): void { mus.tocarPausar() }
        function proxima(): void { mus.proxima() }
        function anterior(): void { mus.anterior() }
    }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    PanelWindow {
        visible: mus.aberto || mus.saida < 1
        anchors { top: true; right: true }
        margins { top: 6; right: 330 }
        implicitWidth: 420
        implicitHeight: caixa.implicitHeight
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-musica"
        // Sob demanda, como o calendário: recebe o teclado ao abrir sem prender o mouse,
        // então o clique na pílula da barra fecha. Fixo enquanto a janela existe
        // (trocar com ela na tela prendia o teclado)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            id: caixa
            width: parent.width
            implicitHeight: conteudo.implicitHeight + 36
            y: -mus.saida * 24
            opacity: 1 - mus.saida
            radius: 20
            color: Tema.alfa(Tema.fundo, 0.985)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)
            focus: true

            // Saiu com o mouse: fecha depois de um tempinho (voltar a tempo cancela)
            HoverHandler {
                onHoveredChanged: {
                    if (hovered) { mus.mouseEntrou = true; fecharAoSair.stop() }
                    else if (mus.mouseEntrou && mus.aberto) fecharAoSair.restart()
                }
            }
            Timer { id: fecharAoSair; interval: 500; onTriggered: mus.fechar() }

            Keys.onPressed: function (e) {
                if (!mus.aberto) { e.accepted = true; return } // saindo da tela
                var passo = (e.modifiers & Qt.ShiftModifier) ? 30 : 5
                if (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) mus.tocarPausar()
                else if (e.key === Qt.Key_L || e.key === Qt.Key_N) mus.proxima()
                else if (e.key === Qt.Key_H || e.key === Qt.Key_P) mus.anterior()
                else if (e.key === Qt.Key_Right) mus.pular(passo)
                else if (e.key === Qt.Key_Left) mus.pular(-passo)
                else if (e.key === Qt.Key_Tab) mus.trocarPlayer()
                else if (e.key === Qt.Key_Escape || e.key === Qt.Key_Q) mus.fechar()
                else return
                e.accepted = true
            }

            Column {
                id: conteudo
                x: 18; y: 18
                width: parent.width - 36
                spacing: 14

                // Nada tocando
                Text {
                    visible: mus.player === null
                    width: parent.width
                    text: String.fromCodePoint(0xf075b) + "  Nada tocando agora"
                    color: Tema.apagado
                    font.family: Tema.icones
                    font.pixelSize: 14
                    horizontalAlignment: Text.AlignHCenter
                    topPadding: 10; bottomPadding: 10
                }

                // Capa + título, artista e player
                Row {
                    visible: mus.player !== null
                    width: parent.width
                    spacing: 14

                    Rectangle {
                        id: capa
                        width: 96; height: 96
                        radius: 14
                        color: Tema.alfa(Tema.primaria, 0.15)
                        clip: true
                        Image {
                            id: imagemCapa
                            anchors.fill: parent
                            source: mus.player ? mus.player.trackArtUrl : ""
                            sourceSize: Qt.size(192, 192)
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: imagemCapa.status !== Image.Ready
                            text: String.fromCodePoint(0xf0386)
                            color: Tema.primaria
                            font.family: Tema.icones
                            font.pixelSize: 40
                        }
                    }

                    Column {
                        width: parent.width - capa.width - 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Text {
                            width: parent.width
                            text: mus.player ? (mus.player.trackTitle || "Sem título") : ""
                            color: Tema.texto
                            font.family: Tema.fonte
                            font.pixelSize: 16
                            font.weight: Font.Bold
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: mus.player ? mus.player.trackArtist : ""
                            color: Tema.secundaria
                            font.family: Tema.fonte
                            font.pixelSize: 13
                            elide: Text.ElideRight
                        }
                        // Player (e quantos há: Tab troca)
                        Row {
                            spacing: 6
                            topPadding: 4
                            Rectangle {
                                height: 20; radius: 7
                                width: nomePlayer.implicitWidth + 14
                                color: Tema.alfa(Tema.primaria, 0.15)
                                Text {
                                    id: nomePlayer
                                    anchors.centerIn: parent
                                    text: mus.player ? mus.player.identity : ""
                                    color: Tema.primaria
                                    font.family: Tema.fonte
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }
                            }
                            Text {
                                visible: mus.players.length > 1
                                anchors.verticalCenter: parent.verticalCenter
                                text: (mus.players.indexOf(mus.player) + 1) + "/" + mus.players.length + " · Tab troca"
                                color: Tema.apagado
                                font.family: Tema.fonte
                                font.pixelSize: 11
                            }
                        }
                    }
                }

                // Barra de tempo (clique para pular)
                Column {
                    visible: mus.player !== null && mus.player.lengthSupported && mus.player.length > 0
                    width: parent.width
                    spacing: 5
                    Rectangle {
                        id: trilho
                        width: parent.width
                        height: 6
                        radius: 3
                        color: Tema.alfa(Tema.texto, 0.1)
                        Rectangle {
                            height: parent.height
                            radius: 3
                            width: mus.player && mus.player.length > 0
                                ? parent.width * Math.min(1, mus.player.position / mus.player.length) : 0
                            color: Tema.primaria
                            Behavior on width { NumberAnimation { duration: 300 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            enabled: mus.player !== null && mus.player.canSeek
                            onClicked: function (ev) {
                                mus.player.position = mus.player.length * Math.max(0, Math.min(1, (ev.x - 6) / trilho.width))
                            }
                        }
                    }
                    Item {
                        width: parent.width
                        height: atual.implicitHeight
                        Text { id: atual; text: mus.player ? mus.tempo(mus.player.position) : ""; color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11 }
                        Text { anchors.right: parent.right; text: mus.player ? mus.tempo(mus.player.length) : ""; color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11 }
                    }
                }

                // Controles
                Row {
                    visible: mus.player !== null
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 14
                    Repeater {
                        model: [
                            { icone: 0xf04ae, acao: "anterior", tecla: "h", grande: false },
                            { icone: -1, acao: "tocar", tecla: "Espaço", grande: true },
                            { icone: 0xf04ad, acao: "proxima", tecla: "l", grande: false }
                        ]
                        Rectangle {
                            id: bt
                            required property var modelData
                            readonly property bool ativo: mus.player !== null && (modelData.acao === "anterior" ? mus.player.canGoPrevious
                                                          : modelData.acao === "proxima" ? mus.player.canGoNext : mus.player.canTogglePlaying)
                            width: modelData.grande ? 56 : 44
                            height: width
                            radius: width / 2
                            anchors.verticalCenter: parent.verticalCenter
                            opacity: ativo ? 1 : 0.4
                            color: modelData.grande ? (toque.containsMouse ? Tema.primaria : Tema.alfa(Tema.primaria, 0.85))
                                                    : (toque.containsMouse ? Tema.alfa(Tema.primaria, 0.22) : Tema.alfa(Tema.texto, 0.06))
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text {
                                anchors.centerIn: parent
                                text: String.fromCodePoint(bt.modelData.icone >= 0 ? bt.modelData.icone
                                                           : (mus.player && mus.player.isPlaying ? 0xf03e4 : 0xf040a))
                                color: bt.modelData.grande ? Tema.fundo : Tema.texto
                                font.family: Tema.icones
                                font.pixelSize: bt.modelData.grande ? 26 : 20
                            }
                            MouseArea {
                                id: toque
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bt.modelData.acao === "anterior" ? mus.anterior()
                                         : bt.modelData.acao === "proxima" ? mus.proxima() : mus.tocarPausar()
                            }
                        }
                    }
                }

                Text {
                    visible: mus.player !== null
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Espaço tocar/pausar · h/l anterior/próxima · ←/→ 5 s (Shift 30 s) · Esc fechar"
                    color: Tema.alfa(Tema.apagado, 0.8)
                    font.family: Tema.fonte
                    font.pixelSize: 10
                }
            }
        }
    }
}
