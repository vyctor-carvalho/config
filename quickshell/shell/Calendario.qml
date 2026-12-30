// Calendário (clique no relógio da barra ou SUPER + N): mês à esquerda e, à
// direita, a agenda do dia escolhido com os eventos do Google Agenda e as
// Google Tarefas (clique no círculo marca como feita).
//
// Dados pelo scripts/gcal (Python). Para conectar, uma vez: clique em
// "Conectar Google"; abre Configurações → Contas online do GNOME, você escolhe
// Google e entra pelo navegador. (Opcional: um cliente próprio do Google Cloud
// em ~/.local/share/gcal/client_secret.json tem prioridade; veja scripts/gcal.)
//
//   ← → ↑ ↓ ou h j k l  muda o dia    PgUp/PgDn ou [ ]  muda o mês
//   t  hoje    r  atualizar    Esc  fechar
//   quickshell -c shell ipc call calendario toggle
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: cal

    property bool aberto: false
    property bool mouseEntrou: false // fecha ao tirar o mouse só se ele chegou a entrar
    property date selecionado: new Date()
    property int mes: selecionado.getMonth()
    property int ano: selecionado.getFullYear()
    property var dados: ({ ok: false, status: "carregando", eventos: [], tarefas: [] })
    property bool carregando: false
    property var feitasLocal: ({}) // id -> bool, enquanto o Google confirma

    readonly property string gcal: Quickshell.shellDir.toString().replace("file://", "") + "/scripts/gcal"
    readonly property var nomesMes: ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho",
        "agosto", "setembro", "outubro", "novembro", "dezembro"]

    function iso(d) {
        return Qt.formatDate(d, "yyyy-MM-dd")
    }
    function chaveMes() {
        return ano + "-" + (mes < 9 ? "0" : "") + (mes + 1)
    }
    function hoje() {
        return iso(new Date())
    }

    function abrir() {
        mouseEntrou = false
        aberto = true
        atualizar()
    }
    function atualizar() {
        if (buscar.running)
            return
        carregando = true
        buscar.command = [gcal, "agenda", chaveMes()]
        buscar.running = true
    }
    function mudarDia(delta) {
        var d = new Date(selecionado)
        d.setDate(d.getDate() + delta)
        irPara(d)
    }
    function mudarMes(delta) {
        var d = new Date(selecionado)
        d.setDate(1)
        d.setMonth(d.getMonth() + delta)
        irPara(d)
    }
    function irPara(d) {
        var trocouMes = d.getMonth() !== mes || d.getFullYear() !== ano
        selecionado = d
        if (trocouMes)
            atualizar()
    }

    function eventosDo(diaIso) {
        return (dados.eventos || []).filter(function (e) { return e.dias.indexOf(diaIso) >= 0 })
    }
    function feita(t) {
        return feitasLocal[t.id] !== undefined ? feitasLocal[t.id] : t.feita
    }
    // Tarefas do dia; em hoje também as atrasadas e as sem data (não feitas)
    function tarefasDo(diaIso) {
        var h = hoje()
        return (dados.tarefas || []).filter(function (t) {
            if (t.vence === diaIso) return true
            if (diaIso !== h || cal.feita(t)) return false
            return t.vence === "" || t.vence < h
        })
    }
    function temCoisa(diaIso) {
        if (eventosDo(diaIso).length > 0) return true
        return (dados.tarefas || []).some(function (t) { return t.vence === diaIso && !cal.feita(t) })
    }

    function alternarTarefa(t) {
        var nova = !feita(t)
        var m = Object.assign({}, feitasLocal)
        m[t.id] = nova
        feitasLocal = m
        Quickshell.execDetached([gcal, nova ? "concluir" : "reabrir", t.lista, t.id])
        recarregarDepois.restart()
    }

    Process {
        id: buscar
        stdout: StdioCollector {
            onStreamFinished: {
                cal.carregando = false
                try {
                    cal.dados = JSON.parse(text)
                    cal.feitasLocal = ({})
                } catch (e) {
                    cal.dados = { ok: false, status: "erro", erro: "Não consegui ler a agenda (o python3 está instalado?)", eventos: [], tarefas: [] }
                }
            }
        }
        onExited: function (codigo) {
            if (codigo !== 0 && cal.carregando) {
                cal.carregando = false
                cal.dados = { ok: false, status: "erro", erro: "scripts/gcal falhou (código " + codigo + ")", eventos: [], tarefas: [] }
            }
        }
    }
    Process {
        id: conectar
        command: [cal.gcal, "login"]
        onExited: cal.atualizar()
    }
    Timer { id: recarregarDepois; interval: 1500; onTriggered: cal.atualizar() }
    Timer { interval: 5 * 60 * 1000; running: cal.aberto; repeat: true; onTriggered: cal.atualizar() }

    IpcHandler {
        target: "calendario"
        function toggle(): void { cal.aberto ? cal.aberto = false : cal.abrir() }
        function abrir(): void { cal.abrir() }
        function fechar(): void { cal.aberto = false }
    }

    PanelWindow {
        visible: cal.aberto || cal.saida < 1
        anchors { top: true; left: true }
        margins { top: 6; left: 8 }
        implicitWidth: 760
        implicitHeight: 470
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-calendario"
        // Fixo enquanto a janela existe: trocar para None com ela ainda na tela
        // deixava o teclado preso nela (só voltava trocando de workspace)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            id: caixa
            width: parent.width
            height: parent.height
            y: -cal.saida * 24
            opacity: 1 - cal.saida
            radius: 20
            color: Tema.alfa(Tema.fundo, 0.94)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)
            focus: cal.aberto

            // Saiu com o mouse: fecha depois de um tempinho (voltar a tempo cancela).
            // Só depois de o mouse ter entrado: aberto pelo teclado, não fecha sozinho
            HoverHandler {
                onHoveredChanged: {
                    if (hovered) { cal.mouseEntrou = true; fecharAoSair.stop() }
                    else if (cal.mouseEntrou && cal.aberto) fecharAoSair.restart()
                }
            }
            Timer { id: fecharAoSair; interval: 500; onTriggered: cal.aberto = false }

            Keys.onPressed: function (e) {
                if (e.key === Qt.Key_Escape) cal.aberto = false
                else if (e.key === Qt.Key_Left || e.key === Qt.Key_H) cal.mudarDia(-1)
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) cal.mudarDia(1)
                else if (e.key === Qt.Key_Up || e.key === Qt.Key_K) cal.mudarDia(-7)
                else if (e.key === Qt.Key_Down || e.key === Qt.Key_J) cal.mudarDia(7)
                else if (e.key === Qt.Key_PageUp || e.key === Qt.Key_BracketLeft) cal.mudarMes(-1)
                else if (e.key === Qt.Key_PageDown || e.key === Qt.Key_BracketRight) cal.mudarMes(1)
                else if (e.key === Qt.Key_T) cal.irPara(new Date())
                else if (e.key === Qt.Key_R) cal.atualizar()
                else return
                e.accepted = true
            }

            // ── Mês ──────────────────────────────────────────────────────
            Column {
                id: ladoMes
                x: 20
                y: 18
                width: 300
                spacing: 10

                Item {
                    width: parent.width
                    height: 32
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: cal.nomesMes[cal.mes] + " " + cal.ano
                        color: Tema.texto
                        font.family: Tema.fonte
                        font.pixelSize: 20
                        font.weight: Font.Bold
                        font.capitalization: Font.Capitalize
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        Botao { icone: 0xF0141; onClicked: cal.mudarMes(-1) }
                        Botao { texto: "hoje"; onClicked: cal.irPara(new Date()) }
                        Botao { icone: 0xF0142; onClicked: cal.mudarMes(1) }
                    }
                }

                // Dias da semana (domingo primeiro)
                Row {
                    Repeater {
                        model: ["D", "S", "T", "Q", "Q", "S", "S"]
                        Text {
                            required property string modelData
                            width: 300 / 7
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            color: Tema.apagado
                            font.family: Tema.fonte
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                    }
                }

                Grid {
                    columns: 7
                    Repeater {
                        model: 42
                        Item {
                            id: celula
                            required property int index
                            readonly property date dia: {
                                var primeiro = new Date(cal.ano, cal.mes, 1)
                                return new Date(cal.ano, cal.mes, 1 - primeiro.getDay() + index)
                            }
                            readonly property string diaIso: cal.iso(dia)
                            readonly property bool doMes: dia.getMonth() === cal.mes
                            readonly property bool ehHoje: diaIso === cal.hoje()
                            readonly property bool ehSel: diaIso === cal.iso(cal.selecionado)
                            width: 300 / 7
                            height: 40

                            Rectangle {
                                anchors.centerIn: parent
                                width: 34
                                height: 34
                                radius: 17
                                color: celula.ehHoje ? Tema.primaria
                                    : areaDia.containsMouse ? Tema.alfa(Tema.texto, 0.1) : "transparent"
                                border.width: celula.ehSel && !celula.ehHoje ? 2 : 0
                                border.color: Tema.primaria
                                Text {
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: -2
                                    text: celula.dia.getDate()
                                    color: celula.ehHoje ? Tema.fundo : celula.doMes ? Tema.texto : Tema.alfa(Tema.apagado, 0.6)
                                    font.family: Tema.fonte
                                    font.pixelSize: 14
                                    font.weight: celula.ehHoje || celula.ehSel ? Font.Bold : Font.Normal
                                }
                                // Pontinho: dia com evento ou tarefa
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 4
                                    width: 4
                                    height: 4
                                    radius: 2
                                    visible: cal.temCoisa(celula.diaIso)
                                    color: celula.ehHoje ? Tema.fundo : Tema.primaria
                                }
                            }
                            MouseArea {
                                id: areaDia
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: cal.irPara(celula.dia)
                            }
                        }
                    }
                }
            }

            // Separador
            Rectangle {
                x: ladoMes.x + ladoMes.width + 20
                y: 20
                width: 1
                height: parent.height - 40
                color: Tema.alfa(Tema.primaria, 0.2)
            }

            // ── Agenda do dia ────────────────────────────────────────────
            Item {
                id: ladoDia
                x: ladoMes.x + ladoMes.width + 41
                y: 18
                width: parent.width - x - 20
                height: parent.height - 36

                Text {
                    id: tituloDia
                    width: parent.width - 40
                    text: {
                        var d = cal.selecionado
                        var nome = d.toLocaleDateString(Qt.locale("pt_BR"), "dddd, d 'de' MMMM")
                        return (cal.iso(d) === cal.hoje() ? "Hoje · " : "") + nome
                    }
                    elide: Text.ElideRight
                    color: Tema.texto
                    font.family: Tema.fonte
                    font.pixelSize: 17
                    font.weight: Font.Bold
                    height: 32
                    verticalAlignment: Text.AlignVCenter
                }
                Botao {
                    anchors.right: parent.right
                    y: 0
                    icone: 0xF0450
                    girando: cal.carregando
                    onClicked: cal.atualizar()
                }

                // Sem conexão com o Google ainda
                Column {
                    anchors.top: tituloDia.bottom
                    anchors.topMargin: 30
                    width: parent.width
                    spacing: 12
                    visible: cal.dados.status === "sem-login"

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: String.fromCodePoint(0xF00ED)
                        color: Tema.primaria
                        font.family: Tema.icones
                        font.pixelSize: 44
                    }
                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: conectar.running
                            ? "Em Contas online, escolha Google e entre com sua conta. O calendário atualiza sozinho quando terminar."
                            : "Conecte sua conta Google para ver os eventos e as tarefas do dia."
                        color: Tema.alfa(Tema.texto, 0.8)
                        font.family: Tema.fonte
                        font.pixelSize: 13
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: cal.dados.status === "sem-login"
                        width: 170
                        height: 36
                        radius: 18
                        color: areaConectar.containsMouse ? Tema.primaria : Tema.alfa(Tema.primaria, 0.8)
                        Text {
                            anchors.centerIn: parent
                            text: conectar.running ? "Esperando o navegador…" : "Conectar Google"
                            color: Tema.fundo
                            font.family: Tema.fonte
                            font.pixelSize: 13
                            font.weight: Font.Bold
                        }
                        MouseArea {
                            id: areaConectar
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (!conectar.running) conectar.running = true
                        }
                    }
                }

                // Lista: eventos e tarefas
                ListView {
                    id: lista
                    anchors.top: tituloDia.bottom
                    anchors.topMargin: 10
                    anchors.bottom: rodape.top
                    anchors.bottomMargin: 8
                    width: parent.width
                    clip: true
                    spacing: 6
                    visible: cal.dados.status !== "sem-login"
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    readonly property string diaIso: cal.iso(cal.selecionado)
                    model: {
                        var itens = []
                        var ev = cal.eventosDo(diaIso)
                        var ta = cal.tarefasDo(diaIso)
                        if (ev.length) itens.push({ tipo: "secao", texto: "Eventos" })
                        ev.forEach(function (e) { itens.push({ tipo: "evento", e: e }) })
                        if (ta.length) itens.push({ tipo: "secao", texto: "Tarefas" })
                        ta.forEach(function (t) { itens.push({ tipo: "tarefa", t: t }) })
                        return itens
                    }

                    delegate: Loader {
                        required property var modelData
                        width: lista.width
                        sourceComponent: modelData.tipo === "secao" ? secao : modelData.tipo === "evento" ? evento : tarefa
                        property var item_: modelData
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: lista.count === 0 && !cal.carregando
                        text: cal.dados.status === "erro" && (cal.dados.eventos || []).length === 0
                            ? "" : "Nada marcado para este dia " + String.fromCodePoint(0xF0F5A)
                        color: Tema.apagado
                        font.family: Tema.fonte
                        font.pixelSize: 14
                    }
                }

                // Rodapé: atualizado / erro / abrir no navegador
                Item {
                    id: rodape
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 22
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - abrirGoogle.width - 10
                        elide: Text.ElideRight
                        text: cal.dados.status === "erro" ? String.fromCodePoint(0xF0026) + "  " + (cal.dados.erro || "erro")
                            : cal.dados.atualizado ? "atualizado às " + cal.dados.atualizado : ""
                        color: cal.dados.status === "erro" ? Tema.aviso : Tema.apagado
                        font.family: Tema.fonte
                        font.pixelSize: 11
                    }
                    Text {
                        id: abrirGoogle
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "abrir Google Agenda " + String.fromCodePoint(0xF03CC)
                        color: areaAbrir.containsMouse ? Tema.primaria : Tema.apagado
                        font.family: Tema.fonte
                        font.pixelSize: 11
                        MouseArea {
                            id: areaAbrir
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var d = cal.selecionado
                                Qt.openUrlExternally("https://calendar.google.com/calendar/r/day/" + d.getFullYear() + "/" + (d.getMonth() + 1) + "/" + d.getDate())
                                cal.aberto = false
                            }
                        }
                    }
                }
            }
        }
    }

    // 0 = aberto, 1 = fechado (animado)
    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    // ── Peças da lista ───────────────────────────────────────────────────
    Component {
        id: secao
        Text {
            text: parent.item_.texto.toUpperCase()
            topPadding: 6
            color: Tema.primaria
            font.family: Tema.fonte
            font.pixelSize: 11
            font.weight: Font.Bold
            font.letterSpacing: 1.2
        }
    }

    Component {
        id: evento
        Rectangle {
            readonly property var e: parent.item_.e
            width: parent.width
            height: colEv.implicitHeight + 16
            radius: 12
            color: areaEv.containsMouse ? Tema.alfa(Tema.texto, 0.09) : Tema.alfa(Tema.texto, 0.05)
            Rectangle {
                x: 8
                y: 8
                width: 4
                height: parent.height - 16
                radius: 2
                color: parent.e.cor
            }
            Column {
                id: colEv
                x: 22
                y: 8
                width: parent.width - 34
                spacing: 2
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: parent.parent.e.titulo
                    color: Tema.texto
                    font.family: Tema.fonte
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    readonly property var e: parent.parent.e
                    text: (e.diaTodo ? "Dia todo" : e.hora + " – " + e.horaFim)
                        + (e.local ? "  ·  " + e.local : "")
                        + (e.calendario ? "  ·  " + e.calendario : "")
                    color: Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 12
                }
            }
            MouseArea {
                id: areaEv
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: parent.e.link ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    var url = parent.e.meet || parent.e.link
                    if (url) {
                        Qt.openUrlExternally(url)
                        cal.aberto = false
                    }
                }
            }
        }
    }

    Component {
        id: tarefa
        Rectangle {
            id: linhaTarefa
            readonly property var t: parent.item_.t
            readonly property bool pronta: cal.feita(t)
            readonly property bool atrasada: !pronta && t.vence !== "" && t.vence < cal.hoje()
            width: parent.width
            height: colTa.implicitHeight + 16
            radius: 12
            color: areaTa.containsMouse ? Tema.alfa(Tema.texto, 0.09) : Tema.alfa(Tema.texto, 0.05)

            Rectangle {
                id: bolinha
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20
                radius: 10
                color: linhaTarefa.pronta ? Tema.primaria : "transparent"
                border.width: 2
                border.color: linhaTarefa.pronta ? Tema.primaria : linhaTarefa.atrasada ? Tema.aviso : Tema.apagado
                Text {
                    anchors.centerIn: parent
                    visible: linhaTarefa.pronta
                    text: String.fromCodePoint(0xF012C)
                    color: Tema.fundo
                    font.family: Tema.icones
                    font.pixelSize: 13
                }
            }
            Column {
                id: colTa
                x: 42
                y: 8
                width: parent.width - 54
                spacing: 2
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: linhaTarefa.t.titulo
                    color: linhaTarefa.pronta ? Tema.apagado : Tema.texto
                    font.strikeout: linhaTarefa.pronta
                    font.family: Tema.fonte
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    readonly property var t: linhaTarefa.t
                    visible: text !== ""
                    text: [linhaTarefa.atrasada ? "atrasada (" + t.vence.split("-").reverse().join("/") + ")" : t.vence === "" ? "sem data" : "",
                           t.listaNome, t.notas].filter(function (s) { return s }).join("  ·  ")
                    color: linhaTarefa.atrasada ? Tema.aviso : Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 12
                }
            }
            MouseArea {
                id: areaTa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: cal.alternarTarefa(linhaTarefa.t)
            }
        }
    }

    component Botao: Rectangle {
        id: b
        property int icone: 0
        property string texto: ""
        property bool girando: false
        signal clicked()
        height: 30
        width: texto !== "" ? rotulo.implicitWidth + 20 : 30
        radius: 15
        color: area.containsMouse ? Tema.alfa(Tema.texto, 0.12) : "transparent"
        Text {
            id: rotulo
            anchors.centerIn: parent
            text: b.texto !== "" ? b.texto : String.fromCodePoint(b.icone)
            color: Tema.texto
            font.family: b.texto !== "" ? Tema.fonte : Tema.icones
            font.pixelSize: b.texto !== "" ? 12 : 16
            font.weight: Font.DemiBold
            RotationAnimation on rotation {
                running: b.girando
                loops: Animation.Infinite
                from: 0
                to: 360
                duration: 900
                onStopped: rotulo.rotation = 0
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
}
