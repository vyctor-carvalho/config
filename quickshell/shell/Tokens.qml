// Tokens de acesso do GitHub e do GitLab (ícone do git na barra, ao lado do relógio).
// Lista os tokens escondidos (●●●●), cadastra novos e copia ou apaga um depois de
// conferir a senha do usuário (3 tentativas; errou as 3, espera 1 minuto).
// Os tokens ficam no chaveiro do sistema; dados e ações pelo scripts/tokens.
//
//   j/k ↑/↓  escolher   c/Enter  copiar   d/Delete  apagar   a  adicionar   Esc  voltar / fechar
//   SUPER + G abre e fecha
//   quickshell -c shell ipc call tokens toggle
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland

Scope {
    id: tok

    property bool aberto: false
    property string modo: "lista" // lista · novo · senha
    property var lista: []
    property int sel: 0 // token escolhido pelo teclado
    property string aviso: ""
    property bool avisoErro: false

    // Pedido que espera a senha: { acao: "copiar" | "remover", id, nome }
    property var pedido: null
    readonly property int maxTentativas: 3
    property int tentativas: maxTentativas
    property double bloqueadoAte: 0
    property string erroSenha: ""
    property bool conferindo: false
    property string senhaPendente: ""

    // Formulário de novo token
    property string fNome: ""
    property string fProvedor: "github"
    property string fHost: "github.com"
    property string fUsuario: ""
    property string fEscopo: "geral"
    property string fProjeto: ""
    property string fPermissao: "ambos"
    property string fToken: ""
    property string erroForm: ""
    property bool salvando: false

    readonly property string script: Quickshell.shellDir.toString().replace("file://", "") + "/scripts/tokens"
    readonly property var provedores: ({
        github: { nome: "GitHub", icone: 0xf09b, cor: "#f0f6fc", fundo: "#24292f", host: "github.com" },
        gitlab: { nome: "GitLab", icone: 0xf296, cor: "#fc6d26", fundo: "#2b1d33", host: "gitlab.com" }
    })
    readonly property var permissoes: ({ leitura: "Leitura", escrita: "Escrita", ambos: "Leitura e escrita" })

    onAbertoChanged: aberto ? Paineis.abriu("qs-tokens") : Paineis.fechou("qs-tokens")
    Connections {
        target: Paineis
        function onAbertoChanged() { if (tok.aberto && Paineis.aberto !== "qs-tokens") tok.fechar() }
    }
    function abrir() {
        aberto = true
        modo = "lista"
        sel = 0
        atualizar()
    }
    function fechar() {
        cancelarSenha()
        aberto = false
    }
    function voltar() {
        if (modo === "senha") cancelarSenha()
        else if (modo === "novo") modo = "lista"
        else fechar()
    }
    function atualizar() {
        if (!ler.running)
            ler.running = true
    }
    function mostrarAviso(texto, erro) {
        aviso = texto
        avisoErro = !!erro
        limparAviso.restart()
    }

    function novo() {
        fNome = ""; fProvedor = "github"; fHost = provedores.github.host; fUsuario = ""
        fEscopo = "geral"; fProjeto = ""; fPermissao = "ambos"; fToken = ""; erroForm = ""
        modo = "novo"
    }
    function escolherProvedor(p) {
        // Troca o servidor só se ainda for o padrão do outro (GitLab próprio fica)
        if (fHost === "" || fHost === provedores[fProvedor].host)
            fHost = provedores[p].host
        fProvedor = p
    }
    function salvar() {
        if (salvando) return
        if (fToken.trim() === "") { erroForm = "Cole o token."; return }
        if (fUsuario.trim() === "") { erroForm = "Diga o usuário da conta."; return }
        if (fEscopo === "projeto" && fProjeto.trim() === "") { erroForm = "Diga o projeto (ex.: grupo/repositorio)."; return }
        erroForm = ""
        salvando = true
        gravar.command = [script, "adicionar", JSON.stringify({
            nome: fNome, provedor: fProvedor, host: fHost, usuario: fUsuario,
            escopo: fEscopo, projeto: fProjeto, permissao: fPermissao
        })]
        gravar.running = true
    }

    // ── Senha antes de copiar ou apagar ───────────────────────────────────
    function pedirSenha(acao, t) {
        var falta = Math.ceil((bloqueadoAte - Date.now()) / 1000)
        if (falta > 0) {
            mostrarAviso("Senha errada 3 vezes. Tente de novo em " + falta + " s.", true)
            return
        }
        pedido = { acao: acao, id: t.id, nome: t.nome, provedor: t.provedor }
        tentativas = maxTentativas
        erroSenha = ""
        modo = "senha"
    }
    function cancelarSenha() {
        if (conferindo) pam.abort()
        conferindo = false
        senhaPendente = ""
        pedido = null
        erroSenha = ""
        if (modo === "senha") modo = "lista"
    }
    function conferir(senha) {
        if (senha === "" || conferindo) return
        senhaPendente = senha
        conferindo = true
        erroSenha = ""
        pam.start()
    }
    function senhaCerta() {
        var p = pedido
        pedido = null
        modo = "lista"
        executar.command = [script, p.acao, p.id]
        executar.acao = p.acao
        executar.nome = p.nome
        executar.provedor = p.provedor
        executar.running = true
    }
    function senhaErrada() {
        tentativas -= 1
        if (tentativas > 0) {
            erroSenha = "Senha incorreta. " + (tentativas === 1 ? "Resta 1 tentativa." : "Restam " + tentativas + " tentativas.")
            return
        }
        bloqueadoAte = Date.now() + 60000
        cancelarSenha()
        mostrarAviso("Senha errada 3 vezes: cancelado. Tente de novo em 1 minuto.", true)
    }

    PamContext {
        id: pam
        config: "hyprlock" // mesma conferência de senha do bloqueio de tela
        onPamMessage: {
            if (responseRequired) {
                respond(tok.senhaPendente)
                tok.senhaPendente = ""
            }
        }
        onCompleted: function (resultado) {
            tok.conferindo = false
            if (!tok.pedido) return // cancelado enquanto conferia
            if (resultado === PamResult.Success) tok.senhaCerta()
            else tok.senhaErrada()
        }
        onError: function (e) {
            tok.conferindo = false
            tok.erroSenha = "Não foi possível conferir a senha."
        }
    }

    // ── Processos ─────────────────────────────────────────────────────────
    Process {
        id: ler
        command: [tok.script, "listar"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { tok.lista = JSON.parse(text) } catch (e) { tok.lista = [] }
                tok.sel = Math.max(0, Math.min(tok.sel, tok.lista.length - 1))
            }
        }
    }

    Process {
        id: gravar
        stdinEnabled: true
        // O token vai pela entrada padrão, não pela linha de comando
        onStarted: {
            write(tok.fToken.trim())
            stdinEnabled = false
        }
        onExited: stdinEnabled = true
        stdout: StdioCollector {
            onStreamFinished: {
                tok.salvando = false
                var r
                try { r = JSON.parse(text) } catch (e) { r = { ok: false, erro: "resposta inválida do script" } }
                if (!r.ok) { tok.erroForm = r.erro; return }
                tok.fToken = ""
                tok.modo = "lista"
                tok.mostrarAviso("Token salvo no chaveiro.", false)
                tok.atualizar()
            }
        }
    }

    Process {
        id: executar
        property string acao: ""
        property string nome: ""
        property string provedor: ""
        stdout: StdioCollector {
            onStreamFinished: {
                var r
                try { r = JSON.parse(text) } catch (e) { r = { ok: false, erro: "resposta inválida do script" } }
                if (!r.ok) { tok.mostrarAviso(r.erro, true); return }
                if (executar.acao === "copiar") {
                    // Fecha o painel e avisa só no canto (aviso temporário, fora da central)
                    tok.fechar()
                    var marca = Quickshell.shellDir.toString().replace("file://", "") + "/imagens/"
                        + (executar.provedor === "gitlab" ? "gitlab" : "github") + ".svg"
                    Quickshell.execDetached(["notify-send", "-a", "Tokens do git", "-i", marca,
                        "-h", "boolean:transient:true", "-h", "boolean:x-icone:true", "-t", "6000",
                        "«" + executar.nome + "» copiado", "Some da área de transferência em " + r.limpa_em + " s."])
                } else {
                    tok.mostrarAviso("«" + executar.nome + "» apagado.", false)
                    tok.atualizar()
                }
            }
        }
    }

    Timer { id: limparAviso; interval: 5000; onTriggered: tok.aviso = "" }

    IpcHandler {
        target: "tokens"
        function toggle(): void { tok.aberto ? tok.fechar() : tok.abrir() }
        function abrir(): void { tok.abrir() }
        function fechar(): void { tok.fechar() }
        function novo(): void { tok.abrir(); tok.novo() }
    }

    // ── Peças reaproveitadas ──────────────────────────────────────────────
    // Botão de escolha (provedor, escopo, permissão)
    component Opcao: Rectangle {
        id: op
        property string rotulo: ""
        property int icone: 0
        property color corIcone: Tema.primaria
        property bool marcado: false
        signal escolhido()
        implicitWidth: linha.implicitWidth + 24
        implicitHeight: 32
        radius: 10
        color: marcado ? Tema.alfa(Tema.primaria, 0.25) : sobre.containsMouse ? Tema.alfa(Tema.texto, 0.1) : Tema.alfa(Tema.texto, 0.05)
        border.width: marcado ? 1 : 0
        border.color: Tema.alfa(Tema.primaria, 0.6)
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
            id: linha
            anchors.centerIn: parent
            spacing: 7
            Text {
                visible: op.icone !== 0
                anchors.verticalCenter: parent.verticalCenter
                text: op.icone ? String.fromCodePoint(op.icone) : ""
                color: op.corIcone
                font.family: Tema.icones
                font.pixelSize: 15
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: op.rotulo
                color: Tema.texto
                font.family: Tema.fonte
                font.pixelSize: 12
                font.weight: op.marcado ? Font.Bold : Font.Normal
            }
        }
        MouseArea {
            id: sobre
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: op.escolhido()
        }
    }

    // Campo de texto com rótulo em cima
    component Campo: Column {
        id: cp
        property string rotulo: ""
        property alias text: entrada.text
        property alias placeholder: entrada.placeholderText
        property bool senha: false
        property alias campo: entrada
        signal confirmado()
        spacing: 4
        Text {
            visible: cp.rotulo !== ""
            text: cp.rotulo
            color: Tema.apagado
            font.family: Tema.fonte
            font.pixelSize: 11
            font.weight: Font.Bold
        }
        Rectangle {
            width: cp.width
            height: 36
            radius: 10
            color: Tema.alfa(Tema.texto, 0.07)
            TextField {
                id: entrada
                anchors.fill: parent
                anchors.margins: 1 // não cobre a borda
                leftPadding: 12
                rightPadding: 12
                verticalAlignment: TextInput.AlignVCenter
                background: null
                echoMode: cp.senha ? TextInput.Password : TextInput.Normal
                passwordCharacter: "●"
                placeholderTextColor: Tema.alfa(Tema.apagado, 0.7)
                color: Tema.texto
                selectionColor: Tema.alfa(Tema.primaria, 0.4)
                font.family: Tema.fonte
                font.pixelSize: 13
                Keys.onReturnPressed: cp.confirmado()
                Keys.onEnterPressed: cp.confirmado()
                Keys.onEscapePressed: tok.voltar()
            }
            // Borda por cima do texto: um token comprido não apaga o lado direito
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: "transparent"
                border.width: entrada.activeFocus ? 1.5 : 0
                border.color: Tema.alfa(Tema.primaria, 0.7)
            }
        }
    }

    // Botão com ícone e texto
    component Botao: Rectangle {
        id: bt
        property string rotulo: ""
        property int icone: 0
        property bool destaque: false
        property bool ativo: true
        signal clicado()
        implicitWidth: linhaBt.implicitWidth + 26
        implicitHeight: 34
        radius: 11
        opacity: ativo ? 1 : 0.5
        color: destaque ? (toqueBt.containsMouse ? Tema.primaria : Tema.alfa(Tema.primaria, 0.85))
                        : (toqueBt.containsMouse ? Tema.alfa(Tema.primaria, 0.22) : Tema.alfa(Tema.texto, 0.06))
        Behavior on color { ColorAnimation { duration: 120 } }
        Row {
            id: linhaBt
            anchors.centerIn: parent
            spacing: 7
            Text {
                visible: bt.icone !== 0
                anchors.verticalCenter: parent.verticalCenter
                text: bt.icone ? String.fromCodePoint(bt.icone) : ""
                color: bt.destaque ? Tema.fundo : Tema.primaria
                font.family: Tema.icones
                font.pixelSize: 15
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: bt.rotulo
                color: bt.destaque ? Tema.fundo : Tema.texto
                font.family: Tema.fonte
                font.pixelSize: 12
                font.weight: Font.Bold
            }
        }
        MouseArea {
            id: toqueBt
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (bt.ativo) bt.clicado()
        }
    }

    // Ícone do provedor num círculo com a cor da marca
    component Marca: Rectangle {
        id: mc
        property string provedor: "github"
        property int tamanho: 38
        width: tamanho
        height: tamanho
        radius: tamanho / 2
        color: (tok.provedores[provedor] || tok.provedores.github).fundo
        Text {
            anchors.centerIn: parent
            text: String.fromCodePoint((tok.provedores[mc.provedor] || tok.provedores.github).icone)
            color: (tok.provedores[mc.provedor] || tok.provedores.github).cor
            font.family: Tema.icones
            font.pixelSize: mc.tamanho * 0.55
        }
    }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    PanelWindow {
        visible: tok.aberto || tok.saida < 1
        id: janelaTok
        anchors { top: true; left: true }
        margins { top: 3; left: Paineis.posicao("qs-tokens", 432, janelaTok.screen ? janelaTok.screen.width : 0, 90) }
        implicitWidth: 432 // múltiplo de 4: inteiro na escala 1.25, sem cortar a borda direita
        implicitHeight: conteudo.implicitHeight + 36
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-tokens"
        // Fixo enquanto a janela existe (trocar com ela na tela prendia o teclado)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            id: caixa
            width: parent.width
            height: parent.height
            y: -tok.saida * 24
            opacity: 1 - tok.saida
            radius: 20
            color: Tema.alfa(Tema.fundo, 0.94)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)
            focus: tok.aberto && tok.modo === "lista"

            Keys.onPressed: function (e) {
                if (!tok.aberto) { e.accepted = true; return } // saindo da tela
                var t = tok.lista[tok.sel]
                if (e.key === Qt.Key_Escape) tok.voltar()
                else if (tok.modo !== "lista") return
                else if (e.key === Qt.Key_A) tok.novo()
                else if (e.key === Qt.Key_J || e.key === Qt.Key_Down) tok.sel = Math.min(tok.sel + 1, tok.lista.length - 1)
                else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) tok.sel = Math.max(tok.sel - 1, 0)
                else if (e.key === Qt.Key_G) tok.sel = (e.modifiers & Qt.ShiftModifier) ? tok.lista.length - 1 : 0
                else if (t && (e.key === Qt.Key_C || e.key === Qt.Key_Y || e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) tok.pedirSenha("copiar", t)
                else if (t && (e.key === Qt.Key_D || e.key === Qt.Key_X || e.key === Qt.Key_Delete)) tok.pedirSenha("remover", t)
                else return
                e.accepted = true
            }

            Column {
                id: conteudo
                x: 18
                y: 18
                width: parent.width - 36
                spacing: 14

                // ── Cabeçalho ─────────────────────────────────────────────
                Row {
                    width: parent.width
                    spacing: 12
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: String.fromCodePoint(0xf02a2)
                        color: Tema.primaria
                        font.family: Tema.icones
                        font.pixelSize: 26
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 38 - (botaoNovo.visible ? botaoNovo.width + 12 : 0)
                        spacing: 2
                        Text {
                            text: tok.modo === "novo" ? "Novo token" : tok.modo === "senha" ? "Confirme sua senha" : "Tokens de acesso"
                            color: Tema.texto
                            font.family: Tema.fonte
                            font.pixelSize: 17
                            font.weight: Font.Bold
                        }
                        Text {
                            text: tok.modo === "lista"
                                ? (tok.lista.length ? tok.lista.length + (tok.lista.length === 1 ? " token guardado" : " tokens guardados") + " no chaveiro" : "Nenhum token guardado ainda")
                                : tok.modo === "novo" ? "Fica no chaveiro do sistema, nunca em arquivo" : "Para ver o que está guardado"
                            color: Tema.apagado
                            font.family: Tema.fonte
                            font.pixelSize: 12
                        }
                    }
                    Botao {
                        id: botaoNovo
                        visible: tok.modo === "lista"
                        anchors.verticalCenter: parent.verticalCenter
                        icone: 0xf0415
                        rotulo: "Adicionar"
                        destaque: true
                        onClicado: tok.novo()
                    }
                }

                // ── Lista ─────────────────────────────────────────────────
                Flickable {
                    id: rolagem
                    visible: tok.modo === "lista" && tok.lista.length > 0
                    width: parent.width
                    height: Math.min(lista.implicitHeight, 430)
                    contentHeight: lista.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: lista
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: tok.lista
                            Rectangle {
                                id: cartao
                                required property var modelData
                                required property int index
                                readonly property bool escolhido: index === tok.sel
                                width: lista.width
                                height: 78
                                radius: 14
                                color: escolhido ? Tema.alfa(Tema.primaria, 0.12) : Tema.alfa(Tema.texto, 0.05)
                                border.width: escolhido ? 1 : 0
                                border.color: Tema.alfa(Tema.primaria, 0.5)
                                // Rola a lista até o escolhido
                                onEscolhidoChanged: if (escolhido) {
                                    if (y < rolagem.contentY) rolagem.contentY = y
                                    else if (y + height > rolagem.contentY + rolagem.height) rolagem.contentY = y + height - rolagem.height
                                }

                                Marca {
                                    id: marca
                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    provedor: cartao.modelData.provedor
                                }
                                Column {
                                    anchors.left: marca.right
                                    anchors.leftMargin: 12
                                    anchors.right: acoes.left
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 3
                                    Text {
                                        width: parent.width
                                        text: cartao.modelData.nome
                                        color: Tema.texto
                                        font.family: Tema.fonte
                                        font.pixelSize: 13
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        width: parent.width
                                        text: "@" + cartao.modelData.usuario + "  ·  " + cartao.modelData.host
                                        color: Tema.apagado
                                        font.family: Tema.fonte
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                    }
                                    Row {
                                        spacing: 6
                                        Repeater {
                                            model: [
                                                cartao.modelData.escopo === "projeto" ? String.fromCodePoint(0xf0ccf) + " " + cartao.modelData.projeto : String.fromCodePoint(0xf059f) + " Geral",
                                                tok.permissoes[cartao.modelData.permissao] || cartao.modelData.permissao
                                            ]
                                            Rectangle {
                                                required property var modelData
                                                width: Math.min(rotuloChip.implicitWidth + 12, 150)
                                                height: 17
                                                radius: 6
                                                color: Tema.alfa(Tema.secundaria, 0.15)
                                                Text {
                                                    id: rotuloChip
                                                    anchors.centerIn: parent
                                                    width: Math.min(implicitWidth, 138)
                                                    text: parent.modelData
                                                    color: Tema.secundaria
                                                    font.family: Tema.icones
                                                    font.pixelSize: 10
                                                    elide: Text.ElideRight
                                                }
                                            }
                                        }
                                    }
                                    Text {
                                        text: "●●●●●●●●●●●●●●●●"
                                        color: Tema.alfa(Tema.texto, 0.45)
                                        font.pixelSize: 8
                                        font.letterSpacing: 1
                                    }
                                }
                                Row {
                                    id: acoes
                                    anchors.right: parent.right
                                    anchors.rightMargin: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 4
                                    Repeater {
                                        model: [
                                            { icone: 0xf018f, acao: "copiar", dica: "Copiar (pede a senha)" },
                                            { icone: 0xf0a7a, acao: "remover", dica: "Apagar (pede a senha)" }
                                        ]
                                        Rectangle {
                                            id: acao
                                            required property var modelData
                                            width: 34
                                            height: 34
                                            radius: 10
                                            color: toqueAcao.containsMouse
                                                ? (acao.modelData.acao === "remover" ? Tema.alfa(Tema.critico, 0.22) : Tema.alfa(Tema.primaria, 0.22))
                                                : "transparent"
                                            Behavior on color { ColorAnimation { duration: 120 } }
                                            Text {
                                                anchors.centerIn: parent
                                                text: String.fromCodePoint(acao.modelData.icone)
                                                color: acao.modelData.acao === "remover"
                                                    ? (toqueAcao.containsMouse ? Tema.critico : Tema.apagado)
                                                    : Tema.primaria
                                                font.family: Tema.icones
                                                font.pixelSize: 16
                                            }
                                            MouseArea {
                                                id: toqueAcao
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: { tok.sel = cartao.index; tok.pedirSenha(acao.modelData.acao, cartao.modelData) }
                                            }
                                            ToolTip.visible: toqueAcao.containsMouse
                                            ToolTip.delay: 600
                                            ToolTip.text: acao.modelData.dica
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── Formulário de novo token ──────────────────────────────
                Column {
                    visible: tok.modo === "novo"
                    width: parent.width
                    spacing: 12

                    Column {
                        spacing: 4
                        Text { text: "Onde"; color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11; font.weight: Font.Bold }
                        Row {
                            spacing: 6
                            Repeater {
                                model: ["github", "gitlab"]
                                Opcao {
                                    required property string modelData
                                    icone: tok.provedores[modelData].icone
                                    corIcone: tok.provedores[modelData].cor
                                    rotulo: tok.provedores[modelData].nome
                                    marcado: tok.fProvedor === modelData
                                    onEscolhido: tok.escolherProvedor(modelData)
                                }
                            }
                        }
                    }

                    Row {
                        width: parent.width
                        spacing: 10
                        Campo {
                            id: campoUsuario
                            width: (parent.width - 10) / 2
                            rotulo: "Usuário da conta"
                            placeholder: "seu usuário no " + tok.provedores[tok.fProvedor].nome
                            text: tok.fUsuario
                            onTextChanged: tok.fUsuario = text
                            onConfirmado: tok.salvar()
                        }
                        Campo {
                            width: (parent.width - 10) / 2
                            rotulo: "Servidor"
                            placeholder: tok.provedores[tok.fProvedor].host
                            text: tok.fHost
                            onTextChanged: tok.fHost = text
                            onConfirmado: tok.salvar()
                        }
                    }

                    Column {
                        spacing: 4
                        Text { text: "Vale para"; color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11; font.weight: Font.Bold }
                        Row {
                            spacing: 6
                            Opcao { icone: 0xf059f; rotulo: "Geral"; marcado: tok.fEscopo === "geral"; onEscolhido: tok.fEscopo = "geral" }
                            Opcao { icone: 0xf0ccf; rotulo: "Um projeto"; marcado: tok.fEscopo === "projeto"; onEscolhido: tok.fEscopo = "projeto" }
                        }
                    }
                    Campo {
                        visible: tok.fEscopo === "projeto"
                        width: parent.width
                        rotulo: "Projeto"
                        placeholder: "grupo/repositorio"
                        text: tok.fProjeto
                        onTextChanged: tok.fProjeto = text
                        onConfirmado: tok.salvar()
                    }

                    Column {
                        spacing: 4
                        Text { text: "Permissão"; color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11; font.weight: Font.Bold }
                        Row {
                            spacing: 6
                            Opcao { icone: 0xf0208; rotulo: "Leitura"; marcado: tok.fPermissao === "leitura"; onEscolhido: tok.fPermissao = "leitura" }
                            Opcao { icone: 0xf03eb; rotulo: "Escrita"; marcado: tok.fPermissao === "escrita"; onEscolhido: tok.fPermissao = "escrita" }
                            Opcao { icone: 0xf04e6; rotulo: "Ambos"; marcado: tok.fPermissao === "ambos"; onEscolhido: tok.fPermissao = "ambos" }
                        }
                    }

                    Campo {
                        width: parent.width
                        rotulo: "Nome (opcional)"
                        placeholder: tok.fEscopo === "projeto" && tok.fProjeto !== "" ? tok.fProjeto : "ex.: notebook de casa"
                        text: tok.fNome
                        onTextChanged: tok.fNome = text
                        onConfirmado: tok.salvar()
                    }
                    Campo {
                        width: parent.width
                        rotulo: "Token"
                        placeholder: tok.fProvedor === "github" ? "ghp_… ou github_pat_…" : "glpat-…"
                        senha: true
                        text: tok.fToken
                        onTextChanged: tok.fToken = text
                        onConfirmado: tok.salvar()
                    }

                    Text {
                        visible: tok.erroForm !== ""
                        width: parent.width
                        text: tok.erroForm
                        color: Tema.critico
                        font.family: Tema.fonte
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }

                    Row {
                        spacing: 8
                        Botao { icone: 0xf0193; rotulo: tok.salvando ? "Salvando…" : "Salvar"; destaque: true; ativo: !tok.salvando; onClicado: tok.salvar() }
                        Botao { rotulo: "Cancelar"; onClicado: tok.modo = "lista" }
                    }
                }

                // ── Senha ─────────────────────────────────────────────────
                Column {
                    id: telaSenha
                    visible: tok.modo === "senha"
                    width: parent.width
                    spacing: 10

                    Text {
                        width: parent.width
                        text: tok.pedido
                            ? (tok.pedido.acao === "copiar" ? "Digite a senha do seu usuário para copiar " : "Digite a senha do seu usuário para apagar ") + "«" + tok.pedido.nome + "»."
                            : ""
                        color: Tema.texto
                        font.family: Tema.fonte
                        font.pixelSize: 13
                        wrapMode: Text.Wrap
                    }
                    Campo {
                        id: campoSenha
                        width: parent.width
                        senha: true
                        placeholder: tok.conferindo ? "Conferindo…" : "Senha"
                        onConfirmado: {
                            tok.conferir(text)
                            text = ""
                        }
                    }
                    Text {
                        width: parent.width
                        text: tok.erroSenha !== "" ? tok.erroSenha
                            : tok.tentativas + (tok.tentativas === 1 ? " tentativa" : " tentativas")
                        color: tok.erroSenha !== "" ? Tema.critico : Tema.apagado
                        font.family: Tema.fonte
                        font.pixelSize: 12
                        wrapMode: Text.Wrap
                    }
                    Row {
                        spacing: 8
                        Botao {
                            icone: 0xf033f
                            rotulo: tok.pedido && tok.pedido.acao === "remover" ? "Apagar" : "Copiar"
                            destaque: true
                            ativo: !tok.conferindo
                            onClicado: { tok.conferir(campoSenha.text); campoSenha.text = "" }
                        }
                        Botao { rotulo: "Cancelar"; onClicado: tok.cancelarSenha() }
                    }
                }
                Connections {
                    target: tok
                    function onModoChanged() {
                        if (tok.modo === "senha") campoSenha.campo.forceActiveFocus()
                        else if (tok.modo === "novo") campoUsuario.campo.forceActiveFocus()
                        else caixa.forceActiveFocus()
                    }
                }

                Text {
                    visible: tok.aviso !== ""
                    width: parent.width
                    text: tok.aviso
                    color: tok.avisoErro ? Tema.critico : Tema.secundaria
                    font.family: Tema.fonte
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                }

                Text {
                    text: tok.modo === "lista" ? (tok.lista.length ? "j/k escolher · c copiar · d apagar · a adicionar · Esc fechar" : "a adicionar · Esc fechar") : "Enter confirmar · Esc voltar"
                    color: Tema.alfa(Tema.apagado, 0.8)
                    font.family: Tema.fonte
                    font.pixelSize: 10
                }
            }
        }
    }
}
