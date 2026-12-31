// Conteúdo das áreas de trabalho: um cartão por área aberta, com a prévia das
// janelas no lugar em que estão (captura da janela; sem captura, o ícone do app).
// Usado no menu central (Central.qml).
//   h/l ←/→  escolher     Enter  ir para a área     1-9  ir direto
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

Item {
    id: ar

    property bool ativo: false
    property int sel: 0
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
    function icone(t) {
        var c = t && t.lastIpcObject ? (t.lastIpcObject["class"] || "") : ""
        var e = c ? DesktopEntries.heuristicLookup(c) : null
        return Quickshell.iconPath(e ? e.icon : c, "application-x-executable")
    }

    Keys.onPressed: function (e) {
        if (e.key === Qt.Key_H || e.key === Qt.Key_Left) sel = Math.max(0, sel - 1)
        else if (e.key === Qt.Key_L || e.key === Qt.Key_Right) sel = Math.min(areas.length - 1, sel + 1)
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) ir(areas[sel])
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
            height: 250
            orientation: ListView.Horizontal
            spacing: 14
            clip: true
            model: ar.areas
            currentIndex: ar.sel
            highlightMoveDuration: 200
            preferredHighlightBegin: width / 2 - 140
            preferredHighlightEnd: width / 2 + 140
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
                width: 280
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

        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: "h/l escolher · Enter ir · 1-9 direto"
            color: Tema.alfa(Tema.apagado, 0.8)
            font.family: Tema.fonte
            font.pixelSize: 10
        }
    }
}
