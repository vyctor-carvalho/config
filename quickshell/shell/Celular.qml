// Painel do celular (clique na pílula do celular na barra): bateria, sinal,
// ações rápidas e as notificações que estão no celular agora.
// Dados e ações pelo scripts/celular (KDE Connect por D-Bus).
//
//   t  fazer tocar    c  mandar a área de transferência    a  abrir arquivos
//   p  ping           r  atualizar    Esc  fechar
//   quickshell -c shell ipc call celular toggle
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: cel

    property bool aberto: false
    property var dados: ({ on: false, notifs: [] })
    property string aviso: "" // texto curto depois de uma ação ("tocando…")
    property var sumidas: ({}) // notificações dispensadas, até o celular confirmar

    readonly property string script: Quickshell.env("HOME") + "/.config/quickshell/shell/scripts/celular"
    readonly property var notifs: (dados.notifs || []).filter(function (n) { return !cel.sumidas[n.id] })

    onAbertoChanged: aberto ? Paineis.abriu("qs-celular") : Paineis.fechou("qs-celular")
    Connections {
        target: Paineis
        function onAbertoChanged() { if (cel.aberto && Paineis.aberto !== "qs-celular") cel.aberto = false }
    }
    function abrir() {
        aberto = true
        atualizar()
    }
    function atualizar() {
        if (!ler.running)
            ler.running = true
    }
    function acao(nome, texto) {
        Quickshell.execDetached([script, nome])
        aviso = texto
        limparAviso.restart()
    }
    function dispensar(n) {
        var m = Object.assign({}, sumidas)
        m[n.id] = true
        sumidas = m
        Quickshell.execDetached([script, "dispensar", n.id])
    }

    Process {
        id: ler
        command: [cel.script, "estado"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    cel.dados = JSON.parse(text)
                    cel.sumidas = ({})
                } catch (e) {
                    cel.dados = { on: false, notifs: [] }
                }
            }
        }
    }
    Timer { interval: 3000; running: cel.aberto; repeat: true; onTriggered: cel.atualizar() }
    Timer { id: limparAviso; interval: 3500; onTriggered: cel.aviso = "" }

    IpcHandler {
        target: "celular"
        function toggle(): void { cel.aberto ? cel.aberto = false : cel.abrir() }
        function abrir(): void { cel.abrir() }
        function fechar(): void { cel.aberto = false }
    }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    PanelWindow {
        visible: cel.aberto || cel.saida < 1
        id: janelaCel
        anchors { top: true; left: true }
        margins { top: 3; left: Paineis.posicao("qs-celular", 380, janelaCel.screen ? janelaCel.screen.width : 0, 120) }
        implicitWidth: 380
        implicitHeight: conteudo.implicitHeight + 36
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-celular"
        // Fixo enquanto a janela existe (trocar com ela na tela prendia o teclado)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            id: caixa
            width: parent.width
            height: parent.height
            y: -cel.saida * 24
            opacity: 1 - cel.saida
            radius: 20
            color: Tema.alfa(Tema.fundo, 0.94)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)
            focus: cel.aberto

            Keys.onPressed: function (e) {
                if (!cel.aberto) { e.accepted = true; return } // saindo da tela
                if (e.key === Qt.Key_Escape) cel.aberto = false
                else if (e.key === Qt.Key_T) cel.acao("tocar", "tocando o celular…")
                else if (e.key === Qt.Key_C) cel.acao("clip", "área de transferência enviada")
                else if (e.key === Qt.Key_A) cel.acao("arquivos", "abrindo os arquivos…")
                else if (e.key === Qt.Key_P) cel.acao("ping", "ping enviado")
                else if (e.key === Qt.Key_R) cel.atualizar()
                else return
                e.accepted = true
            }

            Column {
                id: conteudo
                x: 18
                y: 18
                width: parent.width - 36
                spacing: 14

                // ── Cabeçalho: anel da bateria + nome + sinal ──────────────
                Row {
                    spacing: 14
                    width: parent.width

                    Item {
                        width: 64
                        height: 64
                        Canvas {
                            id: anel
                            anchors.fill: parent
                            property real valor: Math.max(0, cel.dados.bat || 0) / 100
                            property color cor: cel.dados.carregando ? Tema.secundaria
                                              : (cel.dados.bat >= 0 && cel.dados.bat <= 15) ? Tema.critico : Tema.primaria
                            onValorChanged: requestPaint()
                            onCorChanged: requestPaint()
                            onPaint: {
                                var c = getContext("2d")
                                c.reset()
                                c.lineWidth = 5
                                c.lineCap = "round"
                                c.strokeStyle = Tema.alfa(Tema.texto, 0.1)
                                c.beginPath(); c.arc(32, 32, 28, 0, 2 * Math.PI); c.stroke()
                                c.strokeStyle = cor
                                c.beginPath()
                                c.arc(32, 32, 28, -Math.PI / 2, -Math.PI / 2 + valor * 2 * Math.PI)
                                c.stroke()
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: cel.dados.carregando ? "󱊥" : "󰄜"
                            color: Tema.texto
                            font.family: Tema.icones
                            font.pixelSize: 22
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Text {
                            text: cel.dados.on ? cel.dados.nome : "Nenhum celular conectado"
                            color: Tema.texto
                            font.family: Tema.fonte
                            font.pixelSize: 17
                            font.weight: Font.Bold
                        }
                        Text {
                            visible: cel.dados.on
                            text: cel.dados.bat + "% de bateria" + (cel.dados.carregando ? " · carregando" : "")
                            color: Tema.apagado
                            font.family: Tema.fonte
                            font.pixelSize: 13
                        }
                        Row {
                            visible: cel.dados.on && cel.dados.sinal >= 0
                            spacing: 3
                            Repeater {
                                model: 4
                                Rectangle {
                                    required property int index
                                    anchors.bottom: parent.bottom
                                    width: 4
                                    height: 4 + index * 3
                                    radius: 1
                                    color: index < cel.dados.sinal ? Tema.primaria : Tema.alfa(Tema.texto, 0.15)
                                }
                            }
                            Text {
                                text: "  " + (cel.dados.rede || "")
                                color: Tema.apagado
                                font.family: Tema.fonte
                                font.pixelSize: 12
                            }
                        }
                    }
                }

                // ── Ações ─────────────────────────────────────────────────
                Row {
                    visible: cel.dados.on
                    spacing: 8
                    Repeater {
                        model: [
                            { icone: "󰀠", nome: "Tocar", acao: "tocar", aviso: "tocando o celular…" },
                            { icone: "󰅇", nome: "Copiar", acao: "clip", aviso: "área de transferência enviada" },
                            { icone: "󰉋", nome: "Arquivos", acao: "arquivos", aviso: "abrindo os arquivos…" },
                            { icone: "󰍡", nome: "Ping", acao: "ping", aviso: "ping enviado" }
                        ]
                        Rectangle {
                            id: botao
                            required property var modelData
                            width: (conteudo.width - 24) / 4
                            height: 58
                            radius: 14
                            color: toque.containsMouse ? Tema.alfa(Tema.primaria, 0.22) : Tema.alfa(Tema.texto, 0.06)
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Column {
                                anchors.centerIn: parent
                                spacing: 3
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: botao.modelData.icone
                                    color: Tema.primaria
                                    font.family: Tema.icones
                                    font.pixelSize: 18
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: botao.modelData.nome
                                    color: Tema.texto
                                    font.family: Tema.fonte
                                    font.pixelSize: 11
                                }
                            }
                            MouseArea {
                                id: toque
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: cel.acao(botao.modelData.acao, botao.modelData.aviso)
                            }
                        }
                    }
                }

                Text {
                    visible: cel.aviso !== ""
                    text: cel.aviso
                    color: Tema.secundaria
                    font.family: Tema.fonte
                    font.pixelSize: 12
                }

                // ── Notificações do celular ───────────────────────────────
                Text {
                    visible: cel.dados.on
                    text: cel.notifs.length ? "Notificações (" + cel.notifs.length + ")" : "Nenhuma notificação no celular"
                    color: Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 12
                    font.weight: Font.Bold
                }

                Column {
                    visible: cel.dados.on && cel.notifs.length > 0
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: cel.notifs.slice(0, 6)
                        Rectangle {
                            id: cartao
                            required property var modelData
                            width: conteudo.width
                            height: textos.implicitHeight + 16
                            radius: 12
                            color: Tema.alfa(Tema.texto, 0.05)
                            Column {
                                id: textos
                                x: 12
                                y: 8
                                width: parent.width - 48
                                spacing: 2
                                Text {
                                    width: parent.width
                                    text: cartao.modelData.app
                                    color: Tema.primaria
                                    font.family: Tema.fonte
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    visible: text !== ""
                                    text: cartao.modelData.titulo
                                    color: Tema.texto
                                    font.family: Tema.fonte
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    visible: text !== "" && text !== cartao.modelData.titulo
                                    text: cartao.modelData.texto
                                    color: Tema.apagado
                                    font.family: Tema.fonte
                                    font.pixelSize: 12
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                            }
                            Text {
                                visible: cartao.modelData.dispensavel
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰅖"
                                color: fechar.containsMouse ? Tema.critico : Tema.apagado
                                font.family: Tema.icones
                                font.pixelSize: 14
                                MouseArea {
                                    id: fechar
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: cel.dispensar(cartao.modelData)
                                }
                            }
                        }
                    }
                }

                Text {
                    text: "t tocar · c copiar · a arquivos · p ping · Esc fechar"
                    color: Tema.alfa(Tema.apagado, 0.8)
                    font.family: Tema.fonte
                    font.pixelSize: 10
                }
            }
        }
    }
}
