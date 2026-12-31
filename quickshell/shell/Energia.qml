// Menu de energia (SUPER + X) com o visual da tela de bloqueio: o wallpaper
// atual desfoca, a hora aparece no alto e os botões sobem de baixo.
//   ← → ou h l   escolher        Enter/Espaço   confirmar
//   1 a 5        atalho direto    Esc            fechar
//   quickshell -c shell ipc call energia toggle
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: menu

    property bool aberto: false
    property int atual: 0
    property string wallpaper: ""
    readonly property int duracao: 400

    readonly property string sair: "command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"
    readonly property var opcoes: [
        { nome: "Bloquear", icone: 0xF033E, cmd: "~/.config/hypr/scripts/lockscreen" },
        { nome: "Sair", icone: 0xF0343, cmd: sair },
        { nome: "Suspender", icone: 0xF0904, cmd: "systemctl suspend" },
        { nome: "Reiniciar", icone: 0xF0709, cmd: "systemctl reboot" },
        { nome: "Desligar", icone: 0xF0425, cmd: "systemctl poweroff" }
    ]

    onAbertoChanged: aberto ? Paineis.abriu("qs-energia") : Paineis.fechou("qs-energia")
    Connections {
        target: Paineis
        function onAbertoChanged() { if (menu.aberto && Paineis.aberto !== "qs-energia") menu.fechar() }
    }
    function abrir() {
        lerWallpaper.running = true
        atual = 0
        aberto = true
    }
    function fechar() {
        aberto = false
    }
    function executar(i) {
        var cmd = opcoes[i].cmd
        aberto = false
        // Espera a animação de saída antes de bloquear/sair
        Quickshell.execDetached(["bash", "-c", "sleep 0.3; " + cmd])
    }

    // Wallpaper que está na tela agora (awww)
    Process {
        id: lerWallpaper
        command: ["bash", "-c", "awww query 2>/dev/null | sed -n 's/.*image: //p' | head -1"]
        stdout: StdioCollector {
            onStreamFinished: {
                var p = text.trim()
                if (p !== "")
                    menu.wallpaper = "file://" + p
            }
        }
    }

    IpcHandler {
        target: "energia"
        function toggle(): void { menu.aberto ? menu.fechar() : menu.abrir() }
        function abrir(): void { menu.abrir() }
        function fechar(): void { menu.fechar() }
    }

    PanelWindow {
        visible: menu.aberto || tela.opacity > 0
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1 // cobre a barra também
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-energia"
        // Fixo enquanto a janela existe: trocar para None com ela ainda na tela
        // deixava o teclado preso nela (só voltava trocando de workspace)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        Item {
            id: tela
            anchors.fill: parent
            focus: true
            opacity: menu.aberto ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: menu.duracao * 0.7 } }

            readonly property real s: Math.max(0.6, height / 1080)

            // Fundo: wallpaper desfocado e escurecido (cor do tema se não achar)
            Rectangle { anchors.fill: parent; color: Tema.fundo }
            Image {
                id: fundo
                anchors.fill: parent
                source: menu.wallpaper
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize.height: 1080 // o blur não precisa da imagem 4K
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: fundo
                visible: fundo.status === Image.Ready
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 64
                blur: menu.aberto ? 1.0 : 0.3
                brightness: -0.2
                Behavior on blur { NumberAnimation { duration: menu.duracao; easing.type: Easing.OutCubic } }
            }

            // Hora no alto, como no bloqueio
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.12 + (menu.aberto ? 0 : 40 * tela.s)
                Behavior on y { NumberAnimation { duration: menu.duracao; easing.type: Easing.OutCubic } }
                Text {
                    id: data_
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: Qt.rgba(1, 1, 1, 0.6)
                    font.family: Tema.fonte
                    font.pixelSize: 26 * tela.s
                    font.weight: Font.DemiBold
                }
                Text {
                    id: hora
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: Qt.rgba(1, 1, 1, 0.8)
                    font.family: Tema.fonte
                    font.pixelSize: 96 * tela.s
                    font.weight: Font.DemiBold
                }
                Timer {
                    interval: 1000
                    running: menu.aberto
                    repeat: true
                    triggeredOnStart: true
                    onTriggered: {
                        var agora = new Date()
                        hora.text = Qt.formatTime(agora, "HH:mm")
                        data_.text = agora.toLocaleDateString(Qt.locale("pt_BR"), "dddd, d 'de' MMMM")
                    }
                }
            }

            // Botões: sobem de baixo
            Row {
                id: botoes
                anchors.horizontalCenter: parent.horizontalCenter
                y: (parent.height - height) / 2 + 40 * tela.s + (menu.aberto ? 0 : parent.height * 0.3)
                spacing: 36 * tela.s
                Behavior on y { NumberAnimation { duration: menu.duracao; easing.type: Easing.OutCubic } }

                Repeater {
                    model: menu.opcoes
                    Column {
                        id: opcao
                        required property var modelData
                        required property int index
                        readonly property bool ativo: index === menu.atual
                        spacing: 12 * tela.s

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 96 * tela.s
                            height: width
                            radius: width / 2
                            color: opcao.ativo ? Tema.alfa(Tema.primaria, 0.28) : Qt.rgba(236 / 255, 236 / 255, 236 / 255, 0.14)
                            border.width: opcao.ativo ? 2 : 0
                            border.color: Tema.primaria
                            scale: opcao.ativo ? 1.08 : 1
                            Behavior on scale { NumberAnimation { duration: 150 } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: String.fromCodePoint(opcao.modelData.icone)
                                color: opcao.ativo ? Tema.primaria : "white"
                                font.family: Tema.icones
                                font.pixelSize: 38 * tela.s
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: menu.atual = opcao.index
                                onClicked: menu.executar(opcao.index)
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: opcao.modelData.nome
                            color: opcao.ativo ? "white" : Qt.rgba(1, 1, 1, 0.7)
                            font.family: Tema.fonte
                            font.pixelSize: 16 * tela.s
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.88
                text: "← →  escolher   ·   Enter  confirmar   ·   Esc  fechar"
                color: Qt.rgba(1, 1, 1, 0.55)
                font.family: Tema.fonte
                font.pixelSize: 14 * tela.s
            }

            // Clique fora dos botões fecha
            MouseArea {
                anchors.fill: parent
                z: -1
                onClicked: menu.fechar()
            }

            Keys.onPressed: function (e) {
                if (!menu.aberto) { e.accepted = true; return } // saindo da tela
                var n = menu.opcoes.length
                if (e.key === Qt.Key_Escape) menu.fechar()
                else if (e.key === Qt.Key_Left || e.key === Qt.Key_H) menu.atual = (menu.atual + n - 1) % n
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_L || e.key === Qt.Key_Tab) menu.atual = (menu.atual + 1) % n
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) menu.executar(menu.atual)
                else if (e.key >= Qt.Key_1 && e.key < Qt.Key_1 + n) menu.executar(e.key - Qt.Key_1)
                else return
                e.accepted = true
            }
        }

        onVisibleChanged: if (visible) tela.forceActiveFocus()
    }
}
