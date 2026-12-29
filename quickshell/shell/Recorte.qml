// Seleção da área do print (SHIFT + Print, SUPER + SHIFT + P), no lugar do slurp:
// arraste para marcar, ajuste pelas alças ou pelo teclado e só então confirme.
// Ao confirmar, a tela some e o hypr/scripts/print tira o print da área.
//
//   arrastar fora     nova seleção        arrastar dentro   mover
//   alças             redimensionar       h/j/k/l           mover (Alt: 1 px)
//   Shift + h/j/k/l   largura/altura      Enter/Espaço      tirar o print
//   r                 marcar de novo      Esc               cancelar
//   quickshell -c shell ipc call recorte abrir MONITOR
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: rec

    property bool aberto: false
    property string monitor: ""
    // Seleção em coordenadas da tela (lógicas, como o grim -g espera)
    property real sx: 0
    property real sy: 0
    property real sw: 0
    property real sh: 0
    readonly property bool temSelecao: sw >= 4 && sh >= 4
    readonly property string script: Quickshell.env("HOME") + "/.config/hypr/scripts/print"

    function abrir(nome) {
        if (aberto) return
        monitor = nome
        sx = 0; sy = 0; sw = 0; sh = 0
        aberto = true
    }
    function cancelar() {
        aberto = false
    }
    function confirmar() {
        if (!temSelecao || !tela) return
        // Some da tela antes do print (a espera cobre o fim do desenho da camada)
        var x = Math.round(tela.screen.x + sx), y = Math.round(tela.screen.y + sy)
        tirar.command = [script, "geometria", x + "," + y + " " + Math.round(sw) + "x" + Math.round(sh)]
        aberto = false
        esperar.restart()
    }
    function limitar() {
        if (!tela) return
        var W = tela.width, H = tela.height
        sw = Math.max(1, Math.min(sw, W)); sh = Math.max(1, Math.min(sh, H))
        sx = Math.max(0, Math.min(sx, W - sw)); sy = Math.max(0, Math.min(sy, H - sh))
    }
    function mover(dx, dy) { sx += dx; sy += dy; limitar() }
    function crescer(dw, dh) { sw = Math.max(4, sw + dw); sh = Math.max(4, sh + dh); limitar() }

    property var tela: null

    Timer { id: esperar; interval: 180; onTriggered: tirar.running = true }
    Process { id: tirar }

    IpcHandler {
        target: "recorte"
        function abrir(monitor: string): void { rec.abrir(monitor) }
        function cancelar(): void { rec.cancelar() }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: janela
            required property var modelData
            screen: modelData
            readonly property bool minha: rec.aberto && (modelData.name === rec.monitor || rec.monitor === "")
            visible: minha
            onMinhaChanged: if (minha) { rec.tela = janela; teclado.forceActiveFocus() }
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: -1
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "qs-recorte"
            // Fixo enquanto a janela existe (trocar com ela na tela prendia o teclado)
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            // Escurece tudo menos a seleção (4 faixas em volta dela)
            readonly property color sombra: Tema.alfa(Tema.fundo, 0.55)
            Rectangle { color: janela.sombra; x: 0; y: 0; width: parent.width; height: rec.temSelecao ? rec.sy : parent.height }
            Rectangle { visible: rec.temSelecao; color: janela.sombra; x: 0; y: rec.sy + rec.sh; width: parent.width; height: parent.height - y }
            Rectangle { visible: rec.temSelecao; color: janela.sombra; x: 0; y: rec.sy; width: rec.sx; height: rec.sh }
            Rectangle { visible: rec.temSelecao; color: janela.sombra; x: rec.sx + rec.sw; y: rec.sy; width: parent.width - x; height: rec.sh }

            // Teclado (fica visível mesmo sem seleção, senão não recebe as teclas)
            Item {
                id: teclado
                anchors.fill: parent
                focus: true
                Keys.onPressed: function (e) {
                    if (!rec.aberto) { e.accepted = true; return } // saindo da tela
                    var passo = (e.modifiers & Qt.AltModifier) ? 1 : 10
                    var redim = e.modifiers & Qt.ShiftModifier
                    var dx = 0, dy = 0
                    if (e.key === Qt.Key_H || e.key === Qt.Key_Left) dx = -passo
                    else if (e.key === Qt.Key_L || e.key === Qt.Key_Right) dx = passo
                    else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) dy = -passo
                    else if (e.key === Qt.Key_J || e.key === Qt.Key_Down) dy = passo
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) rec.confirmar()
                    else if (e.key === Qt.Key_Escape) rec.cancelar()
                    else if (e.key === Qt.Key_R) { rec.sw = 0; rec.sh = 0 }
                    else return
                    if ((dx || dy) && rec.temSelecao) redim ? rec.crescer(dx, dy) : rec.mover(dx, dy)
                    e.accepted = true
                }

            }

            // Mouse: arrastar fora marca de novo, dentro move, nas alças redimensiona
            MouseArea {
                id: mouse
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                property string acao: ""   // nova · mover · alça (ex.: "nw", "e")
                property real ox: 0
                property real oy: 0
                property var orig: null
                function alcaEm(x, y) {
                    if (!rec.temSelecao) return ""
                    var m = 10, v = "", h = ""
                    var dentroX = x > rec.sx - m && x < rec.sx + rec.sw + m
                    var dentroY = y > rec.sy - m && y < rec.sy + rec.sh + m
                    if (!dentroX || !dentroY) return ""
                    if (Math.abs(y - rec.sy) < m) v = "n"
                    else if (Math.abs(y - rec.sy - rec.sh) < m) v = "s"
                    if (Math.abs(x - rec.sx) < m) h = "w"
                    else if (Math.abs(x - rec.sx - rec.sw) < m) h = "e"
                    return v + h
                }
                onPressed: function (e) {
                    ox = e.x; oy = e.y
                    orig = { x: rec.sx, y: rec.sy, w: rec.sw, h: rec.sh }
                    var a = alcaEm(e.x, e.y)
                    if (a !== "") acao = a
                    else if (rec.temSelecao && e.x > rec.sx && e.x < rec.sx + rec.sw && e.y > rec.sy && e.y < rec.sy + rec.sh) acao = "mover"
                    else { acao = "nova"; rec.sx = e.x; rec.sy = e.y; rec.sw = 0; rec.sh = 0 }
                }
                onPositionChanged: function (e) {
                    var dx = e.x - ox, dy = e.y - oy, o = orig
                    if (acao === "nova") {
                        rec.sx = Math.min(ox, e.x); rec.sy = Math.min(oy, e.y)
                        rec.sw = Math.abs(dx); rec.sh = Math.abs(dy)
                    } else if (acao === "mover") {
                        rec.sx = o.x + dx; rec.sy = o.y + dy; rec.limitar()
                    } else if (acao !== "") {
                        // Borda que se mexe acompanha o mouse; a oposta fica parada
                        var x1 = o.x, y1 = o.y, x2 = o.x + o.w, y2 = o.y + o.h
                        if (acao.indexOf("w") >= 0) x1 = o.x + dx
                        if (acao.indexOf("e") >= 0) x2 = o.x + o.w + dx
                        if (acao.indexOf("n") >= 0) y1 = o.y + dy
                        if (acao.indexOf("s") >= 0) y2 = o.y + o.h + dy
                        rec.sx = Math.min(x1, x2); rec.sy = Math.min(y1, y2)
                        rec.sw = Math.abs(x2 - x1); rec.sh = Math.abs(y2 - y1)
                        rec.limitar()
                    }
                }
                onReleased: acao = ""
                onDoubleClicked: rec.confirmar()
            }

            // Seleção: borda, alças, tamanho e botões
            Item {
                id: sel
                x: rec.sx; y: rec.sy; width: rec.sw; height: rec.sh
                visible: rec.temSelecao
                Rectangle {
                    anchors.fill: parent
                    color: "transparent"
                    border.width: 2
                    border.color: Tema.primaria
                }
                // Alças nos cantos e no meio dos lados
                Repeater {
                    model: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [1, 0.5], [0, 1], [0.5, 1], [1, 1]]
                    Rectangle {
                        required property var modelData
                        width: 10; height: 10; radius: 5
                        x: sel.width * modelData[0] - 5
                        y: sel.height * modelData[1] - 5
                        color: Tema.primaria
                        border.width: 2
                        border.color: Tema.fundo
                    }
                }
                // Tamanho em pixels de verdade (com a escala do monitor)
                Rectangle {
                    readonly property real escala: janela.screen ? janela.screen.devicePixelRatio : 1
                    x: 0
                    y: sel.y > 30 ? -height - 8 : 8
                    width: medida.implicitWidth + 16; height: 24; radius: 8
                    color: Tema.alfa(Tema.fundo, 0.9)
                    Text {
                        id: medida
                        anchors.centerIn: parent
                        text: Math.round(rec.sw * parent.escala) + " × " + Math.round(rec.sh * parent.escala)
                        color: Tema.texto
                        font.family: Tema.fonte
                        font.pixelSize: 12
                        font.weight: Font.Bold
                    }
                }
                // Botões: embaixo da seleção, ou dentro dela se não couber
                Row {
                    id: botoes
                    spacing: 6
                    anchors.right: parent.right
                    y: sel.y + sel.height + height + 12 < janela.height ? sel.height + 8 : sel.height - height - 8
                    Repeater {
                        model: [
                            { rotulo: "Cancelar", icone: 0xf0156, ok: false },
                            { rotulo: "Tirar print", icone: 0xf0100, ok: true }
                        ]
                        Rectangle {
                            id: bt
                            required property var modelData
                            width: linha.implicitWidth + 22; height: 30; radius: 10
                            color: modelData.ok ? (toque.containsMouse ? Tema.primaria : Tema.alfa(Tema.primaria, 0.85))
                                                : (toque.containsMouse ? Tema.alfa(Tema.superficie, 1) : Tema.alfa(Tema.fundo, 0.9))
                            Row {
                                id: linha
                                anchors.centerIn: parent
                                spacing: 6
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: String.fromCodePoint(bt.modelData.icone)
                                    color: bt.modelData.ok ? Tema.fundo : Tema.primaria
                                    font.family: Tema.icones
                                    font.pixelSize: 14
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: bt.modelData.rotulo
                                    color: bt.modelData.ok ? Tema.fundo : Tema.texto
                                    font.family: Tema.fonte
                                    font.pixelSize: 12
                                    font.weight: Font.Bold
                                }
                            }
                            MouseArea {
                                id: toque
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bt.modelData.ok ? rec.confirmar() : rec.cancelar()
                            }
                        }
                    }
                }
            }

            // Dica no rodapé
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 24
                width: dica.implicitWidth + 28; height: 32; radius: 12
                color: Tema.alfa(Tema.fundo, 0.9)
                border.width: 1
                border.color: Tema.alfa(Tema.primaria, 0.35)
                Text {
                    id: dica
                    anchors.centerIn: parent
                    text: rec.temSelecao
                        ? "Enter tirar print · arraste as alças ou o meio · h/j/k/l mover · Shift redimensionar · Alt 1 px · r refazer · Esc cancelar"
                        : "Arraste para marcar a área · Esc cancelar"
                    color: Tema.texto
                    font.family: Tema.fonte
                    font.pixelSize: 12
                }
            }
        }
    }
}
