// Tela de bloqueio do Hyprland (CTRL + ALT + S), igual à tela de login do SDDM
// (nixos/sddm/wack/Main.qml): relógio grande sobre o wallpaper nítido; uma
// tecla ou clique faz o slide de baixo pra cima, some o relógio, desfoca a
// imagem e mostra avatar, nome e senha. A tecla que abre não entra na senha.
//
// Aberta por hypr/scripts/lockscreen (quickshell -c lock), que também escolhe
// o wallpaper em ~/.cache/lockscreen/atual. A senha é conferida pela regra PAM
// "hyprlock" (criada por programs.hyprlock no nixos/configuration.nix).
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

ShellRoot {
    id: shell

    readonly property string fonte: "Ubuntu Sans"
    readonly property string icones: "JetBrainsMono Nerd Font"
    readonly property int duracao: 450 // ms da transição relógio ⇄ senha
    readonly property string home: Quickshell.env("HOME")
    readonly property string usuario: Quickshell.env("USER")
    readonly property string wallpaper: "file://" + home + "/.cache/lockscreen/atual"

    // Estado compartilhado entre os monitores
    property bool prompt: false
    property string nomeReal: usuario
    property string erro: ""
    property bool conferindo: false
    property string senhaPendente: ""
    signal falhou()

    // Caps Lock: lido do LED de cada teclado enquanto a senha está na tela
    property bool capsLock: false
    Process {
        id: lerCaps
        command: ["sh", "-c", "cat /sys/class/leds/*::capslock/brightness 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: shell.capsLock = text.split("\n").some(function (l) { return l.trim() !== "" && l.trim() !== "0" })
        }
    }
    Timer {
        running: shell.prompt
        interval: 300
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!lerCaps.running) lerCaps.running = true
    }

    function mostrarPrompt() {
        if (prompt)
            return
        prompt = true
        ocioso.restart()
    }

    function mostrarCortina() {
        if (conferindo)
            return
        prompt = false
        erro = ""
    }

    function entrar(texto) {
        if (texto === "" || conferindo)
            return
        erro = ""
        senhaPendente = texto
        conferindo = true
        pam.start()
    }

    // Nome completo (campo GECOS do passwd)
    Process {
        running: true
        command: ["getent", "passwd", shell.usuario]
        stdout: StdioCollector {
            onStreamFinished: {
                var nome = (text.split(":")[4] || "").split(",")[0]
                if (nome !== "")
                    shell.nomeReal = nome
            }
        }
    }

    PamContext {
        id: pam
        config: "hyprlock"
        onPamMessage: {
            if (responseRequired) {
                respond(shell.senhaPendente)
                shell.senhaPendente = ""
            }
        }
        onCompleted: function (resultado) {
            shell.conferindo = false
            if (resultado === PamResult.Success) {
                lock.locked = false
                return
            }
            shell.erro = "Desculpe, isso não funcionou. Por favor, tente novamente."
            shell.falhou()
        }
        onError: function (e) {
            shell.conferindo = false
            shell.erro = "Não foi possível conferir a senha."
            shell.falhou()
        }
    }

    // Parado no prompt sem digitar: volta para o relógio
    Timer {
        id: ocioso
        interval: 60000
        running: shell.prompt
        onTriggered: shell.mostrarCortina()
    }

    WlSessionLock {
        id: lock
        locked: true
        onLockedChanged: if (!locked) Qt.quit()

        WlSessionLockSurface {
            id: superficie
            color: "black"

            Item {
                id: tela
                anchors.fill: parent
                focus: true

                // Escala a partir de uma tela de 1080 px de altura
                readonly property real s: Math.max(0.6, height / 1080)

                // ── Wallpaper ─────────────────────────────────────────────
                Image {
                    id: fundo
                    anchors.fill: parent
                    source: shell.wallpaper
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                    smooth: true
                    mipmap: true
                }

                // Desfoque só no prompt: com o relógio a imagem aparece pura
                MultiEffect {
                    anchors.fill: parent
                    source: fundo
                    visible: blur > 0.001
                    autoPaddingEnabled: false
                    blurEnabled: true
                    blurMax: 64
                    blur: shell.prompt ? 1.0 : 0.0
                    brightness: shell.prompt ? -0.15 : 0.0
                    Behavior on blur { NumberAnimation { duration: shell.duracao; easing.type: Easing.OutCubic } }
                    Behavior on brightness { NumberAnimation { duration: shell.duracao } }
                }

                // ── Relógio ───────────────────────────────────────────────
                Item {
                    id: relogio
                    width: parent.width
                    height: data_.height + hora.height
                    // Slide de baixo pra cima: sobe para fora da tela e some
                    y: Math.floor(parent.height * 0.09) - (shell.prompt ? parent.height * 0.5 : 0)
                    opacity: shell.prompt ? 0 : 1
                    Behavior on y { NumberAnimation { duration: shell.duracao; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: shell.duracao * 0.8 } }

                    Text {
                        id: data_
                        anchors.horizontalCenter: parent.horizontalCenter
                        color: Qt.rgba(1, 1, 1, 0.6)
                        font.family: shell.fonte
                        font.pixelSize: 30 * tela.s
                        font.weight: Font.DemiBold
                    }
                    Text {
                        id: hora
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: data_.height - 6 * tela.s
                        color: Qt.rgba(1, 1, 1, 0.75)
                        font.family: shell.fonte
                        font.pixelSize: 128 * tela.s
                        font.weight: Font.DemiBold
                    }
                }

                Timer {
                    interval: 1000
                    running: true
                    repeat: true
                    triggeredOnStart: true
                    onTriggered: {
                        var agora = new Date()
                        hora.text = Qt.formatTime(agora, "HH:mm")
                        data_.text = agora.toLocaleDateString(Qt.locale("pt_BR"), "dddd, d 'de' MMMM")
                    }
                }

                // Dica após alguns segundos parado no relógio
                Text {
                    id: dica
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.875
                    text: "Clique ou pressione uma tecla para desbloquear"
                    color: Qt.rgba(1, 1, 1, 0.9)
                    font.family: shell.fonte
                    font.pixelSize: 17 * tela.s
                    font.weight: Font.DemiBold
                    opacity: 0
                    Behavior on opacity { NumberAnimation { duration: 500 } }
                }
                Timer {
                    id: tempoDica
                    interval: 4000
                    running: !shell.prompt
                    onTriggered: dica.opacity = 1
                }
                Connections {
                    target: shell
                    function onPromptChanged() {
                        dica.opacity = 0
                        if (shell.prompt) {
                            senha.forceActiveFocus()
                        } else {
                            senha.text = ""
                            tempoDica.restart()
                            tela.forceActiveFocus()
                        }
                    }
                    function onFalhou() {
                        senha.text = ""
                        tremer.start()
                        senha.forceActiveFocus()
                    }
                }

                // ── Prompt (avatar, nome, senha) ──────────────────────────
                Column {
                    id: caixa
                    anchors.horizontalCenter: parent.horizontalCenter
                    // Entra vindo de baixo, junto com a subida do relógio
                    y: (parent.height - height) / 2 + (shell.prompt ? 0 : parent.height * 0.35)
                    spacing: 16 * tela.s
                    opacity: shell.prompt ? 1 : 0
                    visible: opacity > 0
                    Behavior on y { NumberAnimation { duration: shell.duracao; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: shell.duracao } }

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 128 * tela.s
                        height: width

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: Qt.rgba(236 / 255, 236 / 255, 236 / 255, 0.175)
                            Text {
                                anchors.centerIn: parent
                                visible: foto.status !== Image.Ready
                                text: "\uf007"
                                color: Qt.rgba(1, 1, 1, 0.85)
                                font.family: shell.icones
                                font.pixelSize: parent.width * 0.45
                            }
                        }
                        Image {
                            id: foto
                            anchors.fill: parent
                            // A mesma foto do login (Configurações → Usuários grava em
                            // AccountsService); se não houver, tenta ~/.face
                            source: "file:///var/lib/AccountsService/icons/" + shell.usuario
                            onStatusChanged: if (status === Image.Error && source.toString().indexOf("/.face") < 0)
                                source = "file://" + shell.home + "/.face"
                            sourceSize: Qt.size(width, height)
                            fillMode: Image.PreserveAspectCrop
                            visible: false
                        }
                        Rectangle {
                            id: mascara
                            anchors.fill: parent
                            radius: width / 2
                            visible: false
                            layer.enabled: true
                        }
                        MultiEffect {
                            anchors.fill: parent
                            source: foto
                            visible: foto.status === Image.Ready
                            maskEnabled: true
                            maskSource: mascara
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: shell.nomeReal
                        color: "white"
                        font.family: shell.fonte
                        font.pixelSize: 20 * tela.s
                        font.weight: Font.DemiBold
                    }

                    TextField {
                        id: senha
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 300 * tela.s
                        height: 38 * tela.s
                        enabled: !shell.conferindo
                        echoMode: TextInput.Password
                        passwordCharacter: "●"
                        placeholderText: shell.conferindo ? "Conferindo…" : "Senha"
                        placeholderTextColor: Qt.rgba(1, 1, 1, 0.55)
                        color: "white"
                        selectionColor: Qt.rgba(1, 1, 1, 0.3)
                        font.family: shell.fonte
                        font.pixelSize: 15 * tela.s
                        leftPadding: 16 * tela.s
                        rightPadding: 16 * tela.s
                        verticalAlignment: TextInput.AlignVCenter
                        background: Rectangle {
                            radius: height / 2
                            color: Qt.rgba(236 / 255, 236 / 255, 236 / 255, senha.activeFocus || senha.hovered ? 0.18 : 0.12)
                        }
                        onAccepted: shell.entrar(text)
                        onTextChanged: ocioso.restart()
                        Keys.onEscapePressed: shell.mostrarCortina()

                        SequentialAnimation {
                            id: tremer
                            property real x0: 0
                            ScriptAction { script: tremer.x0 = senha.x }
                            NumberAnimation { target: senha; property: "x"; to: tremer.x0 - 12 * tela.s; duration: 50 }
                            NumberAnimation { target: senha; property: "x"; to: tremer.x0 + 12 * tela.s; duration: 80 }
                            NumberAnimation { target: senha; property: "x"; to: tremer.x0 - 8 * tela.s; duration: 70 }
                            NumberAnimation { target: senha; property: "x"; to: tremer.x0; duration: 60 }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: shell.capsLock
                        text: String.fromCodePoint(0xF0632) + "  Caps Lock ligado"
                        color: "white"
                        font.family: shell.icones
                        font.pixelSize: 13 * tela.s
                        font.weight: Font.DemiBold
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 340 * tela.s
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        color: "white"
                        font.family: shell.fonte
                        font.pixelSize: 14 * tela.s
                        text: shell.erro
                    }
                }

                // ── Entrada: tecla ou clique abre o prompt ────────────────
                MouseArea {
                    anchors.fill: parent
                    z: -1
                    onClicked: shell.prompt ? senha.forceActiveFocus() : shell.mostrarPrompt()
                }

                // A tecla só abre o prompt; não é digitada no campo de senha
                Keys.onPressed: function (evento) {
                    if (shell.prompt)
                        return
                    shell.mostrarPrompt()
                    evento.accepted = true
                }

                Component.onCompleted: forceActiveFocus()
            }
        }
    }
}
