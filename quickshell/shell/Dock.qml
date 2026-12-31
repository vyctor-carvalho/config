// Dock: some sozinha e aparece ao encostar o mouse na
// borda de baixo; some de novo ~0,6 s depois que o mouse sai.
//   menu central | apps fixados (dock_apps) | apps abertos que não estão fixados
// Clique: foca o app (clicar de novo alterna entre as janelas dele) ou abre ·
// botão do meio: nova janela. Apps fixados: edite quickshell/shell/dock_apps.
//   quickshell -c shell ipc call dock mostrar
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

Scope {
    id: dock

    readonly property string pasta: Quickshell.env("HOME") + "/.config/quickshell/shell"
    readonly property string clique: pasta + "/scripts/dock-click"
    readonly property int tamanho: 34

    property bool mostrando: false
    function mostrar() { mostrando = true; esconder.restart() }

    IpcHandler {
        target: "dock"
        function mostrar(): void { dock.mostrar() }
        function esconder(): void { dock.mostrando = false }
        function toggle(): void { dock.mostrando ? dock.mostrando = false : dock.mostrar() }
    }

    // Some depois de ~0,6 s fora da dock (o hover reinicia a contagem)
    Timer {
        id: esconder
        interval: 600
        onTriggered: if (!hoverDock.hovered && !hoverFaixa.hovered) dock.mostrando = false
    }

    // ── Apps ─────────────────────────────────────────────────────────────
    // dock_apps: classe | comando | nome | ícone (opcional)
    property var fixados: []
    FileView {
        path: dock.pasta + "/dock_apps"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            dock.fixados = text().split("\n").filter(function (l) { return l.trim() !== "" && !l.trim().startsWith("#") })
                .map(function (l) {
                    var p = l.split("|").map(function (x) { return x.trim() })
                    return { classe: p[0], nome: p[2] || p[0], icone: p[3] || "" }
                })
        }
    }

    // Classes com janela aberta (fora das áreas especiais, como a das escondidas)
    readonly property var abertos: {
        var l = []
        Hyprland.toplevels.values.forEach(function (t) {
            if (!t.workspace || t.workspace.id <= 0 || !t.wayland) return
            var c = t.wayland.appId || ""
            if (c && l.indexOf(c.toLowerCase()) < 0) l.push(c.toLowerCase())
        })
        return l
    }
    readonly property string ativo: ToplevelManager.activeToplevel ? (ToplevelManager.activeToplevel.appId || "").toLowerCase() : ""

    readonly property var extras: {
        var vistos = fixados.map(function (f) { return f.classe.toLowerCase() })
        var l = []
        Hyprland.toplevels.values.forEach(function (t) {
            if (!t.workspace || t.workspace.id <= 0 || !t.wayland) return
            var c = t.wayland.appId || ""
            if (!c || vistos.indexOf(c.toLowerCase()) >= 0) return
            vistos.push(c.toLowerCase())
            var e = DesktopEntries.heuristicLookup(c)
            l.push({ classe: c, nome: e ? e.name : c, icone: "" })
        })
        return l
    }

    function icone(app) {
        var nome = app.icone
        if (!nome) {
            var e = DesktopEntries.heuristicLookup(app.classe)
            nome = e ? e.icon : app.classe
        }
        return Quickshell.iconPath(nome, true)
    }

    // ── Dica ─────────────────────────────────────────────────────────────
    property string dicaTexto: ""
    property real dicaX: 0
    property bool dicaVisivel: false
    property var dicaAlvo: null
    Timer {
        id: esperaDica
        interval: 500
        onTriggered: if (dock.dicaAlvo) {
            dock.dicaX = dock.dicaAlvo.mapToItem(null, dock.dicaAlvo.width / 2, 0).x
            dock.dicaVisivel = true
        }
    }
    function mostrarDica(a, t) { dicaVisivel = false; dicaAlvo = a; dicaTexto = t; esperaDica.restart() }
    function esconderDica(a) { if (dicaAlvo === a) { esperaDica.stop(); dicaVisivel = false; dicaAlvo = null } }

    // ── Peças ────────────────────────────────────────────────────────────
    component ItemDock: Item {
        id: it
        property var app
        readonly property bool rodando: dock.abertos.indexOf(app.classe.toLowerCase()) >= 0
        readonly property bool focado: dock.ativo === app.classe.toLowerCase()
        width: dock.tamanho + 12
        height: dock.tamanho + 15
        Rectangle {
            anchors.fill: parent
            radius: 12
            color: toque.containsMouse ? Tema.alfa(Tema.primaria, 0.16)
                 : it.focado ? Tema.alfa(Tema.secundaria, 0.12) : "transparent"
        }
        IconImage {
            id: img
            x: 6; y: 4
            implicitSize: dock.tamanho
            source: dock.icone(it.app)
            visible: status === Image.Ready
        }
        Text {
            anchors.centerIn: img
            visible: !img.visible
            text: (it.app.nome || "?").charAt(0).toUpperCase()
            color: Tema.secundaria; font.family: Tema.fonte; font.pixelSize: 18; font.weight: Font.Bold
        }
        // Ponto: aberto (curto) · em foco (comprido e rosa)
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: img.y + dock.tamanho + 4
            width: it.focado ? 14 : 4; height: 4
            radius: 2
            color: it.focado ? Tema.primaria : it.rodando ? Tema.secundaria : "transparent"
            Behavior on width { NumberAnimation { duration: 150 } }
        }
        MouseArea {
            id: toque
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            onContainsMouseChanged: containsMouse ? dock.mostrarDica(it, it.app.nome) : dock.esconderDica(it)
            onClicked: function (m) {
                dock.esconderDica(it)
                Quickshell.execDetached([dock.clique, m.button === Qt.MiddleButton ? "new" : "focus", it.app.classe])
            }
        }
    }

    component Separador: Rectangle {
        width: 1
        height: dock.tamanho - 14
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        color: Tema.alfa(Tema.secundaria, 0.25)
    }

    // ── Faixa invisível na borda de baixo: encostar o mouse mostra a dock ──
    PanelWindow {
        anchors.bottom: true
        implicitWidth: screen ? screen.width * 0.4 : 600
        implicitHeight: 3
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "qs-dock-faixa"
        Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.01) }
        HoverHandler {
            id: hoverFaixa
            onHoveredChanged: if (hovered) dock.mostrar()
        }
    }

    // ── Dock ──
    property real saida: mostrando ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    PanelWindow {
        id: janelaDock
        visible: dock.mostrando || dock.saida < 1
        anchors.bottom: true
        implicitWidth: caixa.width
        implicitHeight: caixa.height + 6
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "qs-dock"

        HoverHandler {
            id: hoverDock
            onHoveredChanged: if (!hovered) esconder.restart()
        }

        Rectangle {
            id: caixa
            y: dock.saida * (height + 8)
            opacity: 1 - dock.saida * 0.6
            width: linha.width + 16
            height: linha.height + 8
            radius: 18
            color: Tema.alfa(Tema.fundo, 0.62)
            border.width: 1
            border.color: Tema.alfa(Tema.secundaria, 0.35)

            Row {
                id: linha
                x: 8; y: 5
                spacing: 4

                // Menu central
                Item {
                    id: btMenu
                    width: 46
                    height: dock.tamanho + 15
                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: toqueMenu.containsMouse ? Tema.alfa(Tema.primaria, 0.16) : "transparent"
                    }
                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -2
                        text: String.fromCodePoint(0xf313)
                        color: toqueMenu.containsMouse ? Tema.secundaria : Tema.primaria
                        font.family: Tema.icones; font.pixelSize: 24
                    }
                    MouseArea {
                        id: toqueMenu
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: containsMouse ? dock.mostrarDica(btMenu, "menu central (SUPER + Espaço)") : dock.esconderDica(btMenu)
                        onClicked: {
                            dock.esconderDica(btMenu)
                            Quickshell.execDetached(["quickshell", "-c", "shell", "ipc", "call", "central", "toggle"])
                        }
                    }
                }
                Separador {}
                Repeater {
                    model: dock.fixados
                    ItemDock { required property var modelData; app: modelData }
                }
                Separador { visible: dock.extras.length > 0 }
                Repeater {
                    model: dock.extras
                    ItemDock { required property var modelData; app: modelData }
                }
            }
        }
    }

    // Dica acima do item (presa na janela: âncora em item derruba o Quickshell 0.3)
    PopupWindow {
        visible: janelaDock.visible && dock.dicaVisivel && dock.mostrando
        anchor.window: janelaDock
        anchor.rect.x: dock.dicaX - width / 2
        anchor.rect.y: -height - 4
        implicitWidth: textoDica.implicitWidth + 16
        implicitHeight: textoDica.implicitHeight + 10
        color: "transparent"
        Rectangle {
            anchors.fill: parent
            radius: 8
            color: Tema.alfa(Tema.fundo, 0.95)
            border.width: 1
            border.color: Tema.alfa(Tema.secundaria, 0.35)
            Text {
                id: textoDica
                anchors.centerIn: parent
                text: dock.dicaTexto
                color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 12
            }
        }
    }
}
