// Wi-Fi (clique no ícone de rede da barra): rede conectada, redes por perto e
// conexão com senha, tudo no painel (no lugar do popup do eww e do nmtui).
//   j/k ↑/↓  escolher     Enter  conectar     d  desconectar     f  esquecer a rede salva
//   r  procurar de novo   w  liga/desliga o Wi-Fi                Esc  voltar / fechar
// Fecha também com novo clique no ícone ou ao tirar o mouse (menos digitando a senha).
// Dados e ações pelo scripts/wifi (nmcli).
//   quickshell -c shell ipc call wifi toggle
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: wf

    property bool aberto: false
    property bool mouseEntrou: false
    property var estado: ({ radio: true, conectada: null, redes: [], conectando: false })
    // A conectada já aparece no cartão de cima: a lista fica com as outras
    readonly property var redes: (estado.redes || []).filter(function (r) { return !r.ativa })
    property int sel: 0
    property string modo: "lista" // lista · senha
    property string alvo: ""      // rede que pediu a senha
    property string ocupado: ""   // rede conectando agora (ou "radio", "escanear")
    property string aviso: ""
    property bool avisoErro: false
    readonly property string script: Quickshell.shellDir.toString().replace("file://", "") + "/scripts/wifi"

    function abrir() {
        mouseEntrou = false
        modo = "lista"
        aviso = ""
        sel = 0
        aberto = true
        atualizar()
        escanear()
    }
    function fechar() { aberto = false; modo = "lista" }
    function voltar() { modo === "senha" ? (modo = "lista") : fechar() }
    function atualizar() { if (!ler.running) ler.running = true }
    function escanear() {
        if (procurar.running) return
        procurar.running = true
    }
    function avisar(t, erro) { aviso = t; avisoErro = !!erro; limparAviso.restart() }
    function rodar(args, entrada, rotulo) {
        if (acao.running) return
        ocupado = rotulo
        acao.entrada = entrada || ""
        acao.command = [script].concat(args)
        acao.running = true
    }
    function conectar(r) {
        if (!r || r.ativa) return
        // Rede nova com senha: pede antes; salva ou aberta: tenta direto
        if (r.segura && !r.salva) { pedirSenha(r.ssid); return }
        rodar(["conectar", r.ssid], "", r.ssid)
    }
    function pedirSenha(ssid) {
        alvo = ssid
        modo = "senha"
        campoSenha.text = ""
    }
    function enviarSenha() {
        if (campoSenha.text === "") return
        modo = "lista"
        rodar(["conectar", alvo], campoSenha.text, alvo)
        campoSenha.text = ""
    }
    function iconeSinal(s) {
        return String.fromCodePoint(s >= 80 ? 0xf0928 : s >= 60 ? 0xf0925 : s >= 40 ? 0xf0922 : s >= 20 ? 0xf091f : 0xf092f)
    }

    Process {
        id: ler
        command: [wf.script, "estado"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { wf.estado = JSON.parse(text) } catch (e) { }
                wf.sel = Math.max(0, Math.min(wf.sel, wf.redes.length - 1))
            }
        }
    }
    Process {
        id: procurar
        command: [wf.script, "escanear"]
        onExited: wf.atualizar()
    }
    Process {
        id: acao
        property string entrada: ""
        stdinEnabled: true
        // A senha vai pela entrada padrão, não pela linha de comando
        onStarted: { write(entrada); stdinEnabled = false }
        onExited: { stdinEnabled = true; entrada = "" }
        stdout: StdioCollector {
            onStreamFinished: {
                var r
                try { r = JSON.parse(text) } catch (e) { r = { ok: false, erro: "resposta inválida do script" } }
                var rede = wf.ocupado
                wf.ocupado = ""
                if (r.ok) {
                    if (acao.command[1] === "conectar") wf.avisar("Conectado a " + rede + ".", false)
                } else if (r.senha) {
                    wf.pedirSenha(rede)
                    wf.avisar(r.erro, true)
                } else {
                    wf.avisar(r.erro, true)
                }
                wf.atualizar()
            }
        }
    }
    // Enquanto aberto, acompanha a conexão e o sinal
    Timer { running: wf.aberto; interval: 4000; repeat: true; onTriggered: wf.atualizar() }
    Timer { id: limparAviso; interval: 6000; onTriggered: wf.aviso = "" }

    IpcHandler {
        target: "wifi"
        function toggle(): void { wf.aberto ? wf.fechar() : wf.abrir() }
        function abrir(): void { wf.abrir() }
        function fechar(): void { wf.fechar() }
    }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    PanelWindow {
        visible: wf.aberto || wf.saida < 1
        anchors { top: true; right: true }
        margins { top: 6; right: 12 }
        implicitWidth: 380
        implicitHeight: caixa.implicitHeight
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-wifi"
        // Sob demanda: recebe o teclado ao abrir sem prender o mouse. Fixo enquanto a
        // janela existe (trocar com ela na tela prendia o teclado)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            id: caixa
            width: parent.width
            implicitHeight: conteudo.implicitHeight + 36
            y: -wf.saida * 24
            opacity: 1 - wf.saida
            radius: 20
            color: Tema.alfa(Tema.fundo, 0.985)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)
            focus: wf.aberto && wf.modo === "lista"

            // Saiu com o mouse: fecha depois de um tempinho (voltar a tempo cancela).
            // Só depois de o mouse ter entrado, e nunca digitando a senha
            HoverHandler {
                onHoveredChanged: {
                    if (hovered) { wf.mouseEntrou = true; fecharAoSair.stop() }
                    else if (wf.mouseEntrou && wf.aberto && wf.modo === "lista") fecharAoSair.restart()
                }
            }
            Timer { id: fecharAoSair; interval: 500; onTriggered: wf.fechar() }

            Keys.onPressed: function (e) {
                if (!wf.aberto) { e.accepted = true; return } // saindo da tela
                var r = wf.redes[wf.sel]
                if (e.key === Qt.Key_Escape) wf.voltar()
                else if (e.key === Qt.Key_J || e.key === Qt.Key_Down) wf.sel = Math.min(wf.sel + 1, wf.redes.length - 1)
                else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) wf.sel = Math.max(wf.sel - 1, 0)
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) wf.conectar(r)
                else if (e.key === Qt.Key_D && wf.estado.conectada) wf.rodar(["desconectar"], "", "desconectar")
                else if (e.key === Qt.Key_F && r && r.salva) wf.rodar(["esquecer", r.ssid], "", "esquecer")
                else if (e.key === Qt.Key_R) wf.escanear()
                else if (e.key === Qt.Key_W) wf.rodar(["radio", wf.estado.radio ? "off" : "on"], "", "radio")
                else return
                e.accepted = true
            }

            Column {
                id: conteudo
                x: 18; y: 18
                width: parent.width - 36
                spacing: 12

                // ── Cabeçalho: Wi-Fi ligado/desligado ─────────────────────
                Row {
                    width: parent.width
                    spacing: 12
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: String.fromCodePoint(wf.estado.radio ? 0xf05a9 : 0xf05aa)
                        color: wf.estado.radio ? Tema.primaria : Tema.apagado
                        font.family: Tema.icones
                        font.pixelSize: 24
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 36 - chave.width - 24
                        Text { text: "Wi-Fi"; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 17; font.weight: Font.Bold }
                        Text {
                            text: !wf.estado.radio ? "Desligado"
                                : wf.ocupado === "escanear" || procurar.running ? "Procurando redes…"
                                : wf.redes.length + (wf.redes.length === 1 ? " outra rede por perto" : " outras redes por perto")
                            color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11
                        }
                    }
                    // Chave liga/desliga
                    Rectangle {
                        id: chave
                        anchors.verticalCenter: parent.verticalCenter
                        width: 44; height: 24; radius: 12
                        color: wf.estado.radio ? Tema.primaria : Tema.alfa(Tema.texto, 0.15)
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Rectangle {
                            width: 18; height: 18; radius: 9
                            y: 3
                            x: wf.estado.radio ? parent.width - width - 3 : 3
                            color: Tema.fundo
                            Behavior on x { NumberAnimation { duration: 150 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wf.rodar(["radio", wf.estado.radio ? "off" : "on"], "", "radio")
                        }
                    }
                }

                // ── Rede conectada ───────────────────────────────────────
                Rectangle {
                    visible: wf.estado.conectada !== null && wf.estado.conectada !== undefined
                    width: parent.width
                    height: 62
                    radius: 14
                    color: Tema.alfa(Tema.primaria, 0.14)
                    border.width: 1
                    border.color: Tema.alfa(Tema.primaria, 0.45)
                    Text {
                        id: iconeAtual
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: wf.estado.conectada ? wf.iconeSinal(wf.estado.conectada.sinal) : ""
                        color: Tema.primaria
                        font.family: Tema.icones
                        font.pixelSize: 22
                    }
                    Column {
                        anchors.left: iconeAtual.right
                        anchors.leftMargin: 12
                        anchors.right: botaoDesligar.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Text {
                            width: parent.width
                            text: wf.estado.conectada ? wf.estado.conectada.ssid : ""
                            color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 13; font.weight: Font.Bold
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: wf.estado.conectada
                                ? "Conectado · " + wf.estado.conectada.sinal + "% · " + wf.estado.conectada.banda
                                  + (wf.estado.conectada.ip ? " · " + wf.estado.conectada.ip : "")
                                : ""
                            color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }
                    Rectangle {
                        id: botaoDesligar
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34; height: 34; radius: 10
                        color: toqueDesligar.containsMouse ? Tema.alfa(Tema.critico, 0.22) : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: String.fromCodePoint(0xf0156)
                            color: toqueDesligar.containsMouse ? Tema.critico : Tema.apagado
                            font.family: Tema.icones
                            font.pixelSize: 16
                        }
                        MouseArea {
                            id: toqueDesligar
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wf.rodar(["desconectar"], "", "desconectar")
                        }
                        ToolTip.visible: toqueDesligar.containsMouse
                        ToolTip.delay: 600
                        ToolTip.text: "Desconectar (d)"
                    }
                }

                // ── Senha de uma rede nova ───────────────────────────────
                Column {
                    visible: wf.modo === "senha"
                    width: parent.width
                    spacing: 8
                    Text {
                        width: parent.width
                        text: "Senha de «" + wf.alvo + "»"
                        color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 13; font.weight: Font.Bold
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        width: parent.width
                        height: 36
                        radius: 10
                        color: Tema.alfa(Tema.texto, 0.07)
                        TextField {
                            id: campoSenha
                            anchors.fill: parent
                            anchors.margins: 1
                            leftPadding: 12; rightPadding: 40
                            verticalAlignment: TextInput.AlignVCenter
                            background: null
                            echoMode: mostrar.checked ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "●"
                            placeholderText: "Senha do Wi-Fi"
                            placeholderTextColor: Tema.alfa(Tema.apagado, 0.7)
                            color: Tema.texto
                            selectionColor: Tema.alfa(Tema.primaria, 0.4)
                            font.family: Tema.fonte
                            font.pixelSize: 13
                            Keys.onReturnPressed: wf.enviarSenha()
                            Keys.onEnterPressed: wf.enviarSenha()
                            Keys.onEscapePressed: wf.voltar()
                        }
                        // Mostrar/esconder a senha
                        Text {
                            id: mostrar
                            property bool checked: false
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: String.fromCodePoint(checked ? 0xf0209 : 0xf0208)
                            color: Tema.apagado
                            font.family: Tema.icones
                            font.pixelSize: 16
                            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: mostrar.checked = !mostrar.checked }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: "transparent"
                            border.width: campoSenha.activeFocus ? 1.5 : 0
                            border.color: Tema.alfa(Tema.primaria, 0.7)
                        }
                    }
                    Text {
                        text: "Enter conectar · Esc voltar"
                        color: Tema.alfa(Tema.apagado, 0.8); font.family: Tema.fonte; font.pixelSize: 10
                    }
                }

                // ── Redes por perto ──────────────────────────────────────
                Flickable {
                    id: rolagem
                    visible: wf.modo === "lista" && wf.estado.radio && wf.redes.length > 0
                    width: parent.width
                    height: Math.min(lista.implicitHeight, 330)
                    contentHeight: lista.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    Column {
                        id: lista
                        width: rolagem.width
                        spacing: 4
                        Repeater {
                            model: wf.redes
                            Rectangle {
                                id: item
                                required property var modelData
                                required property int index
                                readonly property bool escolhido: index === wf.sel
                                readonly property bool esta: wf.ocupado === modelData.ssid
                                width: lista.width
                                height: 46
                                radius: 12
                                color: escolhido ? Tema.alfa(Tema.primaria, 0.14) : toque.containsMouse ? Tema.alfa(Tema.texto, 0.06) : "transparent"
                                border.width: escolhido ? 1 : 0
                                border.color: Tema.alfa(Tema.primaria, 0.5)
                                onEscolhidoChanged: if (escolhido) {
                                    if (y < rolagem.contentY) rolagem.contentY = y
                                    else if (y + height > rolagem.contentY + rolagem.height) rolagem.contentY = y + height - rolagem.height
                                }
                                Text {
                                    id: sinal
                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: wf.iconeSinal(item.modelData.sinal)
                                    color: item.modelData.ativa ? Tema.primaria : Tema.texto
                                    font.family: Tema.icones
                                    font.pixelSize: 18
                                }
                                Column {
                                    anchors.left: sinal.right
                                    anchors.leftMargin: 12
                                    anchors.right: marcas.left
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    Text {
                                        width: parent.width
                                        text: item.modelData.ssid
                                        color: Tema.texto
                                        font.family: Tema.fonte
                                        font.pixelSize: 13
                                        font.weight: item.modelData.ativa ? Font.Bold : Font.Normal
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        text: item.esta ? "Conectando…"
                                            : (item.modelData.ativa ? "Conectada · " : item.modelData.salva ? "Salva · " : "")
                                              + item.modelData.sinal + "% · " + item.modelData.banda
                                        color: item.esta ? Tema.secundaria : Tema.apagado
                                        font.family: Tema.fonte
                                        font.pixelSize: 10
                                    }
                                }
                                Row {
                                    id: marcas
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8
                                    Text {
                                        visible: item.modelData.segura
                                        text: String.fromCodePoint(0xf033e)
                                        color: Tema.apagado
                                        font.family: Tema.icones
                                        font.pixelSize: 13
                                    }
                                }
                                MouseArea {
                                    id: toque
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { wf.sel = item.index; wf.conectar(item.modelData) }
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: wf.modo === "lista" && wf.estado.radio && wf.redes.length === 0
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: procurar.running ? "Procurando redes…" : "Nenhuma outra rede por perto"
                    color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 12
                    topPadding: 6; bottomPadding: 6
                }

                Text {
                    visible: wf.aviso !== ""
                    width: parent.width
                    text: wf.aviso
                    color: wf.avisoErro ? Tema.critico : Tema.secundaria
                    font.family: Tema.fonte
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }

                Text {
                    visible: wf.modo === "lista"
                    width: parent.width
                    text: "j/k · Enter conectar · d desconectar · f esquecer · r procurar · w Wi-Fi"
                    color: Tema.alfa(Tema.apagado, 0.8)
                    font.family: Tema.fonte
                    font.pixelSize: 10
                    wrapMode: Text.Wrap
                }
            }

            Connections {
                target: wf
                function onModoChanged() {
                    if (wf.modo === "senha") campoSenha.forceActiveFocus()
                    else caixa.forceActiveFocus()
                }
            }
        }
    }
}
