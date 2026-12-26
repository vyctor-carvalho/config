// Menu Monitores (SUPER + SHIFT + M): escolhe o monitor principal (o que troca
// de workspace) e de que lado fica o outro, como nas Configurações do Ubuntu.
// O lado vale para a posição de verdade dos monitores, então o CTRL + ALT +
// H/J/K/L passa o foco para o outro monitor pelo lado certo.
//
//   h j k l (ou setas)  escolhe o lado    Tab  troca o principal
//   r  gira o outro monitor (horizontal → vertical → vertical para a esquerda)
//   Enter  aplica    Esc  fecha
// Grava em ~/.config/ambiente/monitor, posicao e orientacao (fora do git) e recarrega o Hyprland (hypr/conf/monitors.lua lê os dois).
//   quickshell -c shell ipc call monitores toggle
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: mon

    property bool aberto: false
    property var ligados: [] // nomes dos monitores ligados agora
    property var detalhes: ({}) // nome -> "BOE 0x0C02 · 1920x1080"
    property string principal: "eDP-1"
    property string lado: "direita"
    property string salvoPrincipal: "eDP-1"
    property string salvoLado: ""
    property string orientacao: "horizontal"
    property string salvoOrientacao: "horizontal"
    readonly property var orientacoes: ["horizontal", "vertical", "vertical-esquerda"]
    readonly property var nomesOrientacao: ({ horizontal: "Horizontal", vertical: "Vertical ↻", "vertical-esquerda": "Vertical ↺" })
    readonly property bool emPe: orientacao !== "horizontal"
    property string aviso: ""

    readonly property string pasta: Quickshell.env("HOME") + "/.config/ambiente"
    readonly property var nomesLado: ({ direita: "à direita", esquerda: "à esquerda", acima: "acima", abaixo: "abaixo" })
    readonly property var opcoesPrincipal: {
        var l = ligados.slice()
        if (l.indexOf(principal) < 0) l.unshift(principal)
        return l
    }
    readonly property string outro: {
        for (var i = 0; i < ligados.length; i++)
            if (ligados[i] !== principal) return ligados[i]
        return ""
    }
    readonly property bool mudou: principal !== salvoPrincipal || lado !== (salvoLado || "direita")
                                  || orientacao !== salvoOrientacao

    function abrir() {
        aviso = ""
        aberto = true
        ler.running = true
    }
    function trocarPrincipal() {
        var l = opcoesPrincipal
        principal = l[(l.indexOf(principal) + 1) % l.length]
    }
    function girar() {
        orientacao = orientacoes[(orientacoes.indexOf(orientacao) + 1) % orientacoes.length]
    }
    function aplicar() {
        // nomes de monitor são letras, números e traço; mesmo assim, só esses passam
        var p = principal.replace(/[^A-Za-z0-9_.-]/g, "")
        var cmd = "mkdir -p '" + pasta + "' && echo " + p + " > '" + pasta + "/monitor' && echo " + lado
                + " > '" + pasta + "/posicao' && echo " + orientacao
                + " > '" + pasta + "/orientacao' && hyprctl reload >/dev/null && sleep 0.5 && "
                + "\"$HOME/.config/hypr/scripts/extensao\" arrumar"
        Quickshell.execDetached(["sh", "-c", cmd])
        salvoPrincipal = principal
        salvoLado = lado
        salvoOrientacao = orientacao
        aviso = "aplicado: o outro " + nomesLado[lado] + ", " + nomesOrientacao[orientacao].toLowerCase()
    }

    Process {
        id: ler
        command: ["sh", "-c", "hyprctl monitors -j; echo '@@'; cat '" + mon.pasta + "/monitor' 2>/dev/null; echo '@@'; cat '" + mon.pasta + "/posicao' 2>/dev/null; echo '@@'; cat '" + mon.pasta + "/orientacao' 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                var partes = text.split("@@")
                try {
                    var lista = JSON.parse(partes[0])
                    var d = {}
                    mon.ligados = lista.map(function (m) {
                        var desc = (m.description || "").replace(/ \(.*\)$/, "")
                        d[m.name] = (desc ? desc + " · " : m.name + " · ") + m.width + "x" + m.height
                        return m.name
                    })
                    mon.detalhes = d
                } catch (e) {
                    mon.ligados = []
                }
                mon.salvoPrincipal = (partes[1] || "").trim() || "eDP-1"
                mon.salvoLado = (partes[2] || "").trim()
                mon.principal = mon.salvoPrincipal
                mon.lado = mon.salvoLado || "direita"
                var o = (partes[3] || "").trim()
                mon.salvoOrientacao = mon.orientacoes.indexOf(o) >= 0 ? o : "horizontal"
                mon.orientacao = mon.salvoOrientacao
            }
        }
    }

    IpcHandler {
        target: "monitores"
        function toggle(): void { mon.aberto ? mon.aberto = false : mon.abrir() }
        function abrir(): void { mon.abrir() }
        function fechar(): void { mon.aberto = false }
    }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    PanelWindow {
        visible: mon.aberto || mon.saida < 1
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: 0
        color: Tema.alfa("#000000", 0.35 * (1 - mon.saida))
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-monitores"
        // Fixo enquanto a janela existe (trocar com ela na tela prendia o teclado)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        MouseArea {
            anchors.fill: parent
            onClicked: mon.aberto = false
        }

        Rectangle {
            id: caixa
            width: 560
            height: coluna.implicitHeight + 44
            anchors.centerIn: parent
            anchors.verticalCenterOffset: mon.saida * 30
            opacity: 1 - mon.saida
            radius: 22
            color: Tema.alfa(Tema.fundo, 0.95)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)
            focus: mon.aberto

            MouseArea { anchors.fill: parent } // clique dentro não fecha

            Keys.onPressed: function (e) {
                if (!mon.aberto) { e.accepted = true; return } // saindo da tela
                if (e.key === Qt.Key_Escape) mon.aberto = false
                else if (e.key === Qt.Key_L || e.key === Qt.Key_Right) mon.lado = "direita"
                else if (e.key === Qt.Key_H || e.key === Qt.Key_Left) mon.lado = "esquerda"
                else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) mon.lado = "acima"
                else if (e.key === Qt.Key_J || e.key === Qt.Key_Down) mon.lado = "abaixo"
                else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) mon.trocarPrincipal()
                else if (e.key === Qt.Key_R) mon.girar()
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) mon.aplicar()
                else return
                e.accepted = true
            }

            Column {
                id: coluna
                x: 24
                y: 22
                width: parent.width - 48
                spacing: 16

                Text {
                    text: "Monitores"
                    color: Tema.texto
                    font.family: Tema.fonte
                    font.pixelSize: 22
                    font.weight: Font.Bold
                }

                // ── Principal ─────────────────────────────────────────────
                Column {
                    spacing: 8
                    Text {
                        text: "Principal (troca de workspace)  ·  Tab troca"
                        color: Tema.apagado
                        font.family: Tema.fonte
                        font.pixelSize: 12
                    }
                    Flow {
                        width: coluna.width
                        spacing: 8
                        Repeater {
                            model: mon.opcoesPrincipal
                            Rectangle {
                                id: chip
                                required property string modelData
                                readonly property bool escolhido: modelData === mon.principal
                                height: 30
                                width: rotulo.implicitWidth + 26
                                radius: 15
                                color: escolhido ? Tema.primaria : (toqueChip.containsMouse ? Tema.alfa(Tema.primaria, 0.2) : Tema.alfa(Tema.texto, 0.07))
                                Text {
                                    id: rotulo
                                    anchors.centerIn: parent
                                    text: chip.modelData + (mon.ligados.indexOf(chip.modelData) < 0 ? " (desligado)" : "")
                                    color: chip.escolhido ? Tema.fundo : Tema.texto
                                    font.family: Tema.fonte
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    id: toqueChip
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mon.principal = chip.modelData
                                }
                            }
                        }
                    }
                }

                // ── Desenho: o principal no meio, o outro do lado escolhido ─
                Item {
                    width: coluna.width
                    height: 250

                    Rectangle {
                        id: centro
                        width: 170
                        height: 96
                        anchors.centerIn: parent
                        radius: 12
                        color: Tema.alfa(Tema.primaria, 0.22)
                        border.width: 2
                        border.color: Tema.primaria
                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: mon.principal
                                color: Tema.texto
                                font.family: Tema.fonte
                                font.pixelSize: 15
                                font.weight: Font.Bold
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "principal · 一 二 三"
                                color: Tema.apagado
                                font.family: Tema.fonte
                                font.pixelSize: 11
                            }
                        }
                    }

                    Repeater {
                        model: [
                            { lado: "esquerda", tecla: "h", dx: -1, dy: 0 },
                            { lado: "direita", tecla: "l", dx: 1, dy: 0 },
                            { lado: "acima", tecla: "k", dx: 0, dy: -1 },
                            { lado: "abaixo", tecla: "j", dx: 0, dy: 1 }
                        ]
                        Rectangle {
                            id: vaga
                            required property var modelData
                            readonly property bool escolhida: modelData.lado === mon.lado
                            // a vaga escolhida desenha o outro monitor deitado ou em pé
                            readonly property bool emPe: escolhida && mon.emPe
                            width: emPe ? 66 : (modelData.dx !== 0 ? 120 : 150)
                            height: emPe ? 110 : (modelData.dx !== 0 ? 80 : 62)
                            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            x: centro.x + centro.width / 2 - width / 2 + modelData.dx * (centro.width / 2 + width / 2 + 14)
                            y: centro.y + centro.height / 2 - height / 2 + modelData.dy * (centro.height / 2 + height / 2 + 12)
                            radius: 10
                            color: escolhida ? Tema.alfa(Tema.terciaria, 0.3) : (toqueVaga.containsMouse ? Tema.alfa(Tema.texto, 0.08) : "transparent")
                            border.width: escolhida ? 2 : 1
                            border.color: escolhida ? Tema.terciaria : Tema.alfa(Tema.texto, 0.2)
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Column {
                                anchors.centerIn: parent
                                spacing: 2
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: vaga.escolhida ? (mon.outro || "outro monitor") : vaga.modelData.tecla
                                    color: vaga.escolhida ? Tema.texto : Tema.apagado
                                    font.family: Tema.fonte
                                    font.pixelSize: vaga.escolhida ? 13 : 15
                                    font.weight: Font.Bold
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    visible: vaga.escolhida
                                    text: "extensão"
                                    color: Tema.apagado
                                    font.family: Tema.fonte
                                    font.pixelSize: 11
                                }
                            }
                            MouseArea {
                                id: toqueVaga
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mon.lado = vaga.modelData.lado
                            }
                        }
                    }
                }

                // ── Orientação do outro monitor ──────────────────────────────
                Column {
                    spacing: 8
                    Text {
                        text: "Outro monitor  ·  r gira"
                        color: Tema.apagado
                        font.family: Tema.fonte
                        font.pixelSize: 12
                    }
                    Row {
                        spacing: 8
                        Repeater {
                            model: mon.orientacoes
                            Rectangle {
                                id: chipO
                                required property string modelData
                                readonly property bool escolhido: modelData === mon.orientacao
                                height: 30
                                width: rotuloO.implicitWidth + 26
                                radius: 15
                                color: escolhido ? Tema.terciaria : (toqueO.containsMouse ? Tema.alfa(Tema.terciaria, 0.2) : Tema.alfa(Tema.texto, 0.07))
                                Text {
                                    id: rotuloO
                                    anchors.centerIn: parent
                                    text: mon.nomesOrientacao[chipO.modelData]
                                    color: chipO.escolhido ? Tema.fundo : Tema.texto
                                    font.family: Tema.fonte
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }
                                MouseArea {
                                    id: toqueO
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mon.orientacao = chipO.modelData
                                }
                            }
                        }
                    }
                }

                Text {
                    width: coluna.width
                    wrapMode: Text.Wrap
                    text: mon.outro === ""
                          ? "Só um monitor ligado agora: a escolha vale quando ligar o outro."
                          : (mon.detalhes[mon.outro] || mon.outro) + " fica " + mon.nomesLado[mon.lado] + " do " + mon.principal
                            + ". CTRL + ALT + " + ({ direita: "L", esquerda: "H", acima: "K", abaixo: "J" })[mon.lado] + " leva o foco até ele."
                    color: Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 12
                }

                Row {
                    spacing: 12
                    Rectangle {
                        id: botao
                        height: 36
                        width: textoBotao.implicitWidth + 32
                        radius: 18
                        color: mon.mudou ? Tema.primaria : Tema.alfa(Tema.texto, 0.08)
                        Text {
                            id: textoBotao
                            anchors.centerIn: parent
                            text: mon.mudou ? "Aplicar (Enter)" : "Sem mudanças"
                            color: mon.mudou ? Tema.fundo : Tema.apagado
                            font.family: Tema.fonte
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mon.aplicar()
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: mon.aviso
                        color: Tema.secundaria
                        font.family: Tema.fonte
                        font.pixelSize: 12
                    }
                }

                Text {
                    text: "h j k l escolhe o lado · Tab troca o principal · r gira · Enter aplica · Esc fecha"
                    color: Tema.alfa(Tema.apagado, 0.8)
                    font.family: Tema.fonte
                    font.pixelSize: 10
                }
            }
        }
    }
}
