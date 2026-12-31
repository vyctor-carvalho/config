// Conteúdo dos wallpapers para o menu central: as imagens da pasta atual em
// miniaturas (o seletor de tela cheia continua no SUPER + W).
//   h/j/k/l ou setas  escolher     Enter  aplicar     r  aleatório
// Usa o hypr/scripts/wallpaper (lista, set, random).
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: wp

    property bool ativo: false
    property var imagens: []
    property string pasta: ""
    property string atual: ""
    property int sel: 0
    readonly property string script: Quickshell.env("HOME") + "/.config/hypr/scripts/wallpaper"
    focus: true
    implicitHeight: 480

    onAtivoChanged: if (ativo) listar.running = true
    Component.onCompleted: if (ativo) listar.running = true

    function aplicar(i) {
        var c = imagens[i]
        if (!c) return
        atual = c
        Quickshell.execDetached([script, "set", c])
    }
    function aleatorio() {
        Quickshell.execDetached(["bash", "-c", "\"$0\" random; sleep 1.2", script])
        releitura.restart()
    }
    function nome(c) { return c.split("/").pop().replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ") }

    Process {
        id: listar
        command: [wp.script, "lista"]
        stdout: StdioCollector {
            onStreamFinished: {
                var l = text.split("\n").filter(function (s) { return s !== "" })
                wp.pasta = l[0] || ""
                wp.atual = l[1] || ""
                wp.imagens = l.slice(3)
                var i = wp.imagens.indexOf(wp.atual)
                wp.sel = i >= 0 ? i : 0
            }
        }
    }
    Timer { id: releitura; interval: 1500; onTriggered: listar.running = true }

    Keys.onPressed: function (e) {
        var n = imagens.length, c = grade.colunas
        if (e.key === Qt.Key_L || e.key === Qt.Key_Right) sel = Math.min(n - 1, sel + 1)
        else if (e.key === Qt.Key_H || e.key === Qt.Key_Left) sel = Math.max(0, sel - 1)
        else if (e.key === Qt.Key_J || e.key === Qt.Key_Down) sel = Math.min(n - 1, sel + c)
        else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) sel = Math.max(0, sel - c)
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) aplicar(sel)
        else if (e.key === Qt.Key_R) aleatorio()
        else return
        e.accepted = true
    }

    Row {
        id: topo
        spacing: 12
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: String.fromCodePoint(0xf02e9)
            color: Tema.primaria
            font.family: Tema.icones
            font.pixelSize: 24
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Text { text: "Wallpapers"; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 17; font.weight: Font.Bold }
            Text {
                text: wp.imagens.length + " imagens · " + wp.pasta.replace(Quickshell.env("HOME"), "~")
                color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11
            }
        }
    }

    GridView {
        id: grade
        anchors.top: topo.bottom
        anchors.topMargin: 14
        anchors.bottom: dica.top
        anchors.bottomMargin: 10
        width: parent.width
        readonly property int colunas: Math.max(2, Math.floor(width / 190))
        cellWidth: width / colunas
        cellHeight: cellWidth * 9 / 16 + 30
        clip: true
        model: wp.imagens
        currentIndex: wp.sel
        highlightFollowsCurrentItem: false
        boundsBehavior: Flickable.StopAtBounds
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

        delegate: Item {
            id: cel
            required property string modelData
            required property int index
            readonly property bool escolhida: index === wp.sel
            readonly property bool eAtual: modelData === wp.atual
            width: grade.cellWidth
            height: grade.cellHeight
            Rectangle {
                id: moldura
                x: 5; y: 5
                width: parent.width - 10
                height: width * 9 / 16
                radius: 12
                color: Tema.alfa(Tema.superficie, 0.9)
                border.width: cel.escolhida ? 2 : 0
                border.color: Tema.primaria
                scale: cel.escolhida ? 1 : 0.95
                Behavior on scale { NumberAnimation { duration: 140 } }
                Image {
                    anchors.fill: parent
                    anchors.margins: cel.escolhida ? 3 : 0
                    source: "file://" + cel.modelData
                    sourceSize.width: 360
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    clip: true
                }
                Rectangle {
                    visible: cel.eAtual
                    anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 8
                    width: rotulo.implicitWidth + 12; height: 18; radius: 6
                    color: Tema.alfa(Tema.fundo, 0.85)
                    Text { id: rotulo; anchors.centerIn: parent; text: "atual"; color: Tema.secundaria; font.family: Tema.fonte; font.pixelSize: 10; font.weight: Font.Bold }
                }
            }
            Text {
                anchors.top: moldura.bottom
                anchors.topMargin: 4
                x: 8
                width: parent.width - 16
                text: wp.nome(cel.modelData)
                color: cel.escolhida ? Tema.texto : Tema.apagado
                font.family: Tema.fonte
                font.pixelSize: 11
                elide: Text.ElideRight
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: { wp.sel = cel.index; wp.aplicar(cel.index) }
            }
        }
    }

    Text {
        id: dica
        anchors.bottom: parent.bottom
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: "hjkl escolher · Enter aplicar · r aleatório · tela cheia no SUPER + W"
        color: Tema.alfa(Tema.apagado, 0.8)
        font.family: Tema.fonte
        font.pixelSize: 10
    }
}
