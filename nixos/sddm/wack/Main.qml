// Tela de login no estilo da extensão WACK - Sonoma Lockscreen (modo clássico)
// do GNOME no Ubuntu: data e hora grandes no alto; uma tecla ou clique sobe o
// relógio, desfoca o wallpaper e mostra avatar, nome e campo de senha.
//
// Wallpaper: sempre sorteado; no ambiente work, das 17:00 às 06:00 usa a
// imagem da noite (mesma regra de hypr/scripts/lockscreen). A lista e o
// ambiente vêm do theme.conf, gerado no nixos/configuration.nix.
import QtQuick
import QtQuick.Controls
import QtQuick.Effects

Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "black"

    // Escala a partir de uma tela de 1080 px de altura (o GNOME usa px lógicos)
    readonly property real s: Math.max(0.6, height / 1080)
    readonly property string fonte: cfg("Font", "Ubuntu Sans")
    readonly property string icones: "JetBrainsMono Nerd Font"
    readonly property int duracao: 450 // ms da transição relógio ⇄ senha

    // Cortina (relógio) ou prompt (senha)
    property bool prompt: false
    property int userIndex: Math.max(0, userModel.lastIndex)
    property int sessionIndex: Math.max(0, sessionModel.lastIndex)
    property string userName: userModel.lastUser || ""
    property string realName: ""
    property string userIcon: ""

    function cfg(chave, padrao) {
        var v = typeof config.stringValue === "function" ? config.stringValue(chave) : config[chave]
        return (v === undefined || v === null || v === "") ? padrao : String(v)
    }

    function escolherWallpaper() {
        var hora = new Date().getHours() * 100 + new Date().getMinutes()
        var noite = cfg("Night", "")
        if (cfg("Ambiente", "home") === "work" && noite !== "" && (hora >= 1700 || hora < 600))
            return noite
        var lista = cfg("Day", "").split("|").filter(function (n) { return n !== "" })
        if (lista.length === 0)
            return noite
        // Em home a imagem da noite também entra no sorteio
        if (cfg("Ambiente", "home") !== "work" && noite !== "")
            lista.push(noite)
        return lista[Math.floor(Math.random() * lista.length)]
    }

    function mostrarPrompt() {
        if (prompt)
            return
        prompt = true
        senha.forceActiveFocus()
        ocioso.restart()
    }

    function mostrarCortina() {
        prompt = false
        senha.text = ""
        mensagem.text = ""
        root.forceActiveFocus()
    }

    function entrar() {
        if (senha.text === "" && userModel.count > 0)
            return
        mensagem.text = ""
        sddm.login(userName, senha.text, sessionIndex)
    }

    // Puxa nome, nome real e foto do usuário escolhido
    Repeater {
        model: userModel
        Item {
            visible: false
            readonly property bool atual: index === root.userIndex
            function aplicar() {
                if (!atual)
                    return
                root.userName = model.name
                root.realName = model.realName || model.name
                root.userIcon = model.icon || ""
            }
            onAtualChanged: aplicar()
            Component.onCompleted: aplicar()
        }
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            senha.text = ""
            mensagem.text = "Desculpe, isso não funcionou. Por favor, tente novamente."
            tremer.start()
            senha.forceActiveFocus()
        }
    }

    // ── Wallpaper ───────────────────────────────────────────────────────
    Image {
        id: fundo
        anchors.fill: parent
        source: Qt.resolvedUrl("wallpapers/" + root.escolherWallpaper())
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: false
        smooth: true
        mipmap: true
    }

    // Desfoque só no prompt: com o relógio na tela a imagem aparece pura (o
    // efeito fica escondido quando o blur chega a 0, então nada amolece a foto)
    MultiEffect {
        anchors.fill: parent
        source: fundo
        visible: blur > 0.001
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 64
        blur: root.prompt ? 1.0 : 0.0
        brightness: root.prompt ? -0.15 : 0.0
        Behavior on blur { NumberAnimation { duration: root.duracao; easing.type: Easing.OutCubic } }
        Behavior on brightness { NumberAnimation { duration: root.duracao } }
    }

    // ── Relógio (cortina) ────────────────────────────────────────────────
    Item {
        id: relogio
        width: parent.width
        height: data_.height + hora.height
        // Slide de baixo pra cima: o relógio sobe para fora da tela e some
        y: Math.floor(parent.height * 0.09) - (root.prompt ? parent.height * 0.5 : 0)
        opacity: root.prompt ? 0 : 1
        Behavior on y { NumberAnimation { duration: root.duracao; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: root.duracao * 0.8 } }

        Text {
            id: data_
            anchors.horizontalCenter: parent.horizontalCenter
            color: Qt.rgba(1, 1, 1, 0.6)
            font.family: root.fonte
            font.pixelSize: 30 * root.s
            font.weight: Font.DemiBold
        }
        Text {
            id: hora
            anchors.horizontalCenter: parent.horizontalCenter
            y: data_.height - 6 * root.s
            color: Qt.rgba(1, 1, 1, 0.75)
            font.family: root.fonte
            font.pixelSize: 128 * root.s
            font.weight: Font.DemiBold
        }

        // Entrada "zoom-up": aparece crescendo e subindo um pouco
        transform: Translate { id: subida; y: 0 }
        Component.onCompleted: entradaRelogio.start()
        ParallelAnimation {
            id: entradaRelogio
            NumberAnimation { target: data_; property: "opacity"; from: 0; to: 1; duration: 500 }
            NumberAnimation { target: hora; property: "opacity"; from: 0; to: 1; duration: 500 }
            NumberAnimation { target: subida; property: "y"; from: 24 * root.s; to: 0; duration: 500; easing.type: Easing.OutCubic }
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
            // "terça-feira, 23 de dezembro"
            data_.text = agora.toLocaleDateString(Qt.locale(root.cfg("Locale", "pt_BR")), "dddd, d 'de' MMMM")
        }
    }

    // Dica após alguns segundos parado na cortina
    Text {
        id: dica
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.875
        text: "Clique ou pressione uma tecla para desbloquear"
        color: Qt.rgba(1, 1, 1, 0.9)
        font.family: root.fonte
        font.pixelSize: 17 * root.s
        font.weight: Font.DemiBold
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
    }
    Timer {
        id: tempoDica
        interval: 4000
        running: !root.prompt
        onTriggered: dica.opacity = 1
    }
    onPromptChanged: {
        dica.opacity = 0
        if (!prompt)
            tempoDica.restart()
    }

    // ── Prompt (avatar, nome, senha) ─────────────────────────────────────
    Column {
        id: caixa
        anchors.horizontalCenter: parent.horizontalCenter
        // Entra vindo de baixo, junto com a subida do relógio
        y: (parent.height - height) / 2 + (root.prompt ? 0 : parent.height * 0.35)
        spacing: 16 * root.s
        opacity: root.prompt ? 1 : 0
        visible: opacity > 0
        Behavior on y { NumberAnimation { duration: root.duracao; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: root.duracao } }

        // Avatar: foto do usuário ou ícone de pessoa; clique troca de usuário
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 128 * root.s
            height: width

            Rectangle {
                id: circulo
                anchors.fill: parent
                radius: width / 2
                color: Qt.rgba(236 / 255, 236 / 255, 236 / 255, 0.175)
                Text {
                    anchors.centerIn: parent
                    visible: foto.status !== Image.Ready
                    text: "\uf007"
                    color: Qt.rgba(1, 1, 1, 0.85)
                    font.family: root.icones
                    font.pixelSize: parent.width * 0.45
                }
            }
            Image {
                id: foto
                anchors.fill: parent
                source: root.userIcon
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
            MouseArea {
                anchors.fill: parent
                enabled: userModel.count > 1
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: listaUsuarios.open()
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.realName || root.userName
            color: "white"
            font.family: root.fonte
            font.pixelSize: 20 * root.s
            font.weight: Font.DemiBold
        }

        // Campo de senha em pílula, como o da extensão
        TextField {
            id: senha
            anchors.horizontalCenter: parent.horizontalCenter
            width: 300 * root.s
            height: 38 * root.s
            echoMode: TextInput.Password
            passwordCharacter: "●"
            placeholderText: "Senha"
            placeholderTextColor: Qt.rgba(1, 1, 1, 0.55)
            color: "white"
            selectionColor: Qt.rgba(1, 1, 1, 0.3)
            font.family: root.fonte
            font.pixelSize: 15 * root.s
            leftPadding: 16 * root.s
            rightPadding: 16 * root.s + indicadores.width
            horizontalAlignment: TextInput.AlignLeft
            verticalAlignment: TextInput.AlignVCenter
            background: Rectangle {
                radius: height / 2
                color: Qt.rgba(236 / 255, 236 / 255, 236 / 255, senha.activeFocus || senha.hovered ? 0.18 : 0.12)
            }
            onAccepted: root.entrar()
            onTextChanged: ocioso.restart()
            Keys.onEscapePressed: root.mostrarCortina()

            // Caps Lock e layout do teclado, dentro do campo
            Row {
                id: indicadores
                anchors.right: parent.right
                anchors.rightMargin: 12 * root.s
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6 * root.s
                Text {
                    visible: keyboard.capsLock
                    text: "\u21ea"
                    color: Qt.rgba(1, 1, 1, 0.85)
                    font.pixelSize: 15 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                }
                Rectangle {
                    visible: layoutNome.text !== ""
                    width: layoutNome.width + 6 * root.s
                    height: layoutNome.height
                    radius: 4 * root.s
                    color: "transparent"
                    border.color: Qt.rgba(1, 1, 1, 0.45)
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        id: layoutNome
                        anchors.centerIn: parent
                        text: {
                            var l = keyboard.layouts
                            return (l && l.length > keyboard.currentLayout && keyboard.currentLayout >= 0)
                                ? l[keyboard.currentLayout].shortName : ""
                        }
                        color: Qt.rgba(1, 1, 1, 0.75)
                        font.family: root.fonte
                        font.pixelSize: 10 * root.s
                        font.bold: true
                    }
                }
            }

            SequentialAnimation {
                id: tremer
                property real x0: 0
                ScriptAction { script: tremer.x0 = senha.x }
                NumberAnimation { target: senha; property: "x"; to: tremer.x0 - 12 * root.s; duration: 50 }
                NumberAnimation { target: senha; property: "x"; to: tremer.x0 + 12 * root.s; duration: 80 }
                NumberAnimation { target: senha; property: "x"; to: tremer.x0 - 8 * root.s; duration: 70 }
                NumberAnimation { target: senha; property: "x"; to: tremer.x0; duration: 60 }
            }
        }

        Text {
            id: mensagem
            anchors.horizontalCenter: parent.horizontalCenter
            width: 340 * root.s
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: "white"
            font.family: root.fonte
            font.pixelSize: 14 * root.s
            text: ""
        }
    }

    // Parado no prompt sem digitar: volta para a cortina
    Timer {
        id: ocioso
        interval: 60000
        running: root.prompt
        onTriggered: if (senha.text === "") root.mostrarCortina()
    }

    // ── Canto superior direito: sessão e energia ─────────────────────────
    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 10 * root.s
        spacing: 4 * root.s

        Botao {
            id: botaoSessao
            texto: sessaoNome.text
            icone: "\uf108"
            onClicked: listaSessoes.open()
            Text {
                id: sessaoNome
                visible: false
                text: ""
            }
        }
        Botao {
            id: botaoEnergia
            icone: "\uf011"
            onClicked: menuEnergia.open()
        }
    }

    // Nome da sessão escolhida
    Repeater {
        model: sessionModel
        Item {
            visible: false
            readonly property bool atual: index === root.sessionIndex
            onAtualChanged: if (atual) sessaoNome.text = model.name
            Component.onCompleted: if (atual) sessaoNome.text = model.name
        }
    }

    component Botao: Rectangle {
        id: b
        property string texto: ""
        property string icone: ""
        signal clicked()
        height: 30 * root.s
        width: linha.width + 20 * root.s
        radius: height / 2
        color: area.containsMouse ? Qt.rgba(1, 1, 1, 0.15) : "transparent"
        Row {
            id: linha
            anchors.centerIn: parent
            spacing: 8 * root.s
            Text {
                text: b.icone
                color: "white"
                font.family: root.icones
                font.pixelSize: 14 * root.s
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                visible: b.texto !== ""
                text: b.texto
                color: "white"
                font.family: root.fonte
                font.pixelSize: 14 * root.s
                font.weight: Font.DemiBold
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: b.clicked()
        }
    }

    component Menu_: Popup {
        id: m
        property alias itens: lista.model
        property var rotulo: function (i, modelo) { return "" }
        signal escolhido(int i)
        padding: 6 * root.s
        modal: true
        dim: false
        background: Rectangle {
            radius: 14 * root.s
            color: Qt.rgba(0.12, 0.12, 0.12, 0.92)
            border.color: Qt.rgba(1, 1, 1, 0.08)
        }
        contentItem: ListView {
            id: lista
            implicitWidth: 220 * root.s
            implicitHeight: contentHeight
            interactive: false
            delegate: Rectangle {
                width: lista.width
                height: 34 * root.s
                radius: 8 * root.s
                color: hover.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 12 * root.s
                    text: m.rotulo(index, model)
                    color: "white"
                    font.family: root.fonte
                    font.pixelSize: 14 * root.s
                }
                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: { m.escolhido(index); m.close() }
                }
            }
        }
        onClosed: if (root.prompt) senha.forceActiveFocus(); else root.forceActiveFocus()
    }

    Menu_ {
        id: listaSessoes
        x: parent.width - width - 10 * root.s
        y: 44 * root.s
        itens: sessionModel
        rotulo: function (i, modelo) { return (i === root.sessionIndex ? "✓  " : "    ") + modelo.name }
        onEscolhido: function (i) { root.sessionIndex = i }
    }

    Menu_ {
        id: menuEnergia
        x: parent.width - width - 10 * root.s
        y: 44 * root.s
        itens: {
            var l = []
            if (sddm.canSuspend) l.push({ nome: "Suspender", acao: "suspend" })
            if (sddm.canReboot) l.push({ nome: "Reiniciar", acao: "reboot" })
            if (sddm.canPowerOff) l.push({ nome: "Desligar", acao: "powerOff" })
            return l
        }
        rotulo: function (i, modelo) { return modelo.modelData.nome }
        onEscolhido: function (i) { sddm[itens[i].acao]() }
    }

    Menu_ {
        id: listaUsuarios
        x: (parent.width - width) / 2
        y: caixa.y + 140 * root.s
        itens: userModel
        rotulo: function (i, modelo) { return modelo.realName || modelo.name }
        onEscolhido: function (i) { root.userIndex = i; senha.text = "" }
    }

    // ── Entrada: tecla ou clique abre o prompt ───────────────────────────
    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: root.prompt ? senha.forceActiveFocus() : root.mostrarPrompt()
    }

    focus: true
    Keys.onPressed: function (evento) {
        if (root.prompt)
            return
        // A tecla só abre o prompt; não é digitada no campo de senha
        root.mostrarPrompt()
        evento.accepted = true
    }

    Component.onCompleted: root.forceActiveFocus()
}
