// Conteúdo da central de notificações: cabeçalho com "não perturbe" e "limpar
// tudo", a lista (mais nova em cima) e as dicas. O estado mora no
// Notificacoes.qml (o servidor): passe-o em `nt`. Usado na central que
// desliza da direita e no menu central (Central.qml).
//   j/k ou ↑↓  anda    g/G  primeira/última    Espaço  recolhe/expande
//   e  recolhe/expande todas    Enter  abre (ação do app)
//   x ou Delete  apaga    Shift + X ou Shift + Delete  apaga todas
import QtQuick
import QtQuick.Controls
import Quickshell

Item {
    id: nc

    required property var nt
    property bool botaoFechar: true
    signal pediuFechar()
    focus: true

    Connections {
        target: nc.nt
        function onSelChanged() { listaView.positionViewAtIndex(nc.nt.sel, ListView.Contain) }
    }

    Keys.onPressed: function (e) {
        var shift = e.modifiers & Qt.ShiftModifier
        var n = nt.lista[nt.sel]
        if (e.key === Qt.Key_J || e.key === Qt.Key_Down) nt.mover(1)
        else if (e.key === Qt.Key_K || e.key === Qt.Key_Up) nt.mover(-1)
        else if (e.key === Qt.Key_G && !shift || e.key === Qt.Key_Home) nt.sel = 0
        else if (e.key === Qt.Key_G || e.key === Qt.Key_End) nt.sel = Math.max(0, nt.lista.length - 1)
        else if (e.key === Qt.Key_Space) { if (n) nt.alternar(n) }
        else if (e.key === Qt.Key_E) nt.alternarTodas()
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) nt.abrirEscolhida()
        else if ((e.key === Qt.Key_X || e.key === Qt.Key_Delete) && shift) nt.limpar()
        else if (e.key === Qt.Key_X || e.key === Qt.Key_Delete) nt.apagarEscolhida()
        else return
        e.accepted = true
    }

    // Cabeçalho
    Item {
        id: topo
        x: 18
        y: 16
        width: parent.width - 36
        height: 36

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Notificações"
            color: Tema.texto
            font.family: Tema.fonte
            font.pixelSize: 20
            font.weight: Font.Bold
        }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            BotaoTopo {
                icone: nt.naoPerturbe ? 0xF009B : 0xF009A
                ligado: nt.naoPerturbe
                dica: nt.naoPerturbe ? "Não perturbe: ligado" : "Não perturbe: desligado"
                onClicked: nt.naoPerturbe = !nt.naoPerturbe
            }
            BotaoTopo {
                icone: 0xF0A79
                dica: "Limpar tudo"
                onClicked: nt.limpar()
            }
            BotaoTopo {
                visible: nc.botaoFechar
                icone: 0xF0156
                dica: "Fechar (Esc)"
                onClicked: nc.pediuFechar()
            }
        }
    }

    // Lista
    ListView {
        id: listaView
        anchors {
            top: topo.bottom; topMargin: 14
            bottom: dicas.top; bottomMargin: 10
            left: parent.left; leftMargin: 14
            right: parent.right; rightMargin: 14
        }
        clip: true
        spacing: 8
        model: nt.lista
        delegate: Cartao {
            required property var modelData
            required property int index
            width: listaView.width
            notificacao: modelData
            hora: nt.chegada[modelData.id] || ""
            expandido: nt.expandida(modelData)
            selecionado: index === nt.sel
            onAlternar: nt.alternar(modelData)
        }
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
    }

    Text {
        id: dicas
        anchors { bottom: parent.bottom; bottomMargin: 12; horizontalCenter: parent.horizontalCenter }
        text: "j/k anda · Espaço expande · e todas · x apaga · ⇧X apaga todas · Enter abre"
        color: Tema.alfa(Tema.apagado, 0.85)
        font.family: Tema.fonte
        font.pixelSize: 10
    }

    // Vazia
    Column {
        anchors.centerIn: parent
        visible: nt.guardadas.length === 0
        spacing: 10
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: String.fromCodePoint(0xF009C)
            color: Tema.alfa(Tema.primaria, 0.6)
            font.family: Tema.icones
            font.pixelSize: 52
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Nada por aqui"
            color: Tema.apagado
            font.family: Tema.fonte
            font.pixelSize: 15
        }
    }

    component BotaoTopo: Rectangle {
        id: b
        property int icone: 0
        property bool ligado: false
        property string dica: ""
        signal clicked()
        width: 34
        height: 34
        radius: 17
        color: ligado ? Tema.alfa(Tema.primaria, 0.3) : area.containsMouse ? Tema.alfa(Tema.texto, 0.12) : "transparent"
        Text {
            anchors.centerIn: parent
            text: String.fromCodePoint(b.icone)
            color: b.ligado ? Tema.primaria : Tema.texto
            font.family: Tema.icones
            font.pixelSize: 16
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: b.clicked()
        }
        ToolTip.visible: area.containsMouse && dica !== ""
        ToolTip.text: dica
        ToolTip.delay: 500
    }
}
