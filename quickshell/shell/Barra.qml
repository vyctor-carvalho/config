// Barra do topo, em pílulas:
//   esquerda   |data| |janela em foco| |{bandeja} {celular} git - menu|
//   meio       áreas de trabalho em kanji (+ extensão, especial aberto, escondidas)
//   direita    |música| |wifi| |bluetooth| |volume - mic - brilho| |bat - cpu - ram| |notificações| |energia|
// Cada item abre o seu painel (Wifi.qml, Volume.qml, Sistema.qml...); botão direito
// e roda do mouse fazem o atalho de cada um (mudo, play/pause, liga/desliga...).
// A dock fica no Dock.qml.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import Quickshell.Bluetooth
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray

Scope {
    id: barra

    // Notificacoes.qml (contagem e não perturbe)
    required property var notificacoes

    readonly property string home: Quickshell.env("HOME")
    readonly property string scripts: home + "/.config/quickshell/shell/scripts"
    readonly property string fonte: "JetBrainsMono Nerd Font Propo"

    function ipc(alvo, funcao) {
        Quickshell.execDetached(["quickshell", "-c", "shell", "ipc", "call", alvo, funcao])
    }
    function sh(cmd) { Quickshell.execDetached(["sh", "-c", cmd]) }

    // ── Dados ────────────────────────────────────────────────────────────
    // Relógio
    property date agora: new Date()
    readonly property var br: Qt.locale("pt_BR")
    Timer { interval: 1000; running: true; repeat: true; onTriggered: barra.agora = new Date() }

    // Volume, microfone e brilho (as mesmas funções do painel de volume)
    VolumeConteudo { id: vol; visible: false; focus: false; ativo: true }
    // Bateria, CPU e memória
    Recursos { id: rec; ativo: true }

    // Rede: sinal do Wi-Fi (número), "eth" ou "off"; nome da rede
    property string rede: "off"
    property string essid: ""
    Process {
        id: lerRede
        command: [barra.scripts + "/netsig"]
        stdout: StdioCollector { onStreamFinished: barra.rede = text.trim() || "off" }
    }
    Process {
        id: lerEssid
        command: [barra.scripts + "/netsig", "--essid"]
        stdout: StdioCollector { onStreamFinished: barra.essid = text.trim() }
    }
    Timer {
        interval: 5000; running: true; repeat: true; triggeredOnStart: true
        property int vez: 0
        onTriggered: {
            if (!lerRede.running) lerRede.running = true
            if (vez++ % 6 === 0 && !lerEssid.running) lerEssid.running = true
        }
    }

    // Bluetooth
    readonly property var adaptador: Bluetooth.defaultAdapter
    readonly property bool btLigado: adaptador !== null && adaptador.enabled
    readonly property int btConectados: Bluetooth.devices.values.filter(function (d) { return d.connected }).length

    // Música: o player que está tocando (ou o primeiro)
    readonly property var player: {
        var l = Mpris.players.values
        for (var i = 0; i < l.length; i++) if (l[i].isPlaying) return l[i]
        return l.length > 0 ? l[0] : null
    }
    Timer {
        running: barra.player !== null && barra.player.isPlaying
        interval: 1000; repeat: true
        onTriggered: barra.player.positionChanged()
    }
    function mmss(s) {
        s = Math.max(0, Math.floor(s))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }
    // Sem duração e parado no 0 (Firefox trocando de vídeo): esconde em vez de 0:00
    readonly property string tempoMusica: {
        var p = player
        if (!p) return ""
        var pos = p.position, len = p.lengthSupported ? p.length : 0
        if (!(pos > 0 || len > 0)) return ""
        return mmss(pos) + (len > 0 ? " / " + mmss(len) : "")
    }

    // Celular (KDE Connect): uma linha JSON a cada mudança; "novo" = notificação que acabou de chegar
    property var cel: ({ on: false, bat: -1, n: 0, novo: "" })
    Process {
        id: escutaCelular
        running: true
        command: [barra.scripts + "/celular", "escutar"]
        stdout: SplitParser { onRead: function (linha) { try { barra.cel = JSON.parse(linha) } catch (e) {} } }
    }
    // Se o script cair, volta a escutar
    Timer { interval: 10000; running: !escutaCelular.running; repeat: true; onTriggered: escutaCelular.running = true }

    // Áreas de trabalho
    readonly property var kanji: ["〇", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
    function nomeArea(id) { return id <= 10 ? kanji[id] : "十" + kanji[id - 10] }
    readonly property int areaAtiva: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    // Usadas (com janela) + a ativa; a 11 (extensão do segundo monitor) fica à parte
    readonly property var areas: {
        var ids = []
        Hyprland.workspaces.values.forEach(function (w) {
            if (w.id > 0 && w.id !== 11 && w.toplevels.values.length > 0) ids.push(w.id)
        })
        if (areaAtiva > 0 && areaAtiva !== 11 && ids.indexOf(areaAtiva) < 0) ids.push(areaAtiva)
        if (ids.length === 0) ids.push(1)
        return ids.sort(function (a, b) { return a - b })
    }
    readonly property var extensao: Hyprland.workspaces.values.filter(function (w) { return w.id === 11 })[0] || null
    readonly property string especial: {
        var m = Hyprland.focusedMonitor
        var o = m ? m.lastIpcObject : null
        var n = o && o.specialWorkspace ? (o.specialWorkspace.name || "") : ""
        return n.replace(/^special:/, "")
    }
    property int escondidas: 0
    Process {
        id: contarEscondidas
        command: [barra.home + "/.config/hypr/scripts/area-de-trabalho", "contar"]
        stdout: StdioCollector { onStreamFinished: barra.escondidas = parseInt(text) || 0 }
    }
    Timer {
        id: releitura
        interval: 250
        onTriggered: {
            Hyprland.refreshMonitors()
            if (!contarEscondidas.running) contarEscondidas.running = true
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (/^(workspace|focusedmon|createworkspace|destroyworkspace|moveworkspace|openwindow|closewindow|movewindow|activespecial)/.test(e.name))
                releitura.restart()
        }
    }
    Component.onCompleted: releitura.start()

    // Janela em foco
    readonly property var janela: ToplevelManager.activeToplevel
    readonly property bool areaVazia: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.toplevels.values.length === 0
    readonly property bool temJanela: janela !== null && !areaVazia
    function iconeApp(classe) {
        var e = classe ? DesktopEntries.heuristicLookup(classe) : null
        return Quickshell.iconPath(e ? e.icon : classe, true)
    }

    // ── Posição dos painéis ─────────────────────────────────────────────
    // Itens que abrem um painel; ao abrir um, Paineis pede o centro de cada um
    property var alvos: []
    function registrar(item) { alvos.push(item) }
    Connections {
        target: Paineis
        function onPedirCentros() {
            barra.alvos = barra.alvos.filter(function (a) { return a && a.painel })
            barra.alvos.forEach(function (a) {
                if (a.visible) Paineis.definirCentro(a.painel, a.mapToItem(null, a.width / 2, 0).x)
            })
        }
    }

    // ── Dica (tooltip) ───────────────────────────────────────────────────
    // Presa na janela da barra numa posição calculada (não no item: no Quickshell
    // 0.3, soltar o item da âncora derruba o shell inteiro)
    property var dicaAlvo: null
    property string dicaTexto: ""
    property bool dicaVisivel: false
    property real dicaX: 0 // centro do item, na janela da barra
    Timer {
        id: esperaDica
        interval: 600
        onTriggered: {
            var a = barra.dicaAlvo
            if (!a) return
            barra.dicaX = a.mapToItem(null, a.width / 2, 0).x
            barra.dicaVisivel = true
        }
    }
    function mostrarDica(alvo, texto) {
        dicaVisivel = false
        dicaAlvo = alvo; dicaTexto = texto
        if (texto) esperaDica.restart()
    }
    function esconderDica(alvo) {
        if (dicaAlvo !== alvo) return
        esperaDica.stop(); dicaVisivel = false; dicaAlvo = null
    }

    // ── Peças ────────────────────────────────────────────────────────────
    // Botão da barra: fundo no hover, dica, clique esquerdo/direito/meio e roda
    component Botao: Item {
        id: bt
        property string painel: "" // painel que este item abre (posição em Paineis.qml)
        Component.onCompleted: if (painel) barra.registrar(bt)
        property string dica: ""
        property bool destaque: true        // fundo rosado no hover
        property alias hover: toque.containsMouse
        default property alias dentro: corpo.data
        property real folga: 5
        property real recuo: 0
        property color corFundo: destaque && toque.containsMouse ? Tema.alfa(Tema.primaria, 0.16) : "transparent"
        property color corBorda: "transparent"
        signal clique()
        signal direito()
        signal meio()
        signal roda(int passo) // +1 para cima, -1 para baixo
        implicitWidth: corpo.childrenRect.width + folga * 2
        implicitHeight: 21
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: bt.recuo; anchors.bottomMargin: bt.recuo
            anchors.leftMargin: bt.recuo > 0 ? 1 : 0; anchors.rightMargin: bt.recuo > 0 ? 1 : 0
            radius: bt.recuo > 0 ? 2 : 3
            color: bt.corFundo
            border.width: bt.corBorda.a > 0 ? 1 : 0
            border.color: bt.corBorda
        }
        Item {
            id: corpo
            x: bt.folga
            width: childrenRect.width
            height: parent.height
        }
        MouseArea {
            id: toque
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onContainsMouseChanged: containsMouse ? barra.mostrarDica(bt, bt.dica) : barra.esconderDica(bt)
            onClicked: function (m) {
                barra.esconderDica(bt)
                if (m.button === Qt.RightButton) bt.direito()
                else if (m.button === Qt.MiddleButton) bt.meio()
                else bt.clique()
            }
            onWheel: function (w) { if (w.angleDelta.y !== 0) bt.roda(w.angleDelta.y > 0 ? 1 : -1) }
        }
    }

    // "ícone valor"
    component Parte: Row {
        id: pt
        property int icone: 0
        property string valor: ""
        property color cor: Tema.texto
        property int minimo: 0
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        spacing: 5
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: pt.icone ? String.fromCodePoint(pt.icone) : ""
            color: pt.cor; font.family: barra.fonte; font.pixelSize: 12; font.weight: Font.Bold
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: pt.valor !== ""
            text: pt.valor
            width: Math.max(implicitWidth, pt.minimo)
            color: pt.cor; font.family: barra.fonte; font.pixelSize: 12; font.weight: Font.Bold
        }
    }

    component Pilula: Rectangle {
        id: pl
        property string painel: ""
        Component.onCompleted: if (painel) barra.registrar(pl)
        default property alias dentro: linha.data
        property real folga: 2
        implicitWidth: linha.implicitWidth + folga * 2
        implicitHeight: 21
        radius: 3
        color: Tema.alfa(Tema.fundo, 0.92)
        // filete claro embaixo
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 4; height: 1
            color: Qt.rgba(1, 1, 1, 0.10)
        }
        Row {
            id: linha
            x: parent.folga
            height: parent.height
        }
    }

    // Botão de área de trabalho: ativo invertido
    // estilo "especial": fundo e texto na cor principal (área especial aberta, SUPER + S)
    // estilo "contorno": só a borda na cor principal (janelas escondidas, SUPER + D)
    component Area: Botao {
        id: ar
        property string texto: ""
        property bool ativa: false
        property string estilo: ""
        folga: 5
        recuo: 2
        corFundo: ativa || hover ? Tema.primaria : estilo === "especial" ? Tema.alfa(Tema.primaria, 0.22) : "transparent"
        corBorda: estilo === "contorno" && !hover ? Tema.alfa(Tema.primaria, 0.45) : "transparent"
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: ar.texto
            color: ar.ativa || ar.hover ? Tema.fundo : ar.estilo === "especial" ? Tema.primaria : Tema.texto
            font.family: barra.fonte; font.pixelSize: 10; font.weight: Font.Bold
        }
    }
    // espaço antes da extensão, da especial e das escondidas
    component Vao: Item { width: 5; height: 1 }

    component Traco: Text {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: "-"
        color: Tema.texto; opacity: 0.3
        font.family: barra.fonte; font.pixelSize: 12; font.weight: Font.Bold
        leftPadding: 2; rightPadding: 2
    }
    component Separador: Text {
        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
        text: "|"
        color: Tema.texto; opacity: 0.2
        font.family: barra.fonte; font.pixelSize: 12; font.weight: Font.Bold
        leftPadding: 4; rightPadding: 4
    }

    // SUPER + B mostra/oculta
    property bool visivel: true
    IpcHandler {
        target: "barra"
        function toggle(): void { barra.visivel = !barra.visivel }
        function mostrar(): void { barra.visivel = true }
        function ocultar(): void { barra.visivel = false }
    }

    // ── Janela ───────────────────────────────────────────────────────────
    PanelWindow {
        id: janelaBarra
        visible: barra.visivel
        anchors { top: true; left: true; right: true }
        implicitHeight: 27
        color: "transparent"
        WlrLayershell.namespace: "qs-barra"
        WlrLayershell.layer: WlrLayer.Top

        // ── Esquerda ──
        Row {
            x: 4
            y: 3
            spacing: 4

            // Data e hora (clique: calendário)
            Pilula {
                folga: 2
                Botao {
                    folga: 4
                    painel: "qs-calendario"
                    dica: barra.br.toString(barra.agora, "dddd, d 'de' MMMM 'de' yyyy")
                    onClique: barra.ipc("calendario", "toggle")
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.formatTime(barra.agora, "HH:mm") + " - " + barra.br.toString(barra.agora, "ddd").replace(".", "") + ", " + Qt.formatDate(barra.agora, "dd")
                        color: Tema.texto; font.family: barra.fonte; font.pixelSize: 12; font.weight: Font.Bold
                    }
                }
            }

            // Janela em foco: ícone, classe (pequena) e título
            Pilula {
                folga: 5
                Item {
                    id: pilulaJanela
                    width: Math.max(150, colJanela.x + colJanela.width)
                    height: parent.height
                    readonly property string classe: barra.temJanela ? (barra.janela.appId || "Unknown") : "Workspace " + barra.areaAtiva
                    readonly property string titulo: barra.temJanela ? (barra.janela.title || "").replace(/^\(\d+\)\s*/, "") : "desktop"
                    IconImage {
                        id: icJanela
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 16
                        visible: barra.temJanela && source != ""
                        source: barra.temJanela ? barra.iconeApp(barra.janela.appId) : ""
                    }
                    Text {
                        id: icMesa
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !icJanela.visible
                        text: "󰍹"
                        color: Tema.texto; font.family: barra.fonte; font.pixelSize: 13
                    }
                    Column {
                        id: colJanela
                        x: (icJanela.visible ? icJanela.width : icMesa.width) + 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: -2
                        Text {
                            text: pilulaJanela.classe
                            width: Math.min(implicitWidth, 300)
                            elide: Text.ElideRight
                            color: Tema.primaria; font.family: barra.fonte; font.pixelSize: 8; font.weight: Font.Bold
                        }
                        Text {
                            text: pilulaJanela.titulo
                            width: Math.min(implicitWidth, 340)
                            elide: Text.ElideRight
                            color: Tema.texto; font.family: barra.fonte; font.pixelSize: 10; font.weight: Font.Bold
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        onContainsMouseChanged: containsMouse ? barra.mostrarDica(pilulaJanela, pilulaJanela.classe + ": " + pilulaJanela.titulo) : barra.esconderDica(pilulaJanela)
                    }
                }
            }

            // Bandeja, celular, tokens do git e menu central
            Pilula {
                folga: 4
                // Bandeja (só com ícones)
                Row {
                    visible: SystemTray.items.values.length > 0
                    height: parent.height
                    spacing: 5
                    Repeater {
                        model: SystemTray.items
                        Botao {
                            id: itemBandeja
                            required property var modelData
                            folga: 2
                            dica: modelData.tooltipTitle || modelData.title || ""
                            onClique: modelData.onlyMenu && modelData.hasMenu ? abrirMenu() : modelData.activate()
                            onMeio: modelData.secondaryActivate()
                            onDireito: if (modelData.hasMenu) abrirMenu()
                            onRoda: function (p) { modelData.scroll(p, false) }
                            function abrirMenu() {
                                var pos = itemBandeja.mapToItem(null, 0, itemBandeja.height + 4)
                                modelData.display(janelaBarra, pos.x, pos.y)
                            }
                            IconImage {
                                anchors.verticalCenter: parent.verticalCenter
                                implicitSize: 13
                                source: itemBandeja.modelData.icon
                            }
                        }
                    }
                    Separador {}
                }

                // Celular (KDE Connect): anel da bateria em volta do ícone, %, sinal,
                // notificações; a que acabou de chegar aparece por alguns segundos
                Row {
                    visible: barra.cel.on === true
                    height: parent.height
                    Botao {
                        id: btCel
                        painel: "qs-celular"
                        folga: 4
                        readonly property bool carregando: barra.cel.carregando === true
                        readonly property bool fraca: barra.cel.bat >= 0 && barra.cel.bat <= 15 && !carregando
                        dica: (barra.cel.nome || "Celular") + " · bateria " + barra.cel.bat + "%" + (carregando ? " (carregando)" : "")
                              + (barra.cel.rede ? " · " + barra.cel.rede : "") + "  (clique: painel · direito: fazer tocar)"
                        onClique: barra.ipc("celular", "toggle")
                        onDireito: Quickshell.execDetached([barra.scripts + "/celular", "tocar"])
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Item {
                                id: anel
                                width: 18; height: 18
                                anchors.verticalCenter: parent.verticalCenter
                                readonly property color cor: btCel.fraca ? Tema.critico
                                    : btCel.carregando ? Tema.secundaria : Tema.primaria
                                readonly property real valor: Math.max(0, barra.cel.bat) / 100
                                onValorChanged: tela.requestPaint()
                                onCorChanged: tela.requestPaint()
                                Canvas {
                                    id: tela
                                    anchors.fill: parent
                                    onPaint: {
                                        var c = getContext("2d")
                                        c.reset()
                                        c.lineWidth = 2
                                        c.strokeStyle = Tema.alfa(Tema.texto, 0.1)
                                        c.beginPath(); c.arc(9, 9, 8, 0, Math.PI * 2); c.stroke()
                                        c.strokeStyle = anel.cor
                                        c.beginPath(); c.arc(9, 9, 8, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * anel.valor); c.stroke()
                                    }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: barra.cel.carregando ? "󱊥" : "󰄜"
                                    color: Tema.texto; font.family: barra.fonte; font.pixelSize: 10
                                }
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: barra.cel.bat + "%"
                                color: Tema.texto; font.family: barra.fonte; font.pixelSize: 11; font.weight: Font.Bold
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: barra.cel.sinal >= 0
                                text: barra.cel.sinal >= 4 ? "▂▄▆█" : barra.cel.sinal === 3 ? "▂▄▆" : barra.cel.sinal === 2 ? "▂▄" : "▂"
                                color: Tema.apagado; font.family: barra.fonte; font.pixelSize: 8
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: barra.cel.n > 0 && !barra.cel.novo
                                width: Math.max(16, numCel.implicitWidth + 10); height: 15
                                radius: 8
                                color: Tema.primaria
                                Text {
                                    id: numCel
                                    anchors.centerIn: parent
                                    text: barra.cel.n
                                    color: Tema.fundo; font.family: barra.fonte; font.pixelSize: 9; font.weight: Font.Bold
                                }
                            }
                            // Notificação que acabou de chegar, deslizando para fora
                            Item {
                                anchors.verticalCenter: parent.verticalCenter
                                height: 17
                                width: barra.cel.novo ? avisoCel.width : 0
                                clip: true
                                Behavior on width { NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
                                Rectangle {
                                    id: avisoCel
                                    width: Math.min(260, textoAviso.implicitWidth + 16); height: 17
                                    radius: 8
                                    color: Tema.primaria
                                    Text {
                                        id: textoAviso
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: 8
                                        width: parent.width - 16
                                        elide: Text.ElideRight
                                        text: "󰍡  " + (barra.cel.novo || ultimo)
                                        property string ultimo: ""
                                        color: Tema.fundo; font.family: barra.fonte; font.pixelSize: 11
                                        Connections {
                                            target: barra
                                            function onCelChanged() { if (barra.cel.novo) textoAviso.ultimo = barra.cel.novo }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Separador {}
                }

                Botao {
                    painel: "qs-tokens"
                    dica: "tokens de acesso do git (GitHub e GitLab)"
                    onClique: barra.ipc("tokens", "toggle")
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰊢"
                        color: Tema.primaria; font.family: barra.fonte; font.pixelSize: 13
                    }
                }
                Separador {}
                Botao {
                    dica: "menu central: música, Wi-Fi, Bluetooth, volume, sistema, áreas... (SUPER + Espaço)"
                    onClique: barra.ipc("central", "toggle")
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰨝"
                        color: Tema.primaria; font.family: barra.fonte; font.pixelSize: 13
                    }
                }
            }
        }

        // ── Meio: áreas de trabalho ──
        Pilula {
            id: centro
            anchors.horizontalCenter: parent.horizontalCenter
            y: 3
            folga: 1

            Repeater {
                model: barra.areas
                Area {
                    required property int modelData
                    texto: barra.nomeArea(modelData)
                    ativa: modelData === barra.areaAtiva
                    dica: "área " + modelData
                    onClique: barra.sh("hyprctl dispatch 'hl.dsp.focus({ workspace = " + modelData + " })'")
                }
            }
            // Próxima livre
            Area {
                readonly property int proxima: barra.areas[barra.areas.length - 1] + 1
                texto: "·"
                dica: "área " + proxima + " (livre)"
                onClique: barra.sh("hyprctl dispatch 'hl.dsp.focus({ workspace = " + proxima + " })'")
            }
            // Extensão do segundo monitor
            Vao { visible: barra.extensao !== null }
            Area {
                visible: barra.extensao !== null
                texto: "󰍺"
                ativa: barra.areaAtiva === 11
                dica: "extensão" + (barra.extensao && barra.extensao.monitor ? " no " + barra.extensao.monitor.name : "")
                      + " (clique: foco · SUPER + SHIFT + E manda a janela)"
                onClique: Quickshell.execDetached([barra.home + "/.config/hypr/scripts/extensao", "focar"])
            }
            // Área especial aberta agora (SUPER + S)
            Vao { visible: barra.especial !== "" }
            Area {
                visible: barra.especial !== ""
                estilo: "especial"
                texto: "✦ " + barra.especial
                dica: "área especial " + barra.especial + " aberta (clique fecha)"
                onClique: barra.sh("hyprctl dispatch 'hl.dsp.workspace.toggle_special([[" + barra.especial + "]])'")
            }
            // Janelas escondidas pelo SUPER + D
            Vao { visible: barra.escondidas > 0 }
            Area {
                visible: barra.escondidas > 0
                estilo: "contorno"
                texto: "󰖯 " + barra.escondidas
                dica: barra.escondidas + " janela(s) escondida(s) pelo SUPER + D (clique traz de volta)"
                onClique: Quickshell.execDetached([barra.home + "/.config/hypr/scripts/area-de-trabalho"])
            }
        }

        // ── Direita ──
        // Música: encostada no resto da direita, encolhe para não cobrir as áreas
        Pilula {
                id: pilMusica
                painel: "qs-musica"
                anchors.right: direita.left
                anchors.rightMargin: 4
                y: 3
                visible: barra.player !== null && (barra.player.trackTitle || "") !== ""
                readonly property bool tocando: barra.player !== null && barra.player.isPlaying
                folga: 1
                Botao {
                    folga: 6
                    dica: barra.player ? (barra.player.trackTitle + (barra.player.trackArtist ? " — " + barra.player.trackArtist : "")
                                          + "  (clique: player · direito: play/pause)") : ""
                    onClique: barra.ipc("musica", "toggle")
                    onDireito: if (barra.player && barra.player.canTogglePlaying) barra.player.togglePlaying()
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        readonly property color cor: pilMusica.tocando ? Tema.texto : Tema.apagado
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            id: icMusica
                            text: pilMusica.tocando ? "󰎆" : "󰏤"
                            color: pilMusica.tocando ? Tema.primaria : Tema.apagado
                            font.family: barra.fonte; font.pixelSize: 13
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            id: txtMusica
                            // espaço até as áreas, menos ícone, tempo e folgas
                            readonly property real livre: direita.x - 4 - (centro.x + centro.width + 8)
                                - (icMusica.width + 8 + (tempoTxt.visible ? tempoTxt.width + 8 : 0) + 14)
                            width: Math.max(30, Math.min(implicitWidth, 210, livre))
                            elide: Text.ElideRight
                            text: barra.player ? ((barra.player.trackArtist ? barra.player.trackArtist + " - " : "") + barra.player.trackTitle) : ""
                            color: parent.cor; font.family: barra.fonte; font.pixelSize: 11; font.weight: Font.Bold
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            id: tempoTxt
                            visible: barra.tempoMusica !== ""
                            text: barra.tempoMusica
                            color: Tema.apagado; font.family: barra.fonte; font.pixelSize: 10; font.weight: Font.Bold
                        }
                    }
                }
            }

        Row {
            id: direita
            anchors.right: parent.right
            anchors.rightMargin: 4
            y: 3
            spacing: 4

            // Wi-Fi (clique: redes)
            Pilula {
                folga: 1
                Botao {
                    id: btWifi
                    painel: "qs-wifi"
                    folga: 5
                    readonly property string r: barra.rede
                    readonly property int s: parseInt(r) || 0
                    dica: (barra.essid || "desconectado") + " (clique: redes)"
                    onClique: barra.ipc("wifi", "toggle")
                    Parte {
                        icone: btWifi.r === "off" ? 0xf092e : btWifi.r === "eth" ? 0xf0200
                             : btWifi.s < 20 ? 0xf092f : btWifi.s < 40 ? 0xf091f : btWifi.s < 60 ? 0xf0922
                             : btWifi.s < 80 ? 0xf0925 : 0xf0928
                        valor: btWifi.r === "off" || btWifi.r === "eth" ? btWifi.r : btWifi.r + "%"
                        cor: btWifi.r === "off" ? Tema.apagado : Tema.texto
                    }
                }
            }

            // Bluetooth (clique: dispositivos · direito: liga/desliga)
            Pilula {
                folga: 1
                Botao {
                    folga: 5
                    painel: "qs-bluetooth"
                    dica: "bluetooth (clique: dispositivos · direito: liga/desliga)"
                    onClique: barra.ipc("bluetooth", "toggle")
                    onDireito: if (barra.adaptador) barra.adaptador.enabled = !barra.adaptador.enabled
                    Parte {
                        icone: !barra.btLigado ? 0xf00b2 : barra.btConectados > 0 ? 0xf00b1 : 0xf00af
                        valor: !barra.btLigado ? "off" : barra.btConectados > 0 ? String(barra.btConectados) : "on"
                        cor: barra.btLigado ? Tema.texto : Tema.apagado
                    }
                }
            }

            // Volume - microfone - brilho (clique: painel naquela parte · direito: mudo · roda: ajusta)
            Pilula {
                painel: "qs-volume"
                folga: 3
                Botao {
                    folga: 3
                    dica: "volume (clique: volume, microfone e brilho · direito: mudo · roda: ajusta)"
                    onClique: barra.ipc("volume", "toggle")
                    onDireito: vol.alternarMudo(0)
                    onRoda: function (p) { vol.somar(0, p * 0.05) }
                    Parte {
                        icone: vol.icone(0)
                        valor: vol.mudo(0) ? "mute" : Math.round(vol.valor(0) * 100) + "%"
                        cor: vol.mudo(0) ? Tema.apagado : Tema.texto
                    }
                }
                Traco {}
                Botao {
                    folga: 3
                    dica: "microfone (clique: volume, microfone e brilho · direito: mudo · roda: ajusta)"
                    onClique: barra.ipc("volume", "microfone")
                    onDireito: vol.alternarMudo(1)
                    onRoda: function (p) { vol.somar(1, p * 0.05) }
                    Parte {
                        icone: vol.icone(1)
                        valor: vol.mudo(1) ? "mute" : Math.round(vol.valor(1) * 100) + "%"
                        cor: vol.mudo(1) ? Tema.apagado : Tema.texto
                    }
                }
                Traco { visible: vol.existe(2) }
                Botao {
                    visible: vol.existe(2)
                    folga: 3
                    dica: "brilho (clique: volume, microfone e brilho · roda: ajusta)"
                    onClique: barra.ipc("volume", "brilho")
                    onRoda: function (p) { vol.somar(2, p * 0.05) }
                    Parte {
                        icone: vol.icone(2)
                        valor: vol.brilho + "%"
                    }
                }
            }

            // Bateria - CPU - memória (clique: sistema e btop)
            Pilula {
                painel: "qs-sistema"
                folga: 3
                Botao {
                    folga: 3
                    dica: (rec.temBateria ? "bateria · " + rec.situacaoBateria + " · " : "") + "cpu · memória (clique: sistema e btop)"
                    onClique: barra.ipc("sistema", "toggle")
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        Parte {
                            visible: rec.temBateria
                            readonly property real b: rec.bateria
                            icone: rec.carregando ? 0xf0084 : b >= 90 ? 0xf0079 : b >= 70 ? 0xf0080 : b >= 50 ? 0xf007e
                                 : b >= 30 ? 0xf007c : b >= 10 ? 0xf007a : 0xf008e
                            valor: Math.round(b) + "%"
                            cor: b <= 10 && !rec.carregando ? Tema.critico : b <= 20 && !rec.carregando ? Tema.aviso : Tema.texto
                        }
                        Traco { visible: rec.temBateria }
                        Parte { icone: 0xf0ee0; valor: Math.round(rec.cpu) + "%"; minimo: 26 }
                        Traco {}
                        Parte { icone: 0xf035b; valor: Math.round(rec.mem) + "%"; minimo: 26 }
                    }
                }
            }

            // Notificações (clique: central · direito: não perturbe)
            Pilula {
                id: pilNotif
                folga: 1
                readonly property int n: barra.notificacoes.guardadas.length
                Botao {
                    folga: 5
                    dica: (barra.notificacoes.naoPerturbe ? "não perturbe ligado · " : "")
                          + "notificações (clique: central · direito: não perturbe)"
                    onClique: barra.ipc("notificacoes", "toggle")
                    onDireito: barra.notificacoes.naoPerturbe = !barra.notificacoes.naoPerturbe
                    Parte {
                        readonly property int n: pilNotif.n
                        icone: barra.notificacoes.naoPerturbe ? 0xf009b : n > 0 ? 0xf009a : 0xf009c
                        valor: n > 0 ? String(n) : ""
                        cor: n > 0 && !barra.notificacoes.naoPerturbe ? Tema.texto : Tema.apagado
                    }
                }
            }

            // Energia
            Pilula {
                folga: 1
                Botao {
                    id: btEnergia
                    folga: 6
                    dica: "energia: bloquear, sair, suspender, reiniciar, desligar"
                    onClique: barra.ipc("energia", "toggle")
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰐥"
                        color: btEnergia.hover ? Tema.critico : Tema.primaria
                        font.family: barra.fonte; font.pixelSize: 14
                    }
                }
            }
        }
    }

    // Dica embaixo do item
    PopupWindow {
        visible: barra.visivel && barra.dicaVisivel
        anchor.window: janelaBarra
        anchor.rect.x: Math.max(4, Math.min(janelaBarra.width - width - 4, barra.dicaX - width / 2))
        anchor.rect.y: janelaBarra.height + 4
        implicitWidth: textoDica.implicitWidth + 16
        implicitHeight: textoDica.implicitHeight + 10
        color: "transparent"
        Rectangle {
            anchors.fill: parent
            radius: 8
            color: Tema.alfa(Tema.fundo, 0.95)
            border.width: 1
            border.color: Tema.alfa(Tema.secundaria, 0.35)
            Text {
                id: textoDica
                anchors.centerIn: parent
                text: barra.dicaTexto
                color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 12
            }
        }
    }
}
