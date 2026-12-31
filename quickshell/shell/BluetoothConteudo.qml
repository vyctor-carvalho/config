// Conteúdo do Bluetooth: dispositivos pareados e os que estão por perto,
// conectar, desconectar e parear. Usado no painel da barra (Bluetooth.qml) e no
// menu central (Central.qml).
//   j/k ↑/↓  escolher     Enter  conectar / desconectar / parear
//   f  esquecer o pareado  r  procurar de novo   b  liga/desliga
// Dados direto do BlueZ (Quickshell.Bluetooth): nada de script nem consulta.
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Bluetooth

Item {
    id: bt

    // Na tela e com o teclado: procura dispositivos enquanto ligado
    property bool ativo: false
    implicitHeight: conteudo.implicitHeight
    focus: true
    onAtivoChanged: ativo ? iniciar() : procurar(false)
    Component.onCompleted: if (ativo) iniciar()
    Component.onDestruction: procurar(false)
    property int sel: 0
    property string aviso: ""
    property bool avisoErro: false
    // Dispositivo que está sendo pareado agora (para confiar e conectar ao terminar)
    property var pareando: null

    readonly property var adaptador: Bluetooth.defaultAdapter
    readonly property bool ligado: adaptador !== null && adaptador.enabled
    readonly property var todos: Bluetooth.devices.values

    // Pareados primeiro (conectados no topo); depois os novos que têm nome
    readonly property var meus: todos.filter(function (d) { return d.paired || d.bonded || d.connected })
        .sort(function (a, b) { return (b.connected - a.connected) || a.name.localeCompare(b.name) })
    readonly property var perto: todos.filter(function (d) { return !(d.paired || d.bonded || d.connected) && temNome(d) })
        .sort(function (a, b) { return a.name.localeCompare(b.name) })
    readonly property var lista: ligado ? meus.concat(perto) : []
    readonly property int conectados: meus.filter(function (d) { return d.connected }).length

    function temNome(d) {
        // Sem nome o BlueZ mostra o endereço (AA-BB-CC-…): não serve para escolher
        return d.name !== "" && !/^([0-9A-F]{2}[-:]){5}[0-9A-F]{2}$/i.test(d.name)
    }
    function iniciar() {
        aviso = ""
        sel = 0
        procurar(true)
    }
    // Só desliga a busca que o painel ligou (outro programa, como o KDE Connect,
    // pode estar procurando também)
    property bool minhaBusca: false
    function procurar(sim) {
        if (!adaptador || !adaptador.enabled) return
        if (sim && !adaptador.discovering) { adaptador.discovering = true; minhaBusca = true }
        else if (!sim && minhaBusca) { adaptador.discovering = false; minhaBusca = false }
    }
    function alternarRadio() {
        if (!adaptador) return
        adaptador.enabled = !adaptador.enabled
    }
    function avisar(t, erro) { aviso = t; avisoErro = !!erro; limparAviso.restart() }
    function ocupado(d) {
        return d.pairing || d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting
    }
    function acionar(d) {
        if (!d || ocupado(d)) return
        if (d.connected) d.disconnect()
        else if (d.paired || d.bonded) d.connect()
        else {
            pareando = d
            d.pair()
        }
    }
    function esquecer(d) {
        if (!d || !(d.paired || d.bonded)) return
        var nome = d.name
        d.forget()
        avisar("«" + nome + "» esquecido.", false)
    }
    function icone(d) {
        var i = d ? d.icon : ""
        var c = i.indexOf("headset") >= 0 ? 0xf02ce
            : i.indexOf("headphone") >= 0 ? 0xf02cb
            : i.indexOf("audio") >= 0 ? 0xf04c3
            : i.indexOf("mouse") >= 0 ? 0xf037d
            : i.indexOf("keyboard") >= 0 ? 0xf030c
            : i.indexOf("gaming") >= 0 ? 0xf0297
            : i.indexOf("phone") >= 0 ? 0xf011c
            : i.indexOf("computer") >= 0 ? 0xf0322
            : i.indexOf("video") >= 0 || i.indexOf("display") >= 0 ? 0xf0379
            : i.indexOf("watch") >= 0 ? 0xf0598
            : 0xf00af
        return String.fromCodePoint(c)
    }
    function situacao(d) {
        if (d.pairing) return "Pareando…"
        if (d.state === BluetoothDeviceState.Connecting) return "Conectando…"
        if (d.state === BluetoothDeviceState.Disconnecting) return "Desconectando…"
        var bateria = d.batteryAvailable ? " · bateria " + Math.round(d.battery * 100) + "%" : ""
        if (d.connected) return "Conectado" + bateria
        if (d.paired || d.bonded) return "Pareado · clique para conectar"
        return "Novo · clique para parear"
    }

    // Terminou de parear: confia (reconecta sozinho depois) e conecta
    Connections {
        target: bt.pareando
        ignoreUnknownSignals: true
        function onPairingChanged() {
            var d = bt.pareando
            if (!d || d.pairing) return
            bt.pareando = null
            if (d.paired || d.bonded) {
                d.trusted = true
                d.connect()
                bt.avisar("Pareado com «" + d.name + "».", false)
            } else {
                // Sem agente de PIN aqui: teclados e afins que pedem código não pareiam
                bt.avisar("Não deu para parear «" + d.name + "». Se ele pede PIN, use o blueman-manager.", true)
            }
        }
    }
    onListaChanged: sel = Math.max(0, Math.min(sel, lista.length - 1))
    // Ligou com o painel aberto: já procura
    onLigadoChanged: {
        if (!ligado) minhaBusca = false
        else if (ativo) procurar(true)
    }

    Timer { id: limparAviso; interval: 7000; onTriggered: bt.aviso = "" }

    Keys.onPressed: function (e) {
        var d = bt.lista[bt.sel]
        if (e.key === Qt.Key_J || e.key === Qt.Key_Down) bt.sel = Math.min(bt.sel + 1, bt.lista.length - 1)
        else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) bt.sel = Math.max(bt.sel - 1, 0)
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) bt.acionar(d)
        else if (e.key === Qt.Key_F) bt.esquecer(d)
        else if (e.key === Qt.Key_R) bt.procurar(true)
        else if (e.key === Qt.Key_B) bt.alternarRadio()
        else return
        e.accepted = true
    }

    Column {
        id: conteudo
        width: parent.width
        spacing: 12

        // ── Cabeçalho: ligado/desligado ──────────────────────────
        Row {
            width: parent.width
            spacing: 12
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String.fromCodePoint(!bt.ligado ? 0xf00b2 : bt.conectados > 0 ? 0xf00b1 : 0xf00af)
                color: bt.ligado ? Tema.primaria : Tema.apagado
                font.family: Tema.icones
                font.pixelSize: 24
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 36 - chave.width - 24
                Text { text: "Bluetooth"; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 17; font.weight: Font.Bold }
                Text {
                    text: !bt.adaptador ? "Sem adaptador"
                        : !bt.ligado ? "Desligado"
                        : (bt.conectados === 0 ? "Nada conectado" : bt.conectados === 1 ? "1 conectado" : bt.conectados + " conectados")
                          + (bt.adaptador.discovering ? " · procurando…" : "")
                    color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 11
                }
            }
            Rectangle {
                id: chave
                anchors.verticalCenter: parent.verticalCenter
                width: 44; height: 24; radius: 12
                color: bt.ligado ? Tema.primaria : Tema.alfa(Tema.texto, 0.15)
                Behavior on color { ColorAnimation { duration: 150 } }
                Rectangle {
                    width: 18; height: 18; radius: 9
                    y: 3
                    x: bt.ligado ? parent.width - width - 3 : 3
                    color: Tema.fundo
                    Behavior on x { NumberAnimation { duration: 150 } }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bt.alternarRadio()
                }
            }
        }

        // ── Dispositivos ─────────────────────────────────────────
        Flickable {
            id: rolagem
            visible: bt.lista.length > 0
            width: parent.width
            height: Math.min(colunaLista.implicitHeight, 380)
            contentHeight: colunaLista.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: colunaLista
                width: rolagem.width
                spacing: 4
                Repeater {
                    model: bt.lista
                    Column {
                        id: item
                        required property var modelData
                        required property int index
                        readonly property var d: modelData
                        readonly property bool escolhido: index === bt.sel
                        readonly property bool meu: d.paired || d.bonded || d.connected
                        // Título de seção antes do primeiro de cada grupo
                        readonly property bool comeca: index === 0 || index === bt.meus.length
                        width: colunaLista.width
                        spacing: 4
                        onEscolhidoChanged: if (escolhido) {
                            var y0 = y + linha.y
                            if (y0 < rolagem.contentY) rolagem.contentY = y0
                            else if (y0 + linha.height > rolagem.contentY + rolagem.height) rolagem.contentY = y0 + linha.height - rolagem.height
                        }
                        Text {
                            visible: item.comeca
                            text: item.meu ? "MEUS DISPOSITIVOS" : "POR PERTO"
                            color: Tema.alfa(Tema.apagado, 0.85)
                            font.family: Tema.fonte
                            font.pixelSize: 10
                            font.weight: Font.Bold
                            font.letterSpacing: 1
                            leftPadding: 4
                            topPadding: item.index === 0 ? 0 : 8
                        }
                        Rectangle {
                            id: linha
                            width: parent.width
                            height: 50
                            radius: 12
                            color: item.d.connected ? Tema.alfa(Tema.primaria, item.escolhido ? 0.2 : 0.12)
                                : item.escolhido ? Tema.alfa(Tema.primaria, 0.14)
                                : toque.containsMouse ? Tema.alfa(Tema.texto, 0.06) : "transparent"
                            border.width: item.escolhido ? 1 : 0
                            border.color: Tema.alfa(Tema.primaria, 0.5)
                            Text {
                                id: simbolo
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24
                                horizontalAlignment: Text.AlignHCenter
                                text: bt.icone(item.d)
                                color: item.d.connected ? Tema.primaria : Tema.texto
                                font.family: Tema.icones
                                font.pixelSize: 19
                            }
                            Column {
                                anchors.left: simbolo.right
                                anchors.leftMargin: 12
                                anchors.right: botoes.left
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Text {
                                    width: parent.width
                                    text: item.d.name
                                    color: Tema.texto
                                    font.family: Tema.fonte
                                    font.pixelSize: 13
                                    font.weight: item.d.connected ? Font.Bold : Font.Normal
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: bt.situacao(item.d)
                                    color: bt.ocupado(item.d) ? Tema.secundaria : Tema.apagado
                                    font.family: Tema.fonte
                                    font.pixelSize: 10
                                    elide: Text.ElideRight
                                }
                            }
                            MouseArea {
                                id: toque
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { bt.sel = item.index; bt.acionar(item.d) }
                            }
                            // Esquecer (só nos pareados, aparece com o mouse em cima ou escolhido)
                            Row {
                                id: botoes
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                Rectangle {
                                    visible: item.meu && (toque.containsMouse || toqueEsquecer.containsMouse || item.escolhido)
                                    width: 32; height: 32; radius: 10
                                    color: toqueEsquecer.containsMouse ? Tema.alfa(Tema.critico, 0.22) : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: String.fromCodePoint(0xf0a7a)
                                        color: toqueEsquecer.containsMouse ? Tema.critico : Tema.apagado
                                        font.family: Tema.icones
                                        font.pixelSize: 15
                                    }
                                    MouseArea {
                                        id: toqueEsquecer
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: bt.esquecer(item.d)
                                    }
                                    ToolTip.visible: toqueEsquecer.containsMouse
                                    ToolTip.delay: 600
                                    ToolTip.text: "Esquecer (f)"
                                }
                            }
                        }
                    }
                }
            }
        }

        Text {
            visible: bt.ligado && bt.lista.length === 0
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: bt.adaptador && bt.adaptador.discovering ? "Procurando dispositivos…" : "Nenhum dispositivo"
            color: Tema.apagado; font.family: Tema.fonte; font.pixelSize: 12
            topPadding: 6; bottomPadding: 6
        }

        Text {
            visible: bt.aviso !== ""
            width: parent.width
            text: bt.aviso
            color: bt.avisoErro ? Tema.critico : Tema.secundaria
            font.family: Tema.fonte
            font.pixelSize: 12
            wrapMode: Text.Wrap
        }

        Text {
            width: parent.width
            text: "j/k · Enter conectar/parear · f esquecer · r procurar · b liga/desliga"
            color: Tema.alfa(Tema.apagado, 0.8)
            font.family: Tema.fonte
            font.pixelSize: 10
            wrapMode: Text.Wrap
        }
    }
}
