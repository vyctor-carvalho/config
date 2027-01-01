// Lista de atalhos no canto inferior direito, como o which-key do Neovim.
// Abre com dois toques no SUPER (menos de 1 s entre eles); fecha com Esc,
// Backspace (com a busca vazia) ou outro toque no SUPER depois de 1 s aberta.
// Também fecha ao trocar de janela/área ou abrir outro painel.
// Digitar filtra; j/k ou as setas rolam. Os atalhos vêm ao vivo do
// `hyprctl binds -j` (descrições de hypr/conf/keybinds.lua).
//   quickshell -c shell ipc call atalhos toque    (o bind de soltar o SUPER)
//   quickshell -c shell ipc call atalhos toggle
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: at

    property bool aberto: false
    property string busca: ""
    property var atalhos: []
    property double ultimoToque: 0
    property double abertoEm: 0

    readonly property var filtrados: {
        var b = busca.toLowerCase()
        if (b === "") return atalhos
        return atalhos.filter(function (a) {
            return a.desc.toLowerCase().indexOf(b) >= 0 || a.combo.toLowerCase().indexOf(b) >= 0
        })
    }

    function abrir() {
        busca = ""
        lerAtalhos.running = true
        abertoEm = Date.now()
        aberto = true
    }
    function fechar() { aberto = false }

    // Cada toque sozinho no SUPER chega aqui
    function toque() {
        var agora = Date.now()
        if (aberto) {
            if (agora - abertoEm > 1000) fechar()
            ultimoToque = 0
            return
        }
        if (agora - ultimoToque < 1000) { ultimoToque = 0; abrir() }
        else ultimoToque = agora
    }

    IpcHandler {
        target: "atalhos"
        function toque(): void { at.toque() }
        function toggle(): void { at.aberto ? at.fechar() : at.abrir() }
        function fechar(): void { at.fechar() }
    }

    // Só um painel por vez (Paineis.qml)
    onAbertoChanged: aberto ? Paineis.abriu("qs-atalhos") : Paineis.fechou("qs-atalhos")
    Connections {
        target: Paineis
        function onAbertoChanged() { if (at.aberto && Paineis.aberto !== "qs-atalhos") at.fechar() }
    }
    // Usou um atalho que mudou a janela ou a área: a lista sai do caminho
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (!at.aberto || Date.now() - at.abertoEm < 400) return
            var n = ev.name
            if (n === "openwindow" || n === "workspacev2" || n === "activespecial"
                || (n === "activewindowv2" && ev.data !== "" && ev.data !== ","))
                at.fechar()
        }
    }

    Process {
        id: lerAtalhos
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                var nomes = { "mouse:272": "clique esq.", "mouse:273": "clique dir.", "mouse_down": "scroll ↓", "mouse_up": "scroll ↑",
                              "Return": "Enter", "BackSpace": "⌫", "Space": "Espaço", "Print": "PrtSc" }
                var lista = [], juntos = {}
                try {
                    JSON.parse(text).forEach(function (b) {
                        if (b.key.indexOf("XF86") === 0 || b.key === "Super_L") return // teclas de mídia e o próprio toque
                        var m = b.modmask, partes = []
                        if (m & 64) partes.push("Super")
                        if (m & 4) partes.push("Ctrl")
                        if (m & 8) partes.push("Alt")
                        if (m & 1) partes.push("Shift")
                        var desc = b.description || b.dispatcher
                        // "Ir para workspace 1..10" vira uma linha só
                        var num = desc.match(/^(.*workspace) (\d+)$/)
                        if (num && /^\d$/.test(b.key)) {
                            var chave = partes.join("+") + "|" + num[1]
                            if (juntos[chave]) return
                            juntos[chave] = true
                            partes.push("1…0")
                            desc = num[1] + " 1 a 10"
                        } else {
                            partes.push(nomes[b.key] || b.key)
                        }
                        lista.push({ combo: partes.join(" + "), teclas: partes, desc: desc })
                    })
                } catch (e) { lista = [] }
                at.atalhos = lista
            }
        }
    }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

    PanelWindow {
        id: janela
        visible: at.aberto || at.saida < 1
        anchors { bottom: true; right: true }
        margins { bottom: 12; right: 12 }
        implicitWidth: 440
        implicitHeight: 380
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-atalhos"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            id: caixa
            width: parent.width
            height: parent.height
            y: at.saida * 24
            opacity: 1 - at.saida
            radius: 16
            color: Tema.alfa(Tema.fundo, 0.92)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)

            Item {
                id: teclado
                anchors.fill: parent
                focus: at.aberto
                Keys.onPressed: function (e) {
                    e.accepted = true
                    if (!at.aberto) return
                    if (e.key === Qt.Key_Escape) at.fechar()
                    else if (e.key === Qt.Key_Backspace) {
                        if (at.busca === "") at.fechar()
                        else at.busca = at.busca.slice(0, -1)
                    }
                    else if (e.key === Qt.Key_Down || (e.key === Qt.Key_J && at.busca === "")) lista.rolar(1)
                    else if (e.key === Qt.Key_Up || (e.key === Qt.Key_K && at.busca === "")) lista.rolar(-1)
                    else if (e.key === Qt.Key_PageDown) lista.rolar(8)
                    else if (e.key === Qt.Key_PageUp) lista.rolar(-8)
                    else if (e.text !== "" && e.text.charCodeAt(0) >= 32 && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier)))
                        at.busca += e.text
                    else e.accepted = false
                }
            }

            // Cabeçalho: título e busca
            Item {
                id: topo
                x: 16; y: 10
                width: parent.width - 32
                height: 26
                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(0xF030C) + "  Atalhos"
                    color: Tema.primaria
                    font.family: Tema.icones
                    font.pixelSize: 14
                    font.weight: Font.Bold
                }
                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 110
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                    text: at.busca !== "" ? "buscar: " + at.busca + "▏"
                                          : "digite p/ buscar · j/k rola · esc sai"
                    color: at.busca !== "" ? Tema.texto : Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 11
                }
            }
            Rectangle {
                x: 12; y: topo.y + topo.height + 6
                width: parent.width - 24
                height: 1
                color: Tema.alfa(Tema.primaria, 0.2)
            }

            ListView {
                id: lista
                x: 10
                y: topo.y + topo.height + 12
                width: parent.width - 20
                height: parent.height - y - 10
                clip: true
                model: at.filtrados
                boundsBehavior: Flickable.StopAtBounds
                function rolar(n) {
                    contentY = Math.max(0, Math.min(contentHeight - height, contentY + n * 24))
                }
                onModelChanged: contentY = 0

                delegate: Item {
                    id: linha
                    required property var modelData
                    width: ListView.view.width
                    height: 24
                    Row {
                        id: teclas
                        x: 4
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3
                        Repeater {
                            model: linha.modelData.teclas
                            Rectangle {
                                required property string modelData
                                height: 18
                                width: Math.max(18, rotulo.implicitWidth + 10)
                                radius: 5
                                color: Tema.alfa(Tema.texto, 0.07)
                                border.width: 1
                                border.color: Tema.alfa(Tema.primaria, 0.3)
                                Text {
                                    id: rotulo
                                    anchors.centerIn: parent
                                    text: parent.modelData
                                    color: Tema.primaria
                                    font.family: Tema.fonte
                                    font.pixelSize: 10
                                    font.weight: Font.Bold
                                }
                            }
                        }
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: Math.max(130, teclas.width + 12)
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: linha.modelData.desc
                        color: Tema.texto
                        font.family: Tema.fonte
                        font.pixelSize: 12
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: lista.count === 0
                    text: at.atalhos.length === 0 ? "lendo…" : "nenhum atalho com \"" + at.busca + "\""
                    color: Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 12
                }
            }
        }
    }
}
