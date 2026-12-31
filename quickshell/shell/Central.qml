// Menu central (SUPER + Espaço ou botão ao lado da janela aberta, na barra): tudo
// da barra num lugar só, em blocos de tamanhos diferentes. Cada bloco mostra um
// resumo (dá para mexer com o mouse); Enter (ou clique) levanta o bloco: ele cresce
// dentro do menu com o widget completo e recebe o teclado, e os outros ficam
// pequenos ao lado, visíveis e clicáveis.
//   h/j/k/l ou setas  escolher o bloco     Enter/Espaço  levantar     1-9  levantar direto
//   q  volta do bloco levantado            Esc ou clique fora  fecha
// Os widgets são os mesmos dos painéis da barra (WifiConteudo.qml, …).
//   quickshell -c shell ipc call central toggle | abrir | fechar | abrirEm wifi
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Services.Mpris

Scope {
    id: central

    // Vindos do shell.qml: o servidor de notificações e o menu de energia
    required property var notificacoes
    required property var energia

    property bool aberto: false
    property int sel: 0
    property date agora: new Date() // relógio em cima do menu
    property int levantado: -1 // índice do bloco levantado; -1 = só a grade

    // Grade de 4 colunas × 4 linhas; larg = largura do bloco levantado
    readonly property var blocos: [
        { id: "musica",       nome: "Música",        icone: 0xf075a, c: 0, r: 0, cs: 2, rs: 1, larg: 470 },
        { id: "calendario",   nome: "Calendário",    icone: 0xf00ed, c: 2, r: 0, cs: 1, rs: 2, larg: 760 },
        { id: "notificacoes", nome: "Notificações",  icone: 0xf009a, c: 3, r: 0, cs: 1, rs: 2, larg: 440 },
        { id: "wifi",         nome: "Wi-Fi",         icone: 0xf05a9, c: 0, r: 1, cs: 1, rs: 1, larg: 420 },
        { id: "bluetooth",    nome: "Bluetooth",     icone: 0xf00af, c: 1, r: 1, cs: 1, rs: 1, larg: 420 },
        { id: "volume",       nome: "Volume",        icone: 0xf057e, c: 0, r: 2, cs: 1, rs: 1, larg: 380 },
        { id: "sistema",      nome: "Sistema",       icone: 0xf0ee0, c: 1, r: 2, cs: 1, rs: 1, larg: 420 },
        { id: "areas",        nome: "Áreas",         icone: 0xf0570, c: 2, r: 2, cs: 1, rs: 1, larg: 760 },
        { id: "energia",      nome: "Energia",       icone: 0xf0425, c: 3, r: 2, cs: 1, rs: 1, larg: 380 },
        { id: "apps",         nome: "Apps",          icone: 0xf003b, c: 0, r: 3, cs: 1, rs: 1, larg: 660 },
        { id: "lancador",     nome: "Lançador",      icone: 0xf0349, c: 1, r: 3, cs: 1, rs: 1, larg: 700 },
        { id: "temas",        nome: "Tema",          icone: 0xf03d8, c: 2, r: 3, cs: 1, rs: 1, larg: 900 },
        { id: "wallpapers",   nome: "Wallpaper",     icone: 0xf02e9, c: 3, r: 3, cs: 1, rs: 1, larg: 760 }
    ]

    function abrir() { levantado = -1; aberto = true; lerWifi(); lerResumos() }
    function fechar() { aberto = false }
    onAbertoChanged: aberto ? Paineis.abriu("qs-menu") : Paineis.fechou("qs-menu")
    Connections {
        target: Paineis
        function onAbertoChanged() { if (central.aberto && Paineis.aberto !== "qs-menu") central.fechar() }
    }
    function abrirEm(id) {
        var i = blocos.findIndex(function (b) { return b.id === id })
        if (i < 0) i = 0
        abrir()
        sel = i
        levantado = i
    }
    // O lançador levanta na aba pedida (pelo resumo) ou em Apps
    function levantar(i, aba) {
        if (blocos[i].id === "lancador" && levantado !== i) abaLancador = aba || "apps"
        sel = i; levantado = i
    }
    function voltar() { levantado = -1 }

    // ── Posições ─────────────────────────────────────────────────────────
    readonly property int pad: 16
    readonly property int gap: 12
    property real largura: 1120
    property real altura: 640

    function retangulo(i, lev) {
        var b = blocos[i]
        if (lev < 0) {
            var cw = (largura - 2 * pad - 3 * gap) / 4, ch = (altura - 2 * pad - 3 * gap) / 4
            return { x: pad + b.c * (cw + gap), y: pad + b.r * (ch + gap),
                     w: b.cs * cw + (b.cs - 1) * gap, h: b.rs * ch + (b.rs - 1) * gap }
        }
        var lw = Math.min(blocos[lev].larg, largura - 2 * pad - 2 * gap - 2 * 150)
        if (i === lev) return { x: pad, y: pad, w: lw, h: altura - 2 * pad }
        // Os outros, pequenos, numa grade à direita (na mesma ordem)
        var k = i < lev ? i : i - 1
        var x0 = pad + lw + gap, rw = largura - x0 - pad
        var cols = Math.max(1, Math.min(4, Math.floor((rw + gap) / (150 + gap))))
        var rows = Math.ceil((blocos.length - 1) / cols)
        var mw = (rw - (cols - 1) * gap) / cols
        var mh = (altura - 2 * pad - (rows - 1) * gap) / rows
        return { x: x0 + (k % cols) * (mw + gap), y: pad + Math.floor(k / cols) * (mh + gap), w: mw, h: mh }
    }

    // Bloco mais perto na direção (dx, dy)
    function andar(dx, dy) {
        var a = retangulo(sel, levantado), ax = a.x + a.w / 2, ay = a.y + a.h / 2
        var melhor = -1, menor = 1e9
        for (var i = 0; i < blocos.length; i++) {
            if (i === sel) continue
            var b = retangulo(i, levantado), bx = b.x + b.w / 2, by = b.y + b.h / 2
            var frente = dx !== 0 ? (bx - ax) * dx : (by - ay) * dy
            if (frente <= 1) continue
            var lado = dx !== 0 ? Math.abs(by - ay) : Math.abs(bx - ax)
            var d = frente + lado * 2
            if (d < menor) { menor = d; melhor = i }
        }
        if (melhor >= 0) sel = melhor
    }

    // ── Dados dos resumos (só com o menu aberto) ─────────────────────────
    readonly property string scriptWifi: Quickshell.shellDir.toString().replace("file://", "") + "/scripts/wifi"
    property var wifi: ({ radio: true, conectada: null, redes: [] })
    function lerWifi() { if (!procWifi.running) procWifi.running = true }
    Process {
        id: procWifi
        command: [central.scriptWifi, "estado"]
        stdout: StdioCollector { onStreamFinished: { try { central.wifi = JSON.parse(text) } catch (e) { } } }
    }
    Timer { running: central.aberto; interval: 5000; repeat: true; onTriggered: central.lerWifi() }

    // Apps mais usados (contagens do lançador), tema e wallpaper atuais
    readonly property string home: Quickshell.env("HOME")
    property var usos: ({})
    property var temaAtual: null
    property string wallAtual: ""
    readonly property var appsTopo: {
        var u = usos
        return DesktopEntries.applications.values.filter(function (e) { return !e.noDisplay && (u[e.id] || 0) > 0 })
            .sort(function (a, b) { return (u[b.id] || 0) - (u[a.id] || 0) }).slice(0, 8)
    }
    function lerResumos() { procUsos.running = true; procTema.running = true; procWall.running = true }
    Process {
        id: procUsos
        command: ["cat", central.home + "/.local/state/quickshell/lancador.json"]
        stdout: StdioCollector { onStreamFinished: { try { central.usos = JSON.parse(text) } catch (e) { } } }
    }
    Process {
        id: procTema
        command: [Quickshell.shellDir.toString().replace("file://", "") + "/scripts/temas"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { central.temaAtual = JSON.parse(text).filter(function (t) { return t.atual })[0] || null } catch (e) { }
            }
        }
    }
    Process {
        id: procWall
        command: ["sh", "-c", "awww query 2>/dev/null | sed -n 's/.*image: //p' | head -1"]
        stdout: StdioCollector { onStreamFinished: central.wallAtual = text.trim() }
    }
    function iconeApp(nome) {
        if (!nome) return Quickshell.iconPath("application-x-executable", true)
        if (nome.startsWith("/")) return "file://" + nome
        return Quickshell.iconPath(nome, true) || Quickshell.iconPath("application-x-executable", true)
    }

    readonly property var players: Mpris.players.values
    readonly property var player: {
        if (players.length === 0) return null
        for (var i = 0; i < players.length; i++) if (players[i].isPlaying) return players[i]
        return players[0]
    }
    Timer {
        running: central.aberto && central.player !== null && central.player.isPlaying
        interval: 1000; repeat: true
        onTriggered: central.player.positionChanged()
    }

    readonly property var adaptador: Bluetooth.defaultAdapter
    readonly property bool btLigado: adaptador !== null && adaptador.enabled
    readonly property var btConectados: Bluetooth.devices.values.filter(function (d) { return d.connected })

    Recursos { id: rec; ativo: central.aberto }

    IpcHandler {
        target: "central"
        function toggle(): void { central.aberto ? central.fechar() : central.abrir() }
        function abrir(): void { central.abrir() }
        function fechar(): void { central.fechar() }
        function abrirEm(id: string): void { central.abrirEm(id) }
    }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    PanelWindow {
        id: janela
        visible: central.aberto || central.saida < 1
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: 0 // fica abaixo da barra (ela continua clicável)
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-menu"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        // Clique fora do menu fecha
        MouseArea {
            anchors.fill: parent
            onClicked: central.fechar()
        }

        // Volume e brilho para o resumo (o mesmo do painel, sem aparecer)
        VolumeConteudo { id: vol; visible: false; focus: false; ativo: central.aberto }

        Rectangle {
            id: menu
            width: central.largura
            height: central.altura
            anchors.horizontalCenter: parent.horizontalCenter
            // relógio em cima (48) + menu + dicas embaixo (36), tudo centrado
            y: Math.max(48, (parent.height - (48 + height + 36)) / 2 + 48) - central.saida * 24
            opacity: 1 - central.saida
            radius: 24
            color: Tema.alfa(Tema.fundo, 0.6) // meio transparente, com blur atrás (hypr/conf/rules.lua)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)
            Component.onCompleted: {
                central.largura = Qt.binding(function () { return Math.min(1120, janela.width - 48) })
                central.altura = Qt.binding(function () { return Math.min(720, janela.height - 96) })
            }

            // Clique no fundo do menu: volta para a grade
            MouseArea {
                anchors.fill: parent
                onClicked: central.voltar()
            }

            FocusScope {
                id: escopo
                anchors.fill: parent
                focus: central.aberto

                Keys.onPressed: function (e) {
                    if (!central.aberto) { e.accepted = true; return } // saindo da tela
                    var k = e.key
                    if (k === Qt.Key_Escape) central.fechar()
                    else if (central.levantado >= 0) {
                        // O widget levantado não usou a tecla
                        if (k === Qt.Key_Q) central.voltar()
                        else return
                    }
                    else if (k === Qt.Key_Q) central.fechar()
                    else if (k === Qt.Key_H || k === Qt.Key_Left) central.andar(-1, 0)
                    else if (k === Qt.Key_L || k === Qt.Key_Right) central.andar(1, 0)
                    else if (k === Qt.Key_K || k === Qt.Key_Up) central.andar(0, -1)
                    else if (k === Qt.Key_J || k === Qt.Key_Down) central.andar(0, 1)
                    else if (k === Qt.Key_Tab) central.sel = (central.sel + 1) % central.blocos.length
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) central.levantar(central.sel)
                    else if (k >= Qt.Key_1 && k <= Qt.Key_9) central.levantar(k - Qt.Key_1)
                    else return
                    e.accepted = true
                }

                Repeater {
                    model: central.blocos.length
                    FocusScope {
                        id: bloco
                        required property int index
                        readonly property var b: central.blocos[index]
                        readonly property bool alto: central.levantado === index
                        readonly property bool escolhido: central.sel === index
                        readonly property var r: central.retangulo(index, central.levantado)
                        x: r.x; y: r.y; width: r.w; height: r.h
                        z: alto ? 2 : 1
                        focus: alto
                        Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                        // Sombra do bloco levantado
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -6
                            radius: 24
                            color: Tema.alfa(Tema.primaria, 0.08)
                            visible: bloco.alto
                        }
                        Rectangle {
                            id: fundoBloco
                            anchors.fill: parent
                            radius: 18
                            color: bloco.alto ? Tema.alfa(Tema.fundo, 0.82) : toqueBloco.containsMouse ? Tema.alfa(Tema.superficie, 0.85) : Tema.alfa(Tema.superficie, 0.55)
                            border.width: bloco.alto || bloco.escolhido ? 1.5 : 1
                            border.color: bloco.alto ? Tema.alfa(Tema.primaria, 0.7)
                                : bloco.escolhido ? Tema.alfa(Tema.primaria, 0.6) : Tema.alfa(Tema.borda, 0.9)
                            clip: true

                            // Bloco inteiro: levanta (os botões do resumo ficam por cima)
                            MouseArea {
                                id: toqueBloco
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: bloco.alto ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: if (!bloco.alto) central.levantar(bloco.index)
                            }

                            // Resumo
                            Item {
                                id: resumo
                                anchors.fill: parent
                                anchors.margins: 14
                                visible: opacity > 0
                                opacity: bloco.alto ? 0 : 1
                                Behavior on opacity { NumberAnimation { duration: 150 } }

                                Row {
                                    id: titulo
                                    spacing: 7
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: String.fromCodePoint(bloco.b.icone)
                                        color: bloco.escolhido ? Tema.primaria : Tema.apagado
                                        font.family: Tema.icones
                                        font.pixelSize: 13
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: bloco.b.nome.toUpperCase()
                                        color: bloco.escolhido ? Tema.texto : Tema.apagado
                                        font.family: Tema.fonte
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        font.letterSpacing: 1
                                    }
                                }
                                Loader {
                                    anchors.top: titulo.bottom
                                    anchors.topMargin: 8
                                    width: parent.width
                                    height: parent.height - titulo.height - 8
                                    // Pequeno demais (ao lado do levantado): só o título
                                    active: !bloco.alto && height >= 28
                                    clip: true
                                    sourceComponent: {
                                        switch (bloco.b.id) {
                                        case "musica": return miniMusica
                                        case "calendario": return miniCalendario
                                        case "notificacoes": return miniNotificacoes
                                        case "wifi": return miniWifi
                                        case "bluetooth": return miniBluetooth
                                        case "volume": return miniVolume
                                        case "sistema": return miniSistema
                                        case "areas": return miniAreas
                                        case "energia": return miniEnergia
                                        case "apps": return miniApps
                                        case "temas": return miniTemas
                                        case "wallpapers": return miniWallpapers
                                        case "lancador": return miniLancador
                                        }
                                        return null
                                    }
                                }
                            }

                            // Widget completo (só no bloco levantado)
                            Loader {
                                id: completo
                                anchors.fill: parent
                                anchors.margins: ["calendario", "temas", "lancador"].indexOf(bloco.b.id) >= 0 ? 0 : 18
                                active: bloco.alto
                                focus: true
                                opacity: bloco.alto ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 200 } }
                                sourceComponent: {
                                    switch (bloco.b.id) {
                                    case "musica": return cMusica
                                    case "calendario": return cCalendario
                                    case "notificacoes": return cNotificacoes
                                    case "wifi": return cWifi
                                    case "bluetooth": return cBluetooth
                                    case "volume": return cVolume
                                    case "sistema": return cSistema
                                    case "areas": return cAreas
                                    case "energia": return cEnergia
                                    case "apps": return cApps
                                    case "temas": return cTemas
                                    case "wallpapers": return cWallpapers
                                    case "lancador": return cLancador
                                    }
                                    return null
                                }
                            }
                        }
                    }
                }
            }
        }

        // Relógio em cima do menu: fica à vista com qualquer bloco levantado
        Timer {
            interval: 1000; repeat: true; triggeredOnStart: true
            running: central.aberto
            onTriggered: central.agora = new Date()
        }
        Rectangle {
            id: relogio
            anchors.horizontalCenter: parent.horizontalCenter
            y: menu.y - height - 8
            width: linhaRelogio.implicitWidth + 36
            height: 40
            radius: 20
            opacity: menu.opacity
            color: Tema.alfa(Tema.fundo, 0.75)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.3)
            Row {
                id: linhaRelogio
                anchors.centerIn: parent
                spacing: 12
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        anchors.baseline: segundos.baseline
                        text: Qt.formatTime(central.agora, "HH:mm")
                        color: Tema.texto
                        font.family: Tema.fonte; font.pixelSize: 22; font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                    }
                    Text {
                        id: segundos
                        text: Qt.formatTime(central.agora, ":ss")
                        color: Tema.primaria
                        font.family: Tema.fonte; font.pixelSize: 22; font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                    }
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1; height: 18
                    color: Tema.alfa(Tema.texto, 0.2)
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Qt.locale("pt_BR").toString(central.agora, "dddd, d 'de' MMMM")
                    color: Tema.apagado
                    font.family: Tema.fonte; font.pixelSize: 13
                }
            }
        }

        // Dicas embaixo do menu
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: menu.y + menu.height + 10
            width: dicas.implicitWidth + 28
            height: 26
            radius: 13
            opacity: menu.opacity
            color: Tema.alfa(Tema.fundo, 0.75)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.25)
            Text {
                id: dicas
                anchors.centerIn: parent
                text: central.levantado < 0
                    ? "hjkl escolher · Enter levantar · 1-9 direto · Esc fechar"
                    : "q voltar para os blocos · clique em outro bloco para trocar · Esc fechar"
                color: Tema.alfa(Tema.texto, 0.75)
                font.family: Tema.fonte
                font.pixelSize: 11
            }
        }
    }

    // ── Widgets completos ────────────────────────────────────────────────
    Component { id: cMusica; MusicaConteudo { ativo: true } }
    Component { id: cCalendario; CalendarioConteudo { ativo: true; onAbriuLink: central.fechar() } }
    Component { id: cNotificacoes; NotificacoesConteudo { nt: central.notificacoes; botaoFechar: false } }
    Component { id: cWifi; WifiConteudo { ativo: true } }
    Component { id: cBluetooth; BluetoothConteudo { ativo: true } }
    Component { id: cVolume; VolumeConteudo { ativo: true } }
    Component { id: cSistema; SistemaConteudo { ativo: true; onAbriuBtop: central.fechar() } }
    Component { id: cAreas; AreasConteudo { ativo: true; onFoi: central.fechar() } }
    Component { id: cApps; AppsConteudo { ativo: true; onAbriu: central.fechar() } }
    // O texto vai sempre para a busca (como no rofi): para voltar, clique em outro bloco
    property string abaLancador: "apps"
    Component { id: cLancador; LancadorConteudo { abaInicial: central.abaLancador; ativo: true; onPediuFechar: central.fechar() } }
    // Aplicar um tema regera o Tema.qml e recarrega o shell: o menu volta aberto
    // no bloco do tema (como no wallpaper, que não fecha)
    Component { id: cTemas; TemasConteudo { ativo: true; onAplicou: { guardado.voltar = true; guardado.sel = central.sel } } }
    PersistentProperties {
        id: guardado
        reloadableId: "central"
        property bool voltar: false
        property int sel: 0
        onLoaded: if (voltar) {
            voltar = false
            central.abrir()
            central.sel = sel
            central.levantado = sel
        }
    }
    Component { id: cWallpapers; WallpapersConteudo { ativo: true; onAtivoChanged: if (!ativo) central.lerResumos() } }
    Component {
        id: cEnergia
        Item {
            id: en
            focus: true
            property int sel: 0
            // Não perturbe + as opções do menu de energia
            readonly property var itens: [{ nome: "Não perturbe", icone: central.notificacoes.naoPerturbe ? 0xf009b : 0xf009a }]
                .concat(central.energia.opcoes)
            function acionar(i) {
                if (i === 0) { central.notificacoes.naoPerturbe = !central.notificacoes.naoPerturbe; return }
                central.fechar()
                central.energia.executar(i - 1)
            }
            Keys.onPressed: function (e) {
                if (e.key === Qt.Key_J || e.key === Qt.Key_Down) sel = Math.min(itens.length - 1, sel + 1)
                else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) sel = Math.max(0, sel - 1)
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) acionar(sel)
                else return
                e.accepted = true
            }
            Column {
                width: parent.width
                spacing: 6
                Text { text: "Energia"; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 17; font.weight: Font.Bold; bottomPadding: 6 }
                Repeater {
                    model: en.itens
                    Rectangle {
                        id: op
                        required property var modelData
                        required property int index
                        readonly property bool ligado: index === 0 && central.notificacoes.naoPerturbe
                        width: parent.width
                        height: 46
                        radius: 12
                        color: index === en.sel ? Tema.alfa(Tema.primaria, 0.16) : toqueOp.containsMouse ? Tema.alfa(Tema.texto, 0.06) : "transparent"
                        border.width: index === en.sel ? 1 : 0
                        border.color: Tema.alfa(Tema.primaria, 0.5)
                        Text {
                            id: icOp
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: String.fromCodePoint(op.modelData.icone)
                            color: op.ligado || op.index === en.sel ? Tema.primaria : Tema.texto
                            font.family: Tema.icones
                            font.pixelSize: 18
                        }
                        Text {
                            anchors.left: icOp.right
                            anchors.leftMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            text: op.modelData.nome + (op.index === 0 ? (op.ligado ? " · ligado" : " · desligado") : "")
                            color: Tema.texto
                            font.family: Tema.fonte
                            font.pixelSize: 13
                        }
                        MouseArea {
                            id: toqueOp
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { en.sel = op.index; en.acionar(op.index) }
                        }
                    }
                }
                Text {
                    topPadding: 6
                    text: "j/k escolher · Enter fazer"
                    color: Tema.alfa(Tema.apagado, 0.8)
                    font.family: Tema.fonte
                    font.pixelSize: 10
                }
            }
        }
    }

    // ── Resumos ──────────────────────────────────────────────────────────
    Component {
        id: miniMusica
        Item {
            readonly property var p: central.player
            Text {
                visible: parent.p === null
                anchors.centerIn: parent
                text: "Nada tocando agora"
                color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 13
            }
            Row {
                visible: parent.p !== null
                anchors.fill: parent
                spacing: 14
                Rectangle {
                    id: capaMini
                    visible: parent.height >= 80 && parent.width - parent.height >= 150
                    height: parent.height
                    width: height
                    radius: 12
                    color: Tema.alfa(Tema.primaria, 0.15)
                    clip: true
                    Image {
                        id: imgMini
                        anchors.fill: parent
                        source: central.player ? central.player.trackArtUrl : ""
                        sourceSize: Qt.size(256, 256)
                        fillMode: Image.PreserveAspectCrop
                        visible: status === Image.Ready
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: imgMini.status !== Image.Ready
                        text: String.fromCodePoint(0xf0386)
                        color: Tema.primaria; font.family: Tema.icones; font.pixelSize: 34
                    }
                }
                Column {
                    width: parent.width - (capaMini.visible ? capaMini.width + 14 : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Text {
                        width: parent.width
                        text: central.player ? (central.player.trackTitle || "Sem título") : ""
                        color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 14; font.weight: Font.Bold
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: central.player ? (central.player.trackArtist || central.player.identity) : ""
                        color: Tema.secundaria; font.family: Tema.fonte; font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        visible: central.player !== null && central.player.lengthSupported && central.player.length > 0
                        width: parent.width; height: 4; radius: 2
                        color: Tema.alfa(Tema.texto, 0.1)
                        Rectangle {
                            height: parent.height; radius: 2
                            width: central.player && central.player.length > 0 ? parent.width * Math.min(1, central.player.position / central.player.length) : 0
                            color: Tema.primaria
                        }
                    }
                    Row {
                        spacing: 8
                        topPadding: 4
                        BotaoMini { icone: 0xf04ae; onClicked: if (central.player) central.player.previous() }
                        BotaoMini {
                            icone: central.player && central.player.isPlaying ? 0xf03e4 : 0xf040a
                            cheio: true
                            onClicked: if (central.player) central.player.togglePlaying()
                        }
                        BotaoMini { icone: 0xf04ad; onClicked: if (central.player) central.player.next() }
                    }
                }
            }
        }
    }

    Component {
        id: miniCalendario
        Item {
            id: mc
            readonly property date hoje: new Date()
            Column {
                width: parent.width
                spacing: 2
                Text {
                    text: mc.hoje.toLocaleDateString(Qt.locale("pt_BR"), "dddd")
                    color: Tema.primaria; font.family: Tema.fonte; font.pixelSize: 13; font.weight: Font.Bold
                    font.capitalization: Font.Capitalize
                }
                Text {
                    text: mc.hoje.getDate()
                    color: Tema.texto; font.family: Tema.fonte; font.pixelSize: mc.height > 200 ? 46 : 30; font.weight: Font.Bold
                }
                Text {
                    text: mc.hoje.toLocaleDateString(Qt.locale("pt_BR"), "MMMM yyyy")
                    color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 12
                    font.capitalization: Font.Capitalize
                    bottomPadding: 10
                }
                // Mês pequeno (quando cabe)
                Grid {
                    visible: mc.height > 260
                    columns: 7
                    Repeater {
                        model: 42
                        Text {
                            required property int index
                            readonly property date dia: {
                                var p = new Date(mc.hoje.getFullYear(), mc.hoje.getMonth(), 1)
                                return new Date(p.getFullYear(), p.getMonth(), 1 - p.getDay() + index)
                            }
                            readonly property bool ehHoje: dia.toDateString() === mc.hoje.toDateString()
                            width: mc.width / 7
                            height: 22
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: dia.getDate()
                            color: ehHoje ? Tema.primaria : dia.getMonth() === mc.hoje.getMonth() ? Tema.texto : Tema.alfa(Tema.apagado, 0.5)
                            font.family: Tema.fonte
                            font.pixelSize: 11
                            font.weight: ehHoje ? Font.Black : Font.Normal
                        }
                    }
                }
            }
        }
    }

    Component {
        id: miniNotificacoes
        Item {
            id: mn
            readonly property var lista: central.notificacoes.lista
            Column {
                width: parent.width
                spacing: 6
                Row {
                    spacing: 8
                    Text {
                        text: mn.lista.length
                        color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 30; font.weight: Font.Bold
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Text { text: mn.lista.length === 1 ? "notificação" : "notificações"; color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 12 }
                        Text {
                            visible: central.notificacoes.naoPerturbe
                            text: "não perturbe ligado"
                            color: Tema.primaria; font.family: Tema.fonte; font.pixelSize: 10
                        }
                    }
                }
                Repeater {
                    model: mn.lista.slice(0, Math.max(0, Math.floor((mn.height - 50) / 52)))
                    Rectangle {
                        required property var modelData
                        width: mn.width
                        height: 46
                        radius: 10
                        color: Tema.alfa(Tema.texto, 0.05)
                        Column {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 20
                            Text {
                                width: parent.width
                                text: modelData.summary || modelData.appName
                                color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 12; font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                            Text {
                                width: parent.width
                                text: (modelData.appName || "") + (modelData.body ? " · " + modelData.body.replace(/<[^>]*>/g, "") : "")
                                color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 10
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }
                    }
                }
                Text {
                    visible: mn.lista.length === 0
                    text: "Nada por aqui"
                    color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 12
                }
            }
        }
    }

    Component {
        id: miniWifi
        Item {
            readonly property var c: central.wifi.conectada
            Column {
                anchors.bottom: parent.bottom
                width: parent.width
                spacing: 3
                Text {
                    text: String.fromCodePoint(!central.wifi.radio ? 0xf05aa : parent.parent.c ? 0xf0928 : 0xf092f)
                    color: central.wifi.radio ? Tema.primaria : Tema.apagado
                    font.family: Tema.icones; font.pixelSize: 26
                }
                Text {
                    width: parent.width
                    text: !central.wifi.radio ? "Desligado" : parent.parent.c ? parent.parent.c.ssid : "Desconectado"
                    color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 13; font.weight: Font.Bold
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    visible: parent.parent.c !== null && parent.parent.c !== undefined
                    text: parent.parent.c ? parent.parent.c.sinal + "% · " + parent.parent.c.banda : ""
                    color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }
            Chave {
                id: chaveWifi
                anchors.right: parent.right
                anchors.top: parent.top
                ligada: central.wifi.radio
                onClicked: {
                    Quickshell.execDetached([central.scriptWifi, "radio", central.wifi.radio ? "off" : "on"])
                    central.wifi = Object.assign({}, central.wifi, { radio: !central.wifi.radio })
                    atrasoWifi.restart()
                }
            }
            Timer { id: atrasoWifi; interval: 1500; onTriggered: central.lerWifi() }
        }
    }

    Component {
        id: miniBluetooth
        Item {
            Column {
                anchors.bottom: parent.bottom
                width: parent.width
                spacing: 3
                Text {
                    text: String.fromCodePoint(!central.btLigado ? 0xf00b2 : central.btConectados.length > 0 ? 0xf00b1 : 0xf00af)
                    color: central.btLigado ? Tema.primaria : Tema.apagado
                    font.family: Tema.icones; font.pixelSize: 26
                }
                Text {
                    width: parent.width
                    text: !central.btLigado ? "Desligado"
                        : central.btConectados.length === 0 ? "Nada conectado"
                        : central.btConectados.length === 1 ? "1 conectado" : central.btConectados.length + " conectados"
                    color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 13; font.weight: Font.Bold
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    visible: text !== ""
                    text: central.btConectados.map(function (d) {
                        return d.name + (d.batteryAvailable ? " " + Math.round(d.battery * 100) + "%" : "")
                    }).join(", ")
                    color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }
            Chave {
                id: chaveBt
                anchors.right: parent.right
                anchors.top: parent.top
                ligada: central.btLigado
                onClicked: if (central.adaptador) central.adaptador.enabled = !central.adaptador.enabled
            }
        }
    }

    Component {
        id: miniVolume
        Item {
            id: mv
            Row {
                anchors.centerIn: parent
                spacing: Math.max(10, (mv.width - 3 * 40) / 4)
                Repeater {
                    model: 3
                    Column {
                        id: barraMini
                        required property int index
                        spacing: 4
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 16
                            height: Math.max(30, mv.height - 50)
                            radius: 8
                            color: Tema.alfa(Tema.texto, 0.08)
                            clip: true
                            opacity: vol.existe(barraMini.index) ? 1 : 0.4
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: parent.height * Math.min(1, vol.valor(barraMini.index))
                                radius: 8
                                color: vol.mudo(barraMini.index) ? Tema.alfa(Tema.apagado, 0.5)
                                    : barraMini.index === 2 ? Tema.aviso : barraMini.index === 1 ? Tema.terciaria : Tema.primaria
                            }
                            MouseArea {
                                anchors.fill: parent
                                onWheel: function (ev) { vol.somar(barraMini.index, ev.angleDelta.y > 0 ? 0.05 : -0.05) }
                                onPressed: function (ev) { vol.definir(barraMini.index, 1 - ev.y / height) }
                                onPositionChanged: function (ev) { if (pressed) vol.definir(barraMini.index, 1 - ev.y / height) }
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: String.fromCodePoint(vol.icone(barraMini.index))
                            color: vol.mudo(barraMini.index) ? Tema.critico : Tema.texto
                            font.family: Tema.icones; font.pixelSize: 15
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: barraMini.index !== 2 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: vol.alternarMudo(barraMini.index)
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: vol.existe(barraMini.index) ? Math.round(vol.valor(barraMini.index) * 100) + "%" : "—"
                            color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 10
                        }
                    }
                }
            }
        }
    }

    Component {
        id: miniSistema
        Column {
            id: ms
            spacing: Math.max(6, (height - 3 * 26) / 3)
            Repeater {
                model: [
                    { nome: "Bateria", v: rec.bateria, cor: rec.bateria <= 20 && !rec.carregando ? Tema.aviso : Tema.secundaria, ok: rec.temBateria },
                    { nome: "Memória", v: rec.mem, cor: Tema.terciaria, ok: true },
                    { nome: "CPU", v: rec.cpu, cor: Tema.primaria, ok: true }
                ]
                Column {
                    required property var modelData
                    visible: modelData.ok
                    width: ms.width
                    spacing: 4
                    Item {
                        width: parent.width
                        height: 14
                        Text { text: modelData.nome; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 11; font.weight: Font.DemiBold }
                        Text { anchors.right: parent.right; text: Math.round(modelData.v) + "%"; color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11 }
                    }
                    Rectangle {
                        width: parent.width; height: 5; radius: 3
                        color: Tema.alfa(Tema.texto, 0.08)
                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, modelData.v / 100)); height: parent.height; radius: 3
                            color: modelData.cor
                            Behavior on width { NumberAnimation { duration: 400 } }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: miniAreas
        Item {
            id: ma
            readonly property var areas: Hyprland.workspaces.values
                .filter(function (w) { return w.id > 0 })
                .sort(function (a, b) { return a.id - b.id })
            Flow {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                spacing: 8
                Repeater {
                    model: ma.areas
                    Rectangle {
                        required property var modelData
                        width: 44; height: 44; radius: 12
                        color: modelData.focused ? Tema.primaria : Tema.alfa(Tema.primaria, 0.12)
                        Text {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: -4
                            text: modelData.name
                            color: modelData.focused ? Tema.fundo : Tema.texto
                            font.family: Tema.fonte; font.pixelSize: 15; font.weight: Font.Bold
                        }
                        // Um pontinho por janela
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 6
                            spacing: 3
                            Repeater {
                                model: Math.min(4, modelData.toplevels.values.length)
                                Rectangle { width: 4; height: 4; radius: 2; color: modelData.focused ? Tema.fundo : Tema.primaria }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: miniEnergia
        Grid {
            id: me
            columns: 2
            spacing: 8
            readonly property real lado: (width - 8) / 2
            readonly property real alt: Math.min(60, (height - 8) / 2)
            BotaoEnergia {
                width: me.lado; height: me.alt
                icone: central.notificacoes.naoPerturbe ? 0xf009b : 0xf009a
                texto: "Não perturbe"
                ligado: central.notificacoes.naoPerturbe
                onClicked: central.notificacoes.naoPerturbe = !central.notificacoes.naoPerturbe
            }
            BotaoEnergia {
                width: me.lado; height: me.alt
                icone: 0xf033e; texto: "Bloquear"
                onClicked: { central.fechar(); central.energia.executar(0) }
            }
            BotaoEnergia {
                width: me.lado; height: me.alt
                icone: 0xf0904; texto: "Suspender"
                onClicked: { central.fechar(); central.energia.executar(2) }
            }
            BotaoEnergia {
                width: me.lado; height: me.alt
                icone: 0xf0425; texto: "Mais…"
                onClicked: { central.fechar(); central.energia.abrir() }
            }
        }
    }

    Component {
        id: miniApps
        Item {
            id: mapps
            // Barra de pesquisa (o clique levanta o bloco, já pesquisando)
            Rectangle {
                id: barraMini
                width: parent.width
                height: 32
                radius: 11
                color: Tema.alfa(Tema.texto, 0.06)
                border.width: 1
                border.color: Tema.alfa(Tema.borda, 0.9)
                Text {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(0xf0349) + "   Pesquisar apps"
                    color: Tema.apagado
                    font.family: Tema.icones
                    font.pixelSize: 12
                }
            }
            // Os mais usados: clique abre direto
            Row {
                anchors.top: barraMini.bottom
                anchors.topMargin: 10
                spacing: 6
                visible: mapps.height >= 80
                Repeater {
                    model: central.appsTopo.slice(0, Math.max(0, Math.floor((mapps.width + 6) / 58)))
                    Rectangle {
                        id: appMini
                        required property var modelData
                        width: 52; height: Math.min(52, mapps.height - 42); radius: 12
                        color: toqueApp.containsMouse ? Tema.alfa(Tema.primaria, 0.2) : Tema.alfa(Tema.texto, 0.05)
                        Image {
                            anchors.centerIn: parent
                            width: 30; height: 30
                            sourceSize: Qt.size(60, 60)
                            source: central.iconeApp(appMini.modelData.icon)
                            asynchronous: true
                        }
                        MouseArea {
                            id: toqueApp
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var e = appMini.modelData
                                if (e.runInTerminal) Quickshell.execDetached(["ghostty", "-e"].concat(e.command))
                                else e.execute()
                                central.fechar()
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: miniLancador
        Item {
            id: ml
            // As abas do lançador: o clique levanta o bloco já na aba
            readonly property var abas: [
                { id: "apps", nome: "Apps", icone: 0xf003b },
                { id: "janelas", nome: "Janelas", icone: 0xf05b6 },
                { id: "comandos", nome: "Comandos", icone: 0xf018d },
                { id: "arquivos", nome: "Arquivos", icone: 0xf024b },
                { id: "atalhos", nome: "Atalhos", icone: 0xf030c }
            ]
            Flow {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                spacing: 6
                Repeater {
                    model: ml.abas
                    Rectangle {
                        id: abaMini
                        required property var modelData
                        width: (ml.width - 12) / 3; height: 40
                        radius: 10
                        color: toqueAba.containsMouse ? Tema.alfa(Tema.primaria, 0.2) : Tema.alfa(Tema.texto, 0.05)
                        Column {
                            anchors.centerIn: parent
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: String.fromCodePoint(abaMini.modelData.icone)
                                color: Tema.texto; font.family: Tema.icones; font.pixelSize: 14
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: abaMini.modelData.nome
                                color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 9
                            }
                        }
                        MouseArea {
                            id: toqueAba
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: central.levantar(central.blocos.findIndex(function (b) { return b.id === "lancador" }), abaMini.modelData.id)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: miniTemas
        Column {
            id: mt
            readonly property var t: central.temaAtual
            spacing: 8
            Text {
                width: parent.width
                text: mt.t ? mt.t.nome : "…"
                color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 14; font.weight: Font.Bold
                elide: Text.ElideRight
            }
            // Amostra das cores do tema atual
            Rectangle {
                visible: mt.height >= 60
                width: parent.width
                height: Math.min(40, mt.height - 30)
                radius: 10
                color: mt.t ? (mt.t.cores.fundo || Tema.fundo) : Tema.fundo
                border.width: 1
                border.color: Tema.alfa(Tema.texto, 0.12)
                Row {
                    anchors.centerIn: parent
                    spacing: 5
                    Repeater {
                        model: ["primaria", "secundaria", "terciaria", "texto", "apagado"]
                        Rectangle {
                            required property string modelData
                            width: (mt.width - 40) / 5; height: 12; radius: 4
                            color: mt.t && mt.t.cores[modelData] ? mt.t.cores[modelData] : "transparent"
                        }
                    }
                }
            }
        }
    }

    Component {
        id: miniWallpapers
        Rectangle {
            radius: 12
            color: Tema.alfa(Tema.superficie, 0.9)
            clip: true
            Image {
                anchors.fill: parent
                source: central.wallAtual ? "file://" + central.wallAtual : ""
                sourceSize.width: 400
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
    }

    // ── Peças ────────────────────────────────────────────────────────────
    component BotaoMini: Rectangle {
        id: bm
        property int icone: 0
        property bool cheio: false
        signal clicked()
        width: cheio ? 34 : 28; height: width; radius: width / 2
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        color: cheio ? (toqueBm.containsMouse ? Tema.primaria : Tema.alfa(Tema.primaria, 0.85))
                     : (toqueBm.containsMouse ? Tema.alfa(Tema.primaria, 0.22) : Tema.alfa(Tema.texto, 0.06))
        Text {
            anchors.centerIn: parent
            text: String.fromCodePoint(bm.icone)
            color: bm.cheio ? Tema.fundo : Tema.texto
            font.family: Tema.icones
            font.pixelSize: bm.cheio ? 18 : 14
        }
        MouseArea { id: toqueBm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: bm.clicked() }
    }

    component Chave: Rectangle {
        id: ch
        property bool ligada: false
        signal clicked()
        width: 40; height: 22; radius: 11
        color: ligada ? Tema.primaria : Tema.alfa(Tema.texto, 0.15)
        Behavior on color { ColorAnimation { duration: 150 } }
        Rectangle {
            width: 16; height: 16; radius: 8; y: 3
            x: ch.ligada ? parent.width - width - 3 : 3
            color: Tema.fundo
            Behavior on x { NumberAnimation { duration: 150 } }
        }
        MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: ch.clicked() }
    }

    component BotaoEnergia: Rectangle {
        id: be
        property int icone: 0
        property string texto: ""
        property bool ligado: false
        signal clicked()
        radius: 12
        color: ligado ? Tema.alfa(Tema.primaria, 0.3) : toqueBe.containsMouse ? Tema.alfa(Tema.primaria, 0.18) : Tema.alfa(Tema.texto, 0.05)
        Column {
            anchors.centerIn: parent
            spacing: 2
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: String.fromCodePoint(be.icone)
                color: be.ligado ? Tema.primaria : Tema.texto
                font.family: Tema.icones; font.pixelSize: 16
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: be.height >= 50
                text: be.texto
                color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 10
            }
        }
        MouseArea { id: toqueBe; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: be.clicked() }
    }
}
