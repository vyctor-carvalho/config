// Seletor de wallpaper (SUPER + W): a tela inteira mostra a imagem escolhida
// enquanto você navega pelas miniaturas embaixo; Enter aplica de verdade.
//   ← → ou h l (ou scroll)  navegar     Enter  aplicar     Esc  cancelar
//   Alt+r  aleatório    Alt+a  troca automática    Alt+d  trocar pasta
// Usa o hypr/scripts/wallpaper (lista, set, random, auto, dir).
//   quickshell -c shell ipc call wallpapers toggle
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: sel

    property bool aberto: false
    property var imagens: []
    property string pasta: ""
    property string atual: ""
    property int auto: 0 // minutos da troca automática; 0 = desligada
    property int indice: 0
    readonly property string script: Quickshell.env("HOME") + "/.config/hypr/scripts/wallpaper"
    readonly property string escolhida: imagens.length ? imagens[indice] : ""

    function abrir() {
        listar.running = true // abre quando a lista chegar
    }
    function fechar() {
        aberto = false
    }
    function rodar(args, depois) {
        aberto = false
        Quickshell.execDetached(["bash", "-c", "sleep 0.25; \"$0\" \"$@\"" + (depois || ""), script].concat(args))
    }
    function aplicar() {
        if (escolhida !== "")
            rodar(["set", escolhida])
    }
    function mover(d) {
        if (imagens.length)
            indice = (indice + d + imagens.length) % imagens.length
    }
    function nome(caminho) {
        var n = caminho.split("/").pop()
        return n.replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ")
    }
    function bonito(caminho) {
        return caminho.replace(Quickshell.env("HOME"), "~")
    }

    Process {
        id: listar
        command: [sel.script, "lista"]
        stdout: StdioCollector {
            onStreamFinished: {
                var l = text.split("\n").filter(function (s) { return s !== "" })
                sel.pasta = l[0] || ""
                sel.atual = l[1] || ""
                sel.auto = parseInt(l[2] || "0")
                sel.imagens = l.slice(3)
                var i = sel.imagens.indexOf(sel.atual)
                sel.indice = i >= 0 ? i : 0
                sel.aberto = true
            }
        }
    }

    IpcHandler {
        target: "wallpapers"
        function toggle(): void { sel.aberto ? sel.fechar() : sel.abrir() }
        function abrir(): void { sel.abrir() }
        function fechar(): void { sel.fechar() }
    }

    PanelWindow {
        visible: sel.aberto || sel.saida < 1
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-wallpapers"
        // Fixo enquanto a janela existe: trocar para None com ela ainda na tela
        // deixava o teclado preso nela (só voltava trocando de workspace)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Item {
            id: tela
            anchors.fill: parent
            focus: true
            opacity: 1 - sel.saida
            readonly property real s: Math.max(0.6, height / 1080)

            Rectangle { anchors.fill: parent; color: "black" }

            // Prévia: a anterior fica embaixo até a nova carregar (sem piscar)
            Image {
                id: previaAntiga
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                sourceSize.height: tela.height
                asynchronous: true
            }
            Image {
                id: previa
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                sourceSize.height: tela.height
                asynchronous: true
                source: sel.escolhida !== "" ? "file://" + sel.escolhida : ""
                opacity: 0
                onStatusChanged: if (status === Image.Ready) entrar.restart()
                NumberAnimation {
                    id: entrar
                    target: previa
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: 220
                    onFinished: previaAntiga.source = previa.source
                }
            }

            // Escurece em cima e embaixo, para o texto e as miniaturas
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.45) }
                    GradientStop { position: 0.18; color: "transparent" }
                    GradientStop { position: 0.62; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.7) }
                }
            }

            // Topo: pasta, automático e atalhos
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 24 * tela.s - sel.saida * 30
                width: topo.implicitWidth + 36
                height: 40 * tela.s
                radius: height / 2
                color: Tema.alfa(Tema.fundo, 0.82)
                border.width: 1
                border.color: Tema.alfa(Tema.primaria, 0.35)
                Row {
                    id: topo
                    anchors.centerIn: parent
                    spacing: 14
                    Texto { text: String.fromCodePoint(0xF0256) + "  " + sel.bonito(sel.pasta); cor: Tema.texto }
                    Texto { text: "·"; cor: Tema.apagado }
                    Texto { text: (sel.indice + 1) + " de " + sel.imagens.length; cor: Tema.apagado }
                    Texto { text: "·"; cor: Tema.apagado }
                    Texto {
                        text: String.fromCodePoint(0xF051F) + "  automático " + (sel.auto > 0 ? "a cada " + sel.auto + " min" : "desligado")
                        cor: sel.auto > 0 ? Tema.primaria : Tema.apagado
                    }
                }
            }

            // Nome da imagem escolhida
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: tira.top
                anchors.bottomMargin: 14 * tela.s
                width: parent.width * 0.7
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideMiddle
                text: sel.nome(sel.escolhida) + (sel.escolhida === sel.atual ? "   " + String.fromCodePoint(0xF012C) + " atual" : "")
                color: "white"
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.5)
                font.family: Tema.fonte
                font.pixelSize: 20 * tela.s
                font.weight: Font.Bold
            }

            // Tira de miniaturas, com a escolhida sempre no centro
            ListView {
                id: tira
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: dicas.top
                anchors.bottomMargin: 16 * tela.s + sel.saida * 60
                width: parent.width
                height: 150 * tela.s
                orientation: ListView.Horizontal
                spacing: 14 * tela.s
                model: sel.imagens
                currentIndex: sel.indice
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: (width - 240 * tela.s) / 2
                preferredHighlightEnd: (width + 240 * tela.s) / 2
                highlightMoveDuration: 220
                onCurrentIndexChanged: if (currentIndex !== sel.indice && currentIndex >= 0) sel.indice = currentIndex
                interactive: false

                delegate: Item {
                    id: mini
                    required property string modelData
                    required property int index
                    readonly property bool ativa: index === sel.indice
                    width: 240 * tela.s
                    height: tira.height
                    scale: ativa ? 1.0 : 0.82
                    opacity: ativa ? 1 : 0.6
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 180 } }

                    Rectangle {
                        id: moldura
                        anchors.fill: parent
                        radius: 14 * tela.s
                        color: Tema.alfa(Tema.fundo, 0.8)
                        border.width: mini.ativa ? 3 : 1
                        border.color: mini.ativa ? Tema.primaria : Tema.alfa("white", 0.25)
                        clip: true
                        Image {
                            anchors.fill: parent
                            anchors.margins: mini.ativa ? 3 : 1
                            source: "file://" + mini.modelData
                            sourceSize.width: 320
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                        // Marca da imagem que está na tela agora
                        Rectangle {
                            visible: mini.modelData === sel.atual
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 8
                            width: 24
                            height: 24
                            radius: 12
                            color: Tema.primaria
                            Text {
                                anchors.centerIn: parent
                                text: String.fromCodePoint(0xF012C)
                                color: Tema.fundo
                                font.family: Tema.icones
                                font.pixelSize: 14
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mini.ativa ? sel.aplicar() : sel.indice = mini.index
                    }
                }
            }

            Row {
                id: dicas
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 26 * tela.s
                spacing: 22
                Repeater {
                    model: [["← →", "navegar"], ["Enter", "aplicar"], ["Alt+r", "aleatório"],
                            ["Alt+a", "automático"], ["Alt+d", "pasta"], ["Esc", "cancelar"]]
                    Row {
                        required property var modelData
                        spacing: 6
                        Rectangle {
                            width: tecla.implicitWidth + 14
                            height: 22
                            radius: 6
                            color: Tema.alfa(Tema.fundo, 0.75)
                            border.width: 1
                            border.color: Tema.alfa(Tema.primaria, 0.4)
                            Text {
                                id: tecla
                                anchors.centerIn: parent
                                text: parent.parent.modelData[0]
                                color: Tema.primaria
                                font.family: Tema.fonte
                                font.pixelSize: 12
                                font.weight: Font.Bold
                            }
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData[1]
                            color: Qt.rgba(1, 1, 1, 0.8)
                            font.family: Tema.fonte
                            font.pixelSize: 12
                        }
                    }
                }
            }

            WheelHandler {
                onWheel: function (e) { sel.mover(e.angleDelta.y > 0 || e.angleDelta.x > 0 ? -1 : 1) }
            }

            Keys.onPressed: function (e) {
                if (!sel.aberto) { e.accepted = true; return } // saindo da tela
                var alt = e.modifiers & Qt.AltModifier
                if (e.key === Qt.Key_Escape) sel.fechar()
                else if (alt && e.key === Qt.Key_R) sel.rodar(["random"])
                else if (alt && e.key === Qt.Key_A) sel.rodar(["auto"])
                else if (alt && e.key === Qt.Key_D) sel.rodar(["dir"], " && quickshell -c shell ipc call wallpapers abrir")
                else if (e.key === Qt.Key_Left || e.key === Qt.Key_H) sel.mover(-1)
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) sel.mover(1)
                else if (e.key === Qt.Key_Home) sel.indice = 0
                else if (e.key === Qt.Key_End) sel.indice = sel.imagens.length - 1
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) sel.aplicar()
                else return
                e.accepted = true
            }
        }

        onVisibleChanged: if (visible) tela.forceActiveFocus()
    }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

    component Texto: Text {
        property color cor: Tema.texto
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        color: cor
        font.family: Tema.fonte
        font.pixelSize: 14
        font.weight: Font.DemiBold
    }
}
