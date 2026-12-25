// Lançador (SUPER + R), no lugar do rofi. Abas:
//   Apps      aplicativos (.desktop), mais usados primeiro; conta "2+2" vira calculadora
//   Janelas   janelas abertas no Hyprland (foca a escolhida)
//   Comandos  qualquer comando do PATH (Shift+Enter roda num terminal)
//   Arquivos  navega a partir da home (Backspace com a busca vazia sobe uma pasta)
//   Atalhos   todos os atalhos do Hyprland, lidos ao vivo (SUPER + F1)
//
// Teclas (o texto digitado vai sempre para a busca, como no rofi):
//   ↑ ↓ ou Ctrl/Alt + j k   mover         Tab, Shift+Tab ou Alt + h l   trocar de aba
//   Ctrl + d u ou PgDn/PgUp  pular 8      Alt + g / Alt + Shift + g     primeiro / último
//   Ctrl + 1..5              ir para aba   Enter abrir · Shift+Enter alternativo · Esc fechar
//
//   quickshell -c shell ipc call lancador toggle
//   quickshell -c shell ipc call lancador abrir atalhos
import QtQuick
import QtQuick.Controls
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: lanc

    property bool aberto: false
    property int aba: 0
    property string consulta: ""
    property int indice: 0
    property var usos: ({}) // id do app -> vezes aberto
    property var janelas: []
    property var comandos: []
    property var atalhos: []
    property var arquivos: []
    property string pasta: Quickshell.env("HOME")
    property var ultimoMouse: null // posição global do mouse no último movimento

    readonly property string home: Quickshell.env("HOME")
    readonly property string arqUsos: home + "/.local/state/quickshell/lancador.json"
    readonly property var abas: [
        { id: "apps", nome: "Apps", icone: 0xF003B, dica: "Buscar aplicativos ou fazer uma conta" },
        { id: "janelas", nome: "Janelas", icone: 0xF05B6, dica: "Buscar janelas abertas" },
        { id: "comandos", nome: "Comandos", icone: 0xF018D, dica: "Digite um comando" },
        { id: "arquivos", nome: "Arquivos", icone: 0xF024B, dica: "Buscar nesta pasta" },
        { id: "atalhos", nome: "Atalhos", icone: 0xF030C, dica: "Buscar atalhos do Hyprland" }
    ]

    // ── Abrir / fechar ───────────────────────────────────────────────────
    function abrir(nomeAba) {
        var i = abas.findIndex(function (a) { return a.id === nomeAba })
        aba = i >= 0 ? i : 0
        consulta = ""
        indice = 0
        pasta = home
        ultimoMouse = null
        aberto = true
        carregarAba()
    }
    function fechar() {
        aberto = false
    }
    function trocarAba(d) {
        aba = (aba + d + abas.length) % abas.length
        indice = 0
        carregarAba()
    }
    function irParaAba(i) {
        aba = i
        indice = 0
        carregarAba()
    }
    function carregarAba() {
        var id = abas[aba].id
        if (id === "janelas") lerJanelas.running = true
        else if (id === "comandos" && comandos.length === 0) lerComandos.running = true
        else if (id === "atalhos") lerAtalhos.running = true
    }

    // ── Busca ────────────────────────────────────────────────────────────
    // Pontua um texto: começo > começo de palavra > contém > letras em ordem; -1 = não bate
    function pontuar(texto, q) {
        if (!texto) return -1
        var t = texto.toLowerCase()
        if (q === "") return 0
        if (t.startsWith(q)) return 100
        var p = t.indexOf(q)
        if (p > 0 && /[\s\-_.\/]/.test(t[p - 1])) return 80
        if (p >= 0) return 60
        // Letras em ordem ("ffx" acha "firefox"), mas sem espalhar demais:
        // no máximo 2 letras de distância entre uma e outra
        var j = 0, falhas = 0, desde = 0
        for (var i = 0; i < t.length && j < q.length; i++) {
            if (t[i] === q[j]) { j++; desde = 0 }
            else if (j > 0 && ++desde > 2) return -1
            else if (j > 0) falhas++
        }
        return j === q.length ? Math.max(1, 30 - falhas) : -1
    }
    function melhor(q, campos) {
        var m = -1
        for (var i = 0; i < campos.length; i++)
            m = Math.max(m, pontuar(campos[i], q) - (i > 0 ? 25 : 0)) // nome vale mais
        return m
    }
    function ordenar(lista) {
        return lista.filter(function (x) { return x.pontos >= 0 })
            .sort(function (a, b) { return b.pontos - a.pontos || a.nome.localeCompare(b.nome) })
    }

    function iconeApp(nome) {
        if (!nome) return ""
        if (nome.startsWith("/")) return "file://" + nome
        return Quickshell.iconPath(nome, true)
    }

    // Conta simples: só números e operadores
    function conta(q) {
        if (!/^[\d\s+\-*\/().,%^]+$/.test(q) || !/\d\s*[+\-*\/%^]\s*[\d(]/.test(q)) return null
        try {
            var r = Function('"use strict"; return (' + q.replace(/,/g, ".").replace(/\^/g, "**") + ")")()
            if (typeof r !== "number" || !isFinite(r)) return null
            return String(Math.round(r * 1e10) / 1e10).replace(".", ",")
        } catch (e) {
            return null
        }
    }

    readonly property var itens: {
        var q = consulta.trim().toLowerCase()
        var id = abas[aba].id
        var lista = []

        if (id === "apps") {
            var r = conta(consulta.trim())
            if (r !== null)
                lista.push({ nome: "= " + r, desc: "Enter copia o resultado", glifo: 0xF00EC, pontos: 1000, acao: "copiar", valor: r.replace(",", ".") })
            DesktopEntries.applications.values.forEach(function (e) {
                if (e.noDisplay) return
                var p = lanc.melhor(q, [e.name, e.genericName, (e.keywords || []).join(" "), e.comment])
                if (p < 0) return
                var n = lanc.usos[e.id] || 0
                lista.push({ nome: e.name, desc: e.genericName || e.comment || "", icone: lanc.iconeApp(e.icon),
                             glifo: 0xF003B, pontos: p + Math.min(n * 3, 40), acao: "app", entrada: e })
            })
        } else if (id === "janelas") {
            janelas.forEach(function (w) {
                var p = lanc.melhor(q, [w.title, w.class])
                if (p < 0) return
                var e = DesktopEntries.heuristicLookup(w.class)
                lista.push({ nome: w.title || w.class, desc: (e ? e.name : w.class) + "  ·  workspace " + w.workspace.name,
                             icone: e ? lanc.iconeApp(e.icon) : "", glifo: 0xF05B6, pontos: p, acao: "janela", valor: w.address })
            })
            if (q === "") return lista // na ordem em que o Hyprland lista
        } else if (id === "comandos") {
            if (q === "") return [{ nome: "Digite um comando", desc: "Enter roda em segundo plano · Shift+Enter num terminal", glifo: 0xF018D, pontos: 0, acao: "nada" }]
            lista.push({ nome: consulta.trim(), desc: "Executar", glifo: 0xF040A, pontos: 1000, acao: "comando", valor: consulta.trim() })
            var primeiro = consulta.trim().split(" ")[0].toLowerCase()
            var achados = 0
            for (var i = 0; i < comandos.length && achados < 60; i++) {
                var c = comandos[i]
                var p = pontuar(c, primeiro)
                if (p >= 60 && c !== consulta.trim()) {
                    lista.push({ nome: c, desc: "", glifo: 0xF018D, pontos: p, acao: "comando", valor: c })
                    achados++
                }
            }
        } else if (id === "arquivos") {
            arquivos.forEach(function (f) {
                var p = pontuar(f.nome, q)
                if (p < 0) return
                lista.push({ nome: f.nome, desc: f.pasta ? "pasta" : "", glifo: f.pasta ? 0xF024B : lanc.glifoArquivo(f.nome),
                             pontos: p + (f.pasta ? 5 : 0), acao: f.pasta ? "entrar" : "arquivo", valor: f.caminho })
            })
        } else if (id === "atalhos") {
            atalhos.forEach(function (a) {
                var p = lanc.melhor(q, [a.desc, a.combo])
                if (p < 0) return
                lista.push({ nome: a.desc, desc: "", combo: a.combo, glifo: 0xF030C, pontos: p, acao: "nada" })
            })
            if (q === "") return lista
        }
        return ordenar(lista)
    }
    onItensChanged: if (indice >= itens.length) indice = Math.max(0, itens.length - 1)
    onConsultaChanged: { indice = 0; ultimoMouse = null }

    function glifoArquivo(nome) {
        var ext = nome.split(".").pop().toLowerCase()
        if (["png", "jpg", "jpeg", "webp", "gif", "svg"].indexOf(ext) >= 0) return 0xF021F
        if (["mp4", "mkv", "webm", "mov"].indexOf(ext) >= 0) return 0xF022B
        if (["mp3", "flac", "ogg", "wav"].indexOf(ext) >= 0) return 0xF0223
        if (["pdf"].indexOf(ext) >= 0) return 0xF0226
        if (["zip", "tar", "gz", "xz", "7z", "rar"].indexOf(ext) >= 0) return 0xF05C4
        if (["sh", "py", "js", "ts", "lua", "nix", "qml", "rs", "c", "go", "java"].indexOf(ext) >= 0) return 0xF022E
        return 0xF0214
    }

    // ── Ações ────────────────────────────────────────────────────────────
    function ativar(item, alternativo) {
        if (!item) return
        switch (item.acao) {
        case "app":
            var e = item.entrada
            var m = Object.assign({}, usos)
            m[e.id] = (m[e.id] || 0) + 1
            usos = m
            salvarUsos()
            if (e.runInTerminal) Quickshell.execDetached(["ghostty", "-e"].concat(e.command))
            else e.execute()
            break
        case "janela":
            Quickshell.execDetached(["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:' + item.valor + '" })'])
            break
        case "comando":
            if (alternativo) Quickshell.execDetached(["ghostty", "-e", "zsh", "-ic", item.valor + "; exec zsh"])
            else Quickshell.execDetached(["bash", "-lc", item.valor])
            break
        case "entrar":
            pasta = item.valor
            consulta = ""
            return // continua aberto
        case "arquivo":
            Qt.openUrlExternally("file://" + item.valor)
            break
        case "copiar":
            Quickshell.execDetached(["wl-copy", item.valor])
            break
        default:
            return
        }
        fechar()
    }
    function subirPasta() {
        if (pasta === "/") return
        pasta = pasta.replace(/\/[^\/]+\/?$/, "") || "/"
    }

    // ── Dados ────────────────────────────────────────────────────────────
    Process {
        running: true
        command: ["cat", lanc.arqUsos]
        stdout: StdioCollector {
            onStreamFinished: { try { lanc.usos = JSON.parse(text) } catch (e) {} }
        }
    }
    function salvarUsos() {
        Quickshell.execDetached(["bash", "-c", 'mkdir -p "$(dirname "$1")" && printf %s "$2" > "$1"', "_", arqUsos, JSON.stringify(usos)])
    }

    Process {
        id: lerJanelas
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    lanc.janelas = JSON.parse(text).filter(function (w) { return w.mapped !== false && w.title !== "" })
                        .sort(function (a, b) { return a.focusHistoryID - b.focusHistoryID })
                    // A janela em foco vai para o fim, como no Alt+Tab: Enter volta para a anterior
                    if (lanc.janelas.length > 1) lanc.janelas = lanc.janelas.slice(1).concat([lanc.janelas[0]])
                } catch (e) { lanc.janelas = [] }
            }
        }
    }
    Process {
        id: lerComandos
        command: ["bash", "-c", "compgen -c | grep -v '^[_.]' | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: lanc.comandos = text.split("\n").filter(function (s) { return s !== "" })
        }
    }
    Process {
        id: lerAtalhos
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                var nomesTecla = { "mouse:272": "botão esquerdo", "mouse:273": "botão direito", "mouse_down": "scroll ↓", "mouse_up": "scroll ↑" }
                try {
                    lanc.atalhos = JSON.parse(text).map(function (b) {
                        var m = b.modmask, partes = []
                        if (m & 64) partes.push("SUPER")
                        if (m & 4) partes.push("CTRL")
                        if (m & 8) partes.push("ALT")
                        if (m & 1) partes.push("SHIFT")
                        partes.push(nomesTecla[b.key] || b.key)
                        return { combo: partes.join(" + "), desc: b.description || b.dispatcher }
                    })
                } catch (e) { lanc.atalhos = [] }
            }
        }
    }

    FolderListModel {
        id: modeloPasta
        folder: "file://" + lanc.pasta
        showDirsFirst: true
        showDotAndDotDot: false
        showHidden: lanc.consulta.startsWith(".")
        sortCaseSensitive: false
        onStatusChanged: if (status === FolderListModel.Ready) lanc.lerPasta()
        onCountChanged: lanc.lerPasta()
    }
    function lerPasta() {
        var l = []
        for (var i = 0; i < modeloPasta.count; i++)
            l.push({ nome: modeloPasta.get(i, "fileName"), caminho: modeloPasta.get(i, "filePath"), pasta: modeloPasta.get(i, "fileIsDir") })
        arquivos = l
    }

    IpcHandler {
        target: "lancador"
        function toggle(): void { lanc.aberto ? lanc.fechar() : lanc.abrir("apps") }
        function abrir(aba: string): void { lanc.abrir(aba) }
        function fechar(): void { lanc.fechar() }
    }

    // ── Janela ───────────────────────────────────────────────────────────
    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    PanelWindow {
        visible: lanc.aberto || lanc.saida < 1
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-lancador"
        // Fixo enquanto a janela existe: trocar para None com ela ainda na tela
        // deixava o teclado preso nela (só voltava trocando de workspace)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        onVisibleChanged: if (visible) campo.forceActiveFocus()

        // Fundo escurecido; clique fora fecha
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.35 * (1 - lanc.saida))
            MouseArea { anchors.fill: parent; onClicked: lanc.fechar() }
        }

        Rectangle {
            id: caixa
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.18 + lanc.saida * 20
            width: 700
            height: 560
            radius: 22
            color: Tema.alfa(Tema.fundo, 0.95)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.4)
            opacity: 1 - lanc.saida
            scale: 1 - lanc.saida * 0.04
            MouseArea { anchors.fill: parent } // clique dentro não fecha

            // Busca
            Rectangle {
                id: busca
                x: 18
                y: 18
                width: parent.width - 36
                height: 48
                radius: 24
                color: Tema.alfa(Tema.texto, 0.07)
                border.width: campo.activeFocus ? 1 : 0
                border.color: Tema.alfa(Tema.primaria, 0.6)

                Text {
                    id: lupa
                    x: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(lanc.abas[lanc.aba].icone)
                    color: Tema.primaria
                    font.family: Tema.icones
                    font.pixelSize: 20
                }
                TextField {
                    id: campo
                    anchors.left: lupa.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    background: null
                    padding: 0
                    text: lanc.consulta
                    onTextChanged: lanc.consulta = text
                    placeholderText: lanc.abas[lanc.aba].id === "arquivos"
                        ? lanc.pasta.replace(lanc.home, "~") + "  ·  " + lanc.abas[lanc.aba].dica.toLowerCase()
                        : lanc.abas[lanc.aba].dica
                    placeholderTextColor: Tema.apagado
                    color: Tema.texto
                    selectionColor: Tema.alfa(Tema.primaria, 0.4)
                    font.family: Tema.fonte
                    font.pixelSize: 17

                    Keys.onPressed: function (e) {
                        if (!lanc.aberto) { e.accepted = true; return } // saindo da tela
                        var ctrl = e.modifiers & Qt.ControlModifier
                        var alt = e.modifiers & Qt.AltModifier
                        var shift = e.modifiers & Qt.ShiftModifier
                        var n = lanc.itens.length
                        var mover = function (d) { if (n) lanc.indice = Math.max(0, Math.min(n - 1, lanc.indice + d)) }

                        if (e.key === Qt.Key_Escape) lanc.fechar()
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) lanc.ativar(lanc.itens[lanc.indice], shift)
                        else if (e.key === Qt.Key_Down || ((ctrl || alt) && e.key === Qt.Key_J)) mover(1)
                        else if (e.key === Qt.Key_Up || ((ctrl || alt) && e.key === Qt.Key_K)) mover(-1)
                        else if (e.key === Qt.Key_PageDown || (ctrl && e.key === Qt.Key_D)) mover(8)
                        else if (e.key === Qt.Key_PageUp || (ctrl && e.key === Qt.Key_U)) mover(-8)
                        else if (alt && e.key === Qt.Key_G) lanc.indice = shift ? Math.max(0, n - 1) : 0
                        else if (e.key === Qt.Key_Backtab || (alt && e.key === Qt.Key_H)) lanc.trocarAba(-1)
                        else if (e.key === Qt.Key_Tab || (alt && e.key === Qt.Key_L)) lanc.trocarAba(1)
                        else if (ctrl && e.key >= Qt.Key_1 && e.key < Qt.Key_1 + lanc.abas.length) lanc.irParaAba(e.key - Qt.Key_1)
                        else if (e.key === Qt.Key_Backspace && campo.text === "" && lanc.abas[lanc.aba].id === "arquivos") lanc.subirPasta()
                        else return
                        e.accepted = true
                    }
                }
            }

            // Abas
            Row {
                id: linhaAbas
                x: 18
                anchors.top: busca.bottom
                anchors.topMargin: 12
                spacing: 6
                Repeater {
                    model: lanc.abas
                    Rectangle {
                        id: pilulaAba
                        required property var modelData
                        required property int index
                        readonly property bool ativa: index === lanc.aba
                        height: 32
                        width: rotuloAba.implicitWidth + 30
                        radius: 16
                        color: ativa ? Tema.primaria : areaAba.containsMouse ? Tema.alfa(Tema.texto, 0.1) : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                        Text {
                            id: rotuloAba
                            anchors.centerIn: parent
                            text: String.fromCodePoint(pilulaAba.modelData.icone) + "  " + pilulaAba.modelData.nome
                            color: pilulaAba.ativa ? Tema.fundo : Tema.texto
                            font.family: Tema.fonte
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            id: areaAba
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { lanc.irParaAba(pilulaAba.index); campo.forceActiveFocus() }
                        }
                    }
                }
            }

            // Lista
            ListView {
                id: lista
                anchors.top: linhaAbas.bottom
                anchors.topMargin: 12
                anchors.bottom: rodape.top
                anchors.bottomMargin: 8
                x: 12
                width: parent.width - 24
                clip: true
                spacing: 2
                model: lanc.itens
                currentIndex: lanc.indice
                highlightMoveDuration: 90
                highlightFollowsCurrentItem: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                highlight: Rectangle {
                    radius: 14
                    color: Tema.alfa(Tema.primaria, 0.18)
                    Rectangle {
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: parent.height - 18
                        radius: 2
                        color: Tema.primaria
                    }
                }

                delegate: Item {
                    id: linha
                    required property var modelData
                    required property int index
                    width: lista.width
                    height: 54

                    Item {
                        id: caixaIcone
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32
                        height: 32
                        Image {
                            id: imgIcone
                            anchors.fill: parent
                            source: linha.modelData.icone || ""
                            sourceSize: Qt.size(64, 64)
                            fillMode: Image.PreserveAspectFit
                            visible: status === Image.Ready
                            asynchronous: true
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: imgIcone.status !== Image.Ready
                            text: String.fromCodePoint(linha.modelData.glifo || 0xF0214)
                            color: Tema.primaria
                            font.family: Tema.icones
                            font.pixelSize: 22
                        }
                    }

                    Column {
                        anchors.left: caixaIcone.right
                        anchors.leftMargin: 14
                        anchors.right: teclas.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            width: parent.width
                            elide: Text.ElideRight
                            text: linha.modelData.nome
                            color: Tema.texto
                            font.family: Tema.fonte
                            font.pixelSize: 15
                            font.weight: linha.index === lanc.indice ? Font.Bold : Font.DemiBold
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            elide: Text.ElideRight
                            text: linha.modelData.desc || ""
                            color: Tema.apagado
                            font.family: Tema.fonte
                            font.pixelSize: 12
                        }
                    }

                    // Atalhos: as teclas em pílulas à direita
                    Row {
                        id: teclas
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Repeater {
                            model: linha.modelData.combo ? linha.modelData.combo.split(" + ") : []
                            Rectangle {
                                required property string modelData
                                height: 24
                                width: Math.max(24, rotuloTecla.implicitWidth + 14)
                                radius: 6
                                color: Tema.alfa(Tema.texto, 0.08)
                                border.width: 1
                                border.color: Tema.alfa(Tema.primaria, 0.35)
                                Text {
                                    id: rotuloTecla
                                    anchors.centerIn: parent
                                    text: parent.modelData
                                    color: Tema.primaria
                                    font.family: Tema.fonte
                                    font.pixelSize: 11
                                    font.weight: Font.Bold
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // Só o movimento seleciona: ao abrir com o mouse parado em cima
                        // de um item, a seleção continua no primeiro
                        onPositionChanged: function (m) {
                            var g = mapToGlobal(m.x, m.y)
                            var u = lanc.ultimoMouse
                            lanc.ultimoMouse = g
                            // a lista muda embaixo do cursor parado: só vale se o mouse andou
                            if (u && (Math.abs(u.x - g.x) > 1 || Math.abs(u.y - g.y) > 1))
                                lanc.indice = linha.index
                        }
                        onClicked: function (m) { lanc.ativar(linha.modelData, m.modifiers & Qt.ShiftModifier) }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: lista.count === 0
                    text: "Nada encontrado"
                    color: Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 14
                }
            }

            // Dicas
            Text {
                id: rodape
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 14
                anchors.horizontalCenter: parent.horizontalCenter
                text: {
                    var id = lanc.abas[lanc.aba].id
                    var extra = id === "comandos" ? "   ·   Shift+Enter  no terminal"
                        : id === "arquivos" ? "   ·   ⌫  pasta acima   ·   .  arquivos ocultos" : ""
                    return "↑↓  mover   ·   Tab  aba   ·   Enter  abrir" + extra + "   ·   Esc  fechar"
                }
                color: Tema.apagado
                font.family: Tema.fonte
                font.pixelSize: 11
            }
        }
    }
}
