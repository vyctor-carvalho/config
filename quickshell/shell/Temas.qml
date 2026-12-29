// Seletor de tema (SUPER + T): lista dos temas na vertical, à esquerda, e uma
// prévia à direita com um terminal abrindo um código no Neovim, já com as cores
// do tema escolhido. Enter aplica de verdade (comando `tema`, em ~/.config/temas).
//   j/k ou ↑/↓ (ou scroll)  escolher     g/G  primeiro/último
//   Enter  aplicar          Esc  cancelar
// Paletas pelo scripts/temas (lê temas/paletas e nvim/lua/themes).
//   quickshell -c shell ipc call temas toggle
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: tem

    property bool aberto: false
    property var temas: []
    property int indice: 0
    readonly property var t: temas.length ? temas[indice] : null
    readonly property string script: Quickshell.shellDir.toString().replace("file://", "") + "/scripts/temas"
    readonly property string comando: Quickshell.env("HOME") + "/.config/temas/tema"

    // Cores da prévia, do tema escolhido (com a paleta do Neovim quando houver)
    function c(nome, reserva) {
        return t && t.cores[nome] ? t.cores[nome] : reserva
    }
    function nv(nomes, reserva) {
        if (t) for (var i = 0; i < nomes.length; i++) if (t.nvim[nomes[i]]) return t.nvim[nomes[i]]
        return reserva
    }
    function ansi(i) {
        return t ? t.ansi[i] : "#808080"
    }
    readonly property color pFundo: c("fundo", "#000000")
    readonly property color pTexto: c("texto", "#ffffff")
    readonly property color pPrimaria: c("primaria", "#ff79c6")
    readonly property color pSecundaria: c("secundaria", "#bd93f9")
    readonly property color pTerciaria: c("terciaria", pSecundaria)
    readonly property color pApagado: c("apagado", "#808080")
    readonly property color pBorda: c("borda", "#333333")
    readonly property color pSuperficie: c("superficie", "#222222")
    readonly property color pSelecao: c("selecao", "#333333")
    readonly property color pComentario: nv(["comment", "fujiGray"], pApagado)
    readonly property color pLinhaNr: nv(["line_nr"], pApagado)
    readonly property color pLinhaAtual: nv(["cursor_line"], pSuperficie)
    readonly property color pNrAtual: nv(["cursor_nr"], pPrimaria)
    readonly property var corDe: ({
        c: pComentario,           // comentário
        k: ansi(5),               // palavra-chave
        f: pPrimaria,             // função
        s: ansi(2),               // texto entre aspas
        n: ansi(3),               // número
        t: pSecundaria,           // embutido (require, ipairs, print)
        p: pApagado,              // pontuação
        v: pTexto                 // variável
    })

    // Código de exemplo: cada linha é uma lista de [texto, tipo]
    readonly property var codigo: [
        [["-- Troca o tema de todos os programas", "c"]],
        [["local ", "k"], ["tema", "v"], [" = ", "p"], ["require", "t"], ["(", "p"], ["\"temas\"", "s"], [")", "p"]],
        [],
        [["local function ", "k"], ["aplicar", "f"], ["(", "p"], ["nome", "v"], [", ", "p"], ["opcoes", "v"], [")", "p"]],
        [["  opcoes ", "v"], ["= ", "p"], ["opcoes ", "v"], ["or ", "k"], ["{}", "p"]],
        [["  local ", "k"], ["paleta", "v"], [" = ", "p"], ["tema", "v"], [".", "p"], ["carregar", "f"], ["(", "p"], ["nome", "v"], [")", "p"]],
        [["  if not ", "k"], ["paleta ", "v"], ["then", "k"]],
        [["    return ", "k"], ["nil", "n"], [", ", "p"], ["\"tema desconhecido: \"", "s"], [" .. ", "p"], ["nome", "v"]],
        [["  end", "k"]],
        [["  for ", "k"], ["_", "v"], [", ", "p"], ["app ", "v"], ["in ", "k"], ["ipairs", "t"], ["({ ", "p"], ["\"ghostty\"", "s"], [", ", "p"], ["\"tmux\"", "s"], [", ", "p"], ["\"nvim\"", "s"], [" }) ", "p"], ["do", "k"]],
        [["    tema", "v"], [".", "p"], ["gerar", "f"], ["(", "p"], ["app", "v"], [", ", "p"], ["paleta", "v"], [", ", "p"], ["opcoes", "v"], [".", "p"], ["forcar ", "v"], ["== ", "p"], ["true", "n"], [")", "p"]],
        [["  end", "k"]],
        [["  print", "t"], ["((", "p"], ["\"Tema: %s (%d cores)\"", "s"], ["):", "p"], ["format", "f"], ["(", "p"], ["nome", "v"], [", #", "p"], ["paleta", "v"], [".", "p"], ["ansi", "v"], ["))", "p"]],
        [["  return ", "k"], ["true", "n"]],
        [["end", "k"]],
        [],
        [["return ", "k"], ["aplicar", "v"]]
    ]
    readonly property int linhaCursor: 5 // a do cursor (destacada), contando do 0

    function abrir() {
        listar.running = true // abre quando a lista chegar
    }
    function fechar() {
        aberto = false
    }
    function mover(d) {
        if (temas.length) indice = (indice + d + temas.length) % temas.length
    }
    function aplicar() {
        if (!t) return
        aberto = false
        // O `tema` regera o Tema.qml e recarrega o Quickshell: espera o painel sumir
        Quickshell.execDetached(["bash", "-c", "sleep 0.25; \"$0\" \"$1\" >/dev/null 2>&1", comando, t.nome])
    }

    Process {
        id: listar
        command: [tem.script]
        stdout: StdioCollector {
            onStreamFinished: {
                try { tem.temas = JSON.parse(text) } catch (e) { tem.temas = [] }
                var i = tem.temas.findIndex(function (x) { return x.atual })
                tem.indice = i >= 0 ? i : 0
                tem.aberto = true
            }
        }
    }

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
            id: caixa
            anchors.fill: parent
            scale: 0.97 + 0.03 * (1 - tem.saida)
            opacity: 1 - tem.saida
            radius: 22
            color: Tema.alfa(Tema.fundo, 0.985)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)
            focus: true

            Keys.onPressed: function (e) {
                if (!tem.aberto) { e.accepted = true; return } // saindo da tela
                if (e.key === Qt.Key_J || e.key === Qt.Key_Down || e.key === Qt.Key_Tab) tem.mover(1)
                else if (e.key === Qt.Key_K || e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) tem.mover(-1)
                else if (e.key === Qt.Key_G) tem.indice = (e.modifiers & Qt.ShiftModifier) ? tem.temas.length - 1 : 0
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) tem.aplicar()
                else if (e.key === Qt.Key_Escape) tem.fechar()
                else return
                e.accepted = true
            }

            // ── Lista de temas (esquerda) ─────────────────────────────────
            Column {
                id: esquerda
                x: 18; y: 18
                width: 250
                height: parent.height - 36
                spacing: 12

                Row {
                    spacing: 10
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: String.fromCodePoint(0xf03d8)
                        color: Tema.primaria
                        font.family: Tema.icones
                        font.pixelSize: 24
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: "Temas"; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 17; font.weight: Font.Bold }
                        Text { text: tem.temas.length + " temas · muda tudo de uma vez"; color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11 }
                    }
                }

                Flickable {
                    id: rolagem
                    width: parent.width
                    height: parent.height - 60 - 12
                    contentHeight: lista.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Behavior on contentY { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    WheelHandler { onWheel: function (ev) { tem.mover(ev.angleDelta.y < 0 ? 1 : -1) } }

                    Column {
                    id: lista
                    width: rolagem.width
                    spacing: 6
                    Repeater {
                    model: tem.temas
                    Rectangle {
                        id: item
                        required property var modelData
                        required property int index
                        readonly property bool escolhido: index === tem.indice
                        width: lista.width
                        height: 58
                        // Rola a lista até o escolhido
                        onEscolhidoChanged: if (escolhido) {
                            if (y < rolagem.contentY) rolagem.contentY = y
                            else if (y + height > rolagem.contentY + rolagem.height) rolagem.contentY = y + height - rolagem.height
                        }
                        radius: 14
                        color: escolhido ? Tema.alfa(Tema.primaria, 0.16) : toque.containsMouse ? Tema.alfa(Tema.texto, 0.07) : Tema.alfa(Tema.texto, 0.03)
                        border.width: escolhido ? 1 : 0
                        border.color: Tema.alfa(Tema.primaria, 0.6)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Column {
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 24
                            spacing: 6
                            Row {
                                width: parent.width
                                spacing: 6
                                Text {
                                    width: parent.width - (marcaAtual.visible ? marcaAtual.width + 6 : 0)
                                    text: item.modelData.nome
                                    color: Tema.texto
                                    font.family: Tema.fonte
                                    font.pixelSize: 13
                                    font.weight: item.escolhido ? Font.Bold : Font.Normal
                                    elide: Text.ElideRight
                                }
                                Rectangle {
                                    id: marcaAtual
                                    visible: item.modelData.atual
                                    width: rotuloAtual.implicitWidth + 10; height: 16; radius: 6
                                    color: Tema.alfa(Tema.secundaria, 0.18)
                                    Text { id: rotuloAtual; anchors.centerIn: parent; text: "atual"; color: Tema.secundaria; font.family: Tema.fonte; font.pixelSize: 10; font.weight: Font.Bold }
                                }
                            }
                            // Amostra: fundo com as cores principais por cima
                            Rectangle {
                                width: parent.width
                                height: 14
                                radius: 5
                                color: item.modelData.cores.fundo || "#000"
                                border.width: 1
                                border.color: Tema.alfa(Tema.texto, 0.12)
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Repeater {
                                        model: ["primaria", "secundaria", "terciaria", "quaternaria", "texto", "apagado"]
                                        Rectangle {
                                            required property string modelData
                                            width: 26; height: 8; radius: 3
                                            color: item.modelData.cores[modelData] || "transparent"
                                        }
                                    }
                                }
                            }
                        }
                        MouseArea {
                            id: toque
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: tem.indice = item.index
                            onDoubleClicked: { tem.indice = item.index; tem.aplicar() }
                        }
                    }
                    }
                    }
                }
            }

            // ── Prévia (direita) ──────────────────────────────────────────
            Column {
                id: direita
                anchors.left: esquerda.right
                anchors.leftMargin: 18
                anchors.right: parent.right
                anchors.rightMargin: 18
                y: 18
                spacing: 12

                // Janela do terminal
                Rectangle {
                    id: janelaTerm
                    width: parent.width
                    height: 470
                    radius: 14
                    color: tem.pFundo
                    border.width: 2
                    border.color: tem.pPrimaria
                    clip: true
                    Behavior on color { ColorAnimation { duration: 180 } }

                    // Barra de título
                    Rectangle {
                        id: titulo
                        width: parent.width - 4; x: 2; y: 2
                        height: 30
                        radius: 12
                        color: tem.pSuperficie
                        Row {
                            x: 14; anchors.verticalCenter: parent.verticalCenter
                            spacing: 7
                            Repeater {
                                model: [1, 3, 2]
                                Rectangle { required property int modelData; width: 11; height: 11; radius: 6; color: tem.ansi(modelData) }
                            }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: "ghostty — nvim aplicar.lua"
                            color: tem.pApagado
                            font.family: Tema.icones
                            font.pixelSize: 11
                        }
                    }

                    // Código no Neovim
                    Column {
                        id: buffer
                        x: 2; width: parent.width - 4
                        anchors.top: titulo.bottom
                        anchors.topMargin: 8
                        Repeater {
                            model: tem.codigo
                            Rectangle {
                                id: linha
                                required property var modelData
                                required property int index
                                readonly property bool atual: index === tem.linhaCursor
                                width: buffer.width
                                height: 20
                                color: atual ? tem.pLinhaAtual : "transparent"
                                Text {
                                    id: nr
                                    width: 34
                                    horizontalAlignment: Text.AlignRight
                                    anchors.verticalCenter: parent.verticalCenter
                                    // Números relativos, como no Neovim
                                    text: linha.atual ? (linha.index + 1) : Math.abs(linha.index - tem.linhaCursor)
                                    color: linha.atual ? tem.pNrAtual : tem.pLinhaNr
                                    font.family: Tema.icones
                                    font.pixelSize: 12
                                    font.bold: linha.atual
                                }
                                Row {
                                    anchors.left: nr.right
                                    anchors.leftMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    Repeater {
                                        model: linha.modelData
                                        Text {
                                            required property var modelData
                                            text: modelData[0]
                                            color: tem.corDe[modelData[1]]
                                            font.family: Tema.icones
                                            font.pixelSize: 13
                                            font.italic: modelData[1] === "c"
                                        }
                                    }
                                }
                                // Cursor no meio da linha atual
                                Rectangle {
                                    visible: linha.atual
                                    x: nr.width + 14 + 8 * 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 8; height: 17
                                    color: tem.pPrimaria
                                    opacity: 0.85
                                }
                            }
                        }
                        // Linhas vazias depois do fim do arquivo
                        Repeater {
                            model: 2
                            Text { x: 28; text: "~"; color: tem.pLinhaNr; font.family: Tema.icones; font.pixelSize: 13; height: 20 }
                        }
                    }

                    // Barra de status do Neovim
                    Rectangle {
                        id: status
                        x: 2; width: parent.width - 4
                        anchors.bottom: tmux.top
                        height: 24
                        color: tem.pSuperficie
                        Row {
                            height: parent.height
                            Rectangle {
                                height: parent.height
                                width: modo.implicitWidth + 20
                                color: tem.pPrimaria
                                Text { id: modo; anchors.centerIn: parent; text: "NORMAL"; color: tem.pFundo; font.family: Tema.icones; font.pixelSize: 11; font.bold: true }
                            }
                            Rectangle {
                                height: parent.height
                                width: ramo.implicitWidth + 20
                                color: tem.pSelecao
                                Text { id: ramo; anchors.centerIn: parent; text: String.fromCodePoint(0xe725) + " nix-os"; color: tem.pSecundaria; font.family: Tema.icones; font.pixelSize: 11 }
                            }
                            Text {
                                leftPadding: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: String.fromCodePoint(0xe620) + " aplicar.lua"
                                color: tem.pTexto
                                font.family: Tema.icones
                                font.pixelSize: 11
                            }
                        }
                        Row {
                            anchors.right: parent.right
                            height: parent.height
                            Text { rightPadding: 12; anchors.verticalCenter: parent.verticalCenter; text: "utf-8  lua"; color: tem.pApagado; font.family: Tema.icones; font.pixelSize: 11 }
                            Rectangle {
                                height: parent.height
                                width: pos.implicitWidth + 20
                                color: tem.pPrimaria
                                Text { id: pos; anchors.centerIn: parent; text: (tem.linhaCursor + 1) + ":9"; color: tem.pFundo; font.family: Tema.icones; font.pixelSize: 11; font.bold: true }
                            }
                        }
                    }

                    // Barra do tmux
                    Rectangle {
                        id: tmux
                        x: 2; width: parent.width - 4
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2
                        height: 24
                        radius: 12
                        color: tem.pFundo
                        Row {
                            x: 10; height: parent.height
                            spacing: 6
                            Text { anchors.verticalCenter: parent.verticalCenter; text: "  dotfiles"; color: tem.pPrimaria; font.family: Tema.icones; font.pixelSize: 11; font.bold: true }
                            Repeater {
                                model: ["1:nvim", "2:zsh", "3:lazygit"]
                                Rectangle {
                                    required property string modelData
                                    required property int index
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 18; radius: 6
                                    width: janelaTmux.implicitWidth + 14
                                    color: index === 0 ? tem.pPrimaria : "transparent"
                                    Text { id: janelaTmux; anchors.centerIn: parent; text: parent.modelData; color: parent.index === 0 ? tem.pFundo : tem.pApagado; font.family: Tema.icones; font.pixelSize: 11 }
                                }
                            }
                        }
                        Text {
                            anchors.right: parent.right; anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: Qt.formatTime(new Date(), "hh:mm")
                            color: tem.pSecundaria
                            font.family: Tema.icones
                            font.pixelSize: 11
                        }
                    }
                }

                // As 16 cores do terminal
                Row {
                    spacing: 4
                    Repeater {
                        model: 16
                        Rectangle {
                            required property int index
                            width: (direita.width - 15 * 4) / 16
                            height: 18
                            radius: 5
                            color: tem.ansi(index)
                            border.width: 1
                            border.color: Tema.alfa(Tema.texto, 0.1)
                        }
                    }
                }

                // Nome, descrição e dicas
                Item {
                    width: parent.width
                    height: 36
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: tem.t ? tem.t.nome : ""; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 14; font.weight: Font.Bold }
                        Text { text: tem.t ? tem.t.descricao : ""; color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11 }
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "j/k escolher · Enter aplicar · Esc cancelar"
                        color: Tema.alfa(Tema.apagado, 0.9)
                        font.family: Tema.fonte
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
