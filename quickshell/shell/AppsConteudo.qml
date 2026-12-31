// Conteúdo dos apps para o menu central: barra de pesquisa e os apps embaixo,
// os mais usados primeiro (as mesmas contagens do lançador, SUPER + R).
//   Na grade:  h/j/k/l ou setas  escolher     Enter  abrir
//              / ou i  pesquisar  (qualquer outra letra também começa a pesquisa)
//   Pesquisando:  setas ou Ctrl + h/j/k/l  escolher     Enter  abrir     Esc  volta à grade
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

Item {
    id: ap

    property bool ativo: false
    property int sel: 0
    property var usos: ({})
    signal abriu() // abriu um app: quem mostra pode fechar
    focus: true
    implicitHeight: 480
    readonly property string arqUsos: Quickshell.env("HOME") + "/.local/state/quickshell/lancador.json"
    readonly property string consulta: campo.text.trim().toLowerCase()
    readonly property bool pesquisando: campo.activeFocus

    onAtivoChanged: if (ativo) iniciar()
    Component.onCompleted: if (ativo) iniciar()
    function iniciar() {
        campo.text = ""
        sel = 0
        lerUsos.running = true
        ap.forceActiveFocus()
    }

    // Pontos de um texto para a busca: começo > começo de palavra > no meio
    function pontuar(t, q) {
        t = (t || "").toLowerCase()
        if (!t) return -1
        if (t.startsWith(q)) return 100
        if (t.indexOf(" " + q) >= 0 || t.indexOf("-" + q) >= 0) return 70
        if (t.indexOf(q) >= 0) return 40
        return -1
    }
    readonly property var apps: {
        var q = consulta
        var l = []
        DesktopEntries.applications.values.forEach(function (e) {
            if (e.noDisplay) return
            var p = 0
            if (q !== "") {
                p = Math.max(pontuar(e.name, q), pontuar(e.genericName, q) - 25, pontuar((e.keywords || []).join(" "), q) - 30)
                if (p < 0) return
            }
            l.push({ e: e, p: p + Math.min((usos[e.id] || 0) * 3, 40) })
        })
        return l.sort(function (a, b) { return b.p - a.p || a.e.name.localeCompare(b.e.name) }).map(function (x) { return x.e })
    }
    onAppsChanged: sel = Math.max(0, Math.min(sel, apps.length - 1))

    function icone(nome) {
        if (!nome) return Quickshell.iconPath("application-x-executable", true)
        if (nome.startsWith("/")) return "file://" + nome
        return Quickshell.iconPath(nome, true) || Quickshell.iconPath("application-x-executable", true)
    }
    function abrir(e) {
        if (!e) return
        var m = Object.assign({}, usos)
        m[e.id] = (m[e.id] || 0) + 1
        usos = m
        Quickshell.execDetached(["bash", "-c", 'mkdir -p "$(dirname "$1")" && printf %s "$2" > "$1"', "_", arqUsos, JSON.stringify(usos)])
        if (e.runInTerminal) Quickshell.execDetached(["ghostty", "-e"].concat(e.command))
        else e.execute()
        abriu()
    }
    Process {
        id: lerUsos
        command: ["cat", ap.arqUsos]
        stdout: StdioCollector { onStreamFinished: { try { ap.usos = JSON.parse(text) } catch (e) { } } }
    }

    function mover(dx, dy) {
        var n = apps.length, c = grade.colunas
        if (n === 0) return
        sel = Math.max(0, Math.min(n - 1, sel + dx + dy * c))
    }

    // Na grade
    Keys.onPressed: function (e) {
        var k = e.key
        if (k === Qt.Key_H || k === Qt.Key_Left) mover(-1, 0)
        else if (k === Qt.Key_L || k === Qt.Key_Right) mover(1, 0)
        else if (k === Qt.Key_J || k === Qt.Key_Down) mover(0, 1)
        else if (k === Qt.Key_K || k === Qt.Key_Up) mover(0, -1)
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) abrir(apps[sel])
        else if (k === Qt.Key_Slash || k === Qt.Key_I) campo.forceActiveFocus()
        else if (k === Qt.Key_Q || k === Qt.Key_Escape) return // o menu volta/fecha
        else if (e.text.length === 1 && /\S/.test(e.text) && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
            // Qualquer outra letra começa a pesquisa com ela
            campo.text = e.text
            campo.forceActiveFocus()
        }
        else return
        e.accepted = true
    }

    // ── Pesquisa ─────────────────────────────────────────────────────────
    Rectangle {
        id: barra
        width: parent.width
        height: 42
        radius: 14
        color: Tema.alfa(Tema.texto, 0.06)
        border.width: 1.5
        border.color: campo.activeFocus ? Tema.alfa(Tema.primaria, 0.8) : Tema.alfa(Tema.borda, 0.9)
        Text {
            id: lupa
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            text: String.fromCodePoint(0xf0349)
            color: campo.activeFocus ? Tema.primaria : Tema.apagado
            font.family: Tema.icones
            font.pixelSize: 17
        }
        TextField {
            id: campo
            anchors.left: lupa.right
            anchors.leftMargin: 8
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            background: null
            color: Tema.texto
            selectionColor: Tema.alfa(Tema.primaria, 0.4)
            placeholderText: campo.activeFocus ? "Pesquisar apps…" : "Pesquisar apps (/ ou comece a digitar)"
            placeholderTextColor: Tema.alfa(Tema.apagado, 0.8)
            font.family: Tema.fonte
            font.pixelSize: 14
            Keys.onPressed: function (e) {
                var ctrl = e.modifiers & Qt.ControlModifier
                var k = e.key
                if (k === Qt.Key_Escape) ap.forceActiveFocus()
                else if (k === Qt.Key_Return || k === Qt.Key_Enter) ap.abrir(ap.apps[ap.sel])
                else if (k === Qt.Key_Down || (ctrl && k === Qt.Key_J)) ap.mover(0, 1)
                else if (k === Qt.Key_Up || (ctrl && k === Qt.Key_K)) ap.mover(0, -1)
                else if ((ctrl && k === Qt.Key_L) || (k === Qt.Key_Right && cursorPosition === text.length)) ap.mover(1, 0)
                else if ((ctrl && k === Qt.Key_H) || (k === Qt.Key_Left && cursorPosition === 0)) ap.mover(-1, 0)
                else if (k === Qt.Key_Backspace && text === "") ap.forceActiveFocus()
                else return
                e.accepted = true
            }
            onTextChanged: ap.sel = 0
        }
    }

    // ── Apps ─────────────────────────────────────────────────────────────
    GridView {
        id: grade
        anchors.top: barra.bottom
        anchors.topMargin: 12
        anchors.bottom: dica.top
        anchors.bottomMargin: 8
        width: parent.width
        readonly property int colunas: Math.max(3, Math.floor(width / 108))
        cellWidth: width / colunas
        cellHeight: 100
        clip: true
        model: ap.apps
        currentIndex: ap.sel
        highlightFollowsCurrentItem: false
        boundsBehavior: Flickable.StopAtBounds
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)

        delegate: Item {
            id: cel
            required property var modelData
            required property int index
            readonly property bool escolhido: index === ap.sel
            width: grade.cellWidth
            height: grade.cellHeight
            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: 14
                color: cel.escolhido ? Tema.alfa(Tema.primaria, 0.16) : toque.containsMouse ? Tema.alfa(Tema.texto, 0.06) : "transparent"
                border.width: cel.escolhido ? 1 : 0
                border.color: Tema.alfa(Tema.primaria, 0.55)
                Image {
                    id: ic
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 12
                    width: 44; height: 44
                    sourceSize: Qt.size(88, 88)
                    source: ap.icone(cel.modelData.icon)
                    asynchronous: true
                }
                Text {
                    anchors.top: ic.bottom
                    anchors.topMargin: 6
                    x: 6
                    width: parent.width - 12
                    horizontalAlignment: Text.AlignHCenter
                    text: cel.modelData.name
                    color: cel.escolhido ? Tema.texto : Tema.alfa(Tema.texto, 0.8)
                    font.family: Tema.fonte
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }
            MouseArea {
                id: toque
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { ap.sel = cel.index; ap.abrir(cel.modelData) }
            }
        }

        Text {
            anchors.centerIn: parent
            visible: ap.apps.length === 0
            text: "Nenhum app com «" + campo.text + "»"
            color: Tema.apagado
            font.family: Tema.fonte
            font.pixelSize: 13
        }
    }

    Text {
        id: dica
        anchors.bottom: parent.bottom
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: ap.pesquisando
            ? "setas ou Ctrl+hjkl escolher · Enter abrir · Esc volta à grade"
            : "hjkl escolher · Enter abrir · / ou qualquer letra pesquisa"
        color: Tema.alfa(Tema.apagado, 0.8)
        font.family: Tema.fonte
        font.pixelSize: 10
    }
}
