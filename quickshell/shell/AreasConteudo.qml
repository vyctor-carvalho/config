// Conteúdo das áreas de trabalho: um cartão por área aberta, com a prévia das
// janelas no lugar em que estão (captura da janela; sem captura, o ícone do app).
// Usado no menu central (Central.qml).
//   h/l ←/→  escolher a área     j/k  escolher uma janela dela (embaixo)
//   Enter  ir para a área (ou para a janela escolhida)     1-9  ir direto
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

Item {
    id: ar

    property bool ativo: false
    property int sel: 0
    property int janela: -1 // janela escolhida na lista de baixo; -1 = a área
    readonly property var janelas: areas[sel] ? areas[sel].toplevels.values : []
    onSelChanged: janela = -1
    signal foi() // trocou de área: quem mostra pode fechar
    implicitHeight: conteudo.implicitHeight
    focus: true

    // Áreas normais (as especiais, como a "magic", ficam de fora), em ordem
    readonly property var areas: Hyprland.workspaces.values
        .filter(function (w) { return w.id > 0 })
        .sort(function (a, b) { return a.id - b.id })

    function iniciar() {
        Hyprland.refreshWorkspaces()
        Hyprland.refreshToplevels()
        var f = Hyprland.focusedWorkspace
        var i = f ? areas.indexOf(f) : -1
        sel = Math.max(0, i)
    }
    onAtivoChanged: if (ativo) iniciar()
    Component.onCompleted: if (ativo) iniciar()
    onAreasChanged: sel = Math.max(0, Math.min(sel, areas.length - 1))

    function ir(w) {
        if (!w) return
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.focus({ workspace = " + w.id + " })"])
        foi()
    }
    function irJanela(t) {
        if (!t) return
        Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:' + (t.address.startsWith("0x") ? "" : "0x") + t.address + '" })'])
        foi()
    }
    function nomeApp(t) {
        var c = t && t.lastIpcObject ? (t.lastIpcObject["class"] || "") : ""
        var e = c ? DesktopEntries.heuristicLookup(c) : null
        return e ? e.name : c.replace(/^.*\./, "")
    }
    function icone(t) {
        var c = t && t.lastIpcObject ? (t.lastIpcObject["class"] || "") : ""
        var e = c ? DesktopEntries.heuristicLookup(c) : null
        return Quickshell.iconPath(e ? e.icon : c, "application-x-executable")
    }

    Keys.onPressed: function (e) {
        if (e.key === Qt.Key_H || e.key === Qt.Key_Left) sel = Math.max(0, sel - 1)
        else if (e.key === Qt.Key_L || e.key === Qt.Key_Right) sel = Math.min(areas.length - 1, sel + 1)
        else if (e.key === Qt.Key_J || e.key === Qt.Key_Down) janela = Math.min(janelas.length - 1, janela + 1)
        else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) janela = Math.max(-1, janela - 1)
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) janela >= 0 ? irJanela(janelas[janela]) : ir(areas[sel])
        else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_9) {
            var n = e.key - Qt.Key_0
            ir(areas.filter(function (w) { return w.id === n })[0])
        }
        else return
        e.accepted = true
    }

    Column {
        id: conteudo
        width: parent.width
        spacing: 14

        Row {
            spacing: 12
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String.fromCodePoint(0xf0570)
                color: Tema.primaria
                font.family: Tema.icones
                font.pixelSize: 24
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text { text: "Áreas de trabalho"; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 17; font.weight: Font.Bold }
                Text {
                    text: ar.areas.length + (ar.areas.length === 1 ? " área aberta" : " áreas abertas")
                    color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11
                }
            }
        }

        ListView {
            id: lista
            width: parent.width
            // Cartões grandes, mas deixando os vizinhos aparecerem dos lados
            height: Math.max(220, Math.min(ar.height - 50 - 24 - 28 - 120, width * 0.6 * 9 / 16 + 44))
            orientation: ListView.Horizontal
            spacing: 14
            clip: true
            model: ar.areas
            currentIndex: ar.sel
            highlightMoveDuration: 200
            preferredHighlightBegin: width * 0.1
            preferredHighlightEnd: width * 0.9
            highlightRangeMode: ListView.ApplyRange
            boundsBehavior: Flickable.StopAtBounds

            delegate: Item {
                id: cartao
                required property var modelData
                required property int index
                readonly property var w: modelData
                readonly property bool escolhido: index === ar.sel
                readonly property var mon: w.monitor
                // Tamanho lógico do monitor (as janelas vêm em coordenadas lógicas)
                readonly property real monX: mon ? mon.x : 0
                readonly property real monY: mon ? mon.y : 0
                readonly property real monW: mon ? mon.width / mon.scale : 1536
                readonly property real monH: mon ? mon.height / mon.scale : 864
                // A prévia usa a altura toda (menos o nome embaixo), na proporção da tela
                width: Math.min(lista.width * 0.6, (lista.height - 44) * monW / monH)
                height: lista.height

                Rectangle {
                    id: tela
                    width: parent.width
                    height: width * cartao.monH / cartao.monW
                    radius: 14
                    color: Tema.alfa(Tema.superficie, 0.9)
                    border.width: cartao.escolhido ? 2 : 1
                    border.color: cartao.escolhido ? Tema.primaria : Tema.alfa(Tema.borda, 0.9)
                    scale: cartao.escolhido ? 1 : 0.94
                    Behavior on scale { NumberAnimation { duration: 160 } }
                    clip: true

                    readonly property real k: width / cartao.monW

                    Repeater {
                        model: cartao.w.toplevels.values
                        Rectangle {
                            id: janela
                            required property var modelData
                            readonly property var o: modelData.lastIpcObject || {}
                            readonly property var at: o.at || [0, 0]
                            readonly property var tam: o.size || [cartao.monW, cartao.monH]
                            x: (at[0] - cartao.monX) * tela.k
                            y: (at[1] - cartao.monY) * tela.k
                            width: Math.max(8, tam[0] * tela.k)
                            height: Math.max(8, tam[1] * tela.k)
                            radius: 6
                            color: Tema.alfa(Tema.fundo, 0.9)
                            border.width: 1
                            border.color: Tema.alfa(Tema.primaria, 0.35)
                            clip: true
                            ScreencopyView {
                                id: captura
                                anchors.fill: parent
                                anchors.margins: 1
                                captureSource: ar.ativo && janela.modelData.wayland ? janela.modelData.wayland : null
                                live: false
                            }
                            IconImage {
                                visible: !captura.hasContent
                                anchors.centerIn: parent
                                implicitSize: Math.min(parent.width, parent.height) * 0.45
                                source: ar.icone(janela.modelData)
                            }
                        }
                    }

                    Text {
                        visible: cartao.w.toplevels.values.length === 0
                        anchors.centerIn: parent
                        text: "vazia"
                        color: Tema.apagado
                        font.family: Tema.fonte
                        font.pixelSize: 12
                    }
                }

                Row {
                    anchors.top: tela.bottom
                    anchors.topMargin: 10
                    x: 6
                    width: parent.width - 12
                    spacing: 8
                    Rectangle {
                        width: 24; height: 24; radius: 8
                        color: cartao.w.focused ? Tema.primaria : Tema.alfa(Tema.primaria, 0.18)
                        Text {
                            anchors.centerIn: parent
                            text: cartao.w.name
                            color: cartao.w.focused ? Tema.fundo : Tema.primaria
                            font.family: Tema.fonte
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 32
                        elide: Text.ElideRight
                        text: {
                            var ts = cartao.w.toplevels.values
                            if (ts.length === 0) return "sem janelas"
                            var nomes = ts.map(function (t) { return (t.lastIpcObject && t.lastIpcObject["class"] || "").replace(/^.*\./, "") })
                            return (cartao.w.focused ? "aqui · " : "") + nomes.join(", ")
                        }
                        color: cartao.escolhido ? Tema.texto : Tema.apagado
                        font.family: Tema.fonte
                        font.pixelSize: 12
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { ar.sel = cartao.index; ar.ir(cartao.w) }
                }
            }
        }

        // Janelas da área escolhida (j/k, Enter vai direto para ela)
        Flickable {
            id: rolagemJanelas
            width: parent.width
            height: Math.max(0, ar.height - lista.height - 50 - 28 - 14 * 3)
            visible: height > 30
            contentHeight: colJanelas.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: colJanelas
                width: parent.width
                spacing: 4
                Text {
                    text: (ar.areas[ar.sel] ? "JANELAS DA ÁREA " + ar.areas[ar.sel].name : "")
                    color: Tema.alfa(Tema.apagado, 0.85)
                    font.family: Tema.fonte; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1
                    leftPadding: 4; bottomPadding: 2
                }
                Repeater {
                    model: ar.janelas
                    Rectangle {
                        id: linhaJanela
                        required property var modelData
                        required property int index
                        readonly property bool escolhida: index === ar.janela
                        width: colJanelas.width
                        height: 40
                        radius: 10
                        color: escolhida ? Tema.alfa(Tema.primaria, 0.16) : toqueJanela.containsMouse ? Tema.alfa(Tema.texto, 0.06) : Tema.alfa(Tema.texto, 0.03)
                        border.width: escolhida ? 1 : 0
                        border.color: Tema.alfa(Tema.primaria, 0.55)
                        onEscolhidaChanged: if (escolhida) {
                            if (y < rolagemJanelas.contentY) rolagemJanelas.contentY = y
                            else if (y + height > rolagemJanelas.contentY + rolagemJanelas.height) rolagemJanelas.contentY = y + height - rolagemJanelas.height
                        }
                        IconImage {
                            id: icJanela
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 22
                            source: ar.icone(linhaJanela.modelData)
                        }
                        Text {
                            anchors.left: icJanela.right
                            anchors.leftMargin: 10
                            anchors.right: appJanela.left
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: linhaJanela.modelData.title
                            color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                        Text {
                            id: appJanela
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: ar.nomeApp(linhaJanela.modelData)
                            color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11
                        }
                        MouseArea {
                            id: toqueJanela
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: ar.irJanela(linhaJanela.modelData)
                        }
                    }
                }
            }
        }

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "h/l área · j/k janela · Enter ir · 1-9 direto"
            color: Tema.alfa(Tema.apagado, 0.8)
            font.family: Tema.fonte
            font.pixelSize: 10
        }
    }
}
