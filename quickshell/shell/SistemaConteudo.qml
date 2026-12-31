// Conteúdo do sistema: bateria, memória e CPU em linhas, com o texto de cada um,
// e o btop. Usado no painel (Sistema.qml, clique em memória/CPU/bateria na barra)
// e no menu central (Central.qml).
//   b ou Enter  abre o btop
import QtQuick
import Quickshell

Item {
    id: sis

    property bool ativo: false
    signal abriuBtop()
    implicitHeight: conteudo.implicitHeight
    focus: true

    Recursos { id: rec; ativo: sis.ativo }

    function btop() {
        Quickshell.execDetached(["ghostty", "--title=btop", "-e", "btop"])
        abriuBtop()
    }

    Keys.onPressed: function (e) {
        if (e.key === Qt.Key_B || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) sis.btop()
        else return
        e.accepted = true
    }

    Column {
        id: conteudo
        width: parent.width
        spacing: 16

        Linha {
            visible: rec.temBateria
            icone: rec.carregando ? 0xf0084 : rec.bateria >= 90 ? 0xf0079 : rec.bateria >= 70 ? 0xf0080
                 : rec.bateria >= 50 ? 0xf007e : rec.bateria >= 30 ? 0xf007c : rec.bateria >= 10 ? 0xf007a : 0xf008e
            titulo: "Bateria"
            detalhe: rec.situacaoBateria
            valor: rec.bateria
            cor: rec.bateria <= 10 && !rec.carregando ? Tema.critico : rec.bateria <= 20 && !rec.carregando ? Tema.aviso : Tema.secundaria
        }
        Linha {
            icone: 0xf035b
            titulo: "Memória"
            detalhe: rec.gb(rec.memUsada) + " de " + rec.gb(rec.memTotal) + " · " + rec.gb(rec.memLivre) + " livres"
            valor: rec.mem
            cor: rec.mem >= 90 ? Tema.critico : Tema.terciaria
        }
        Linha {
            icone: 0xf0ee0
            titulo: "CPU"
            detalhe: Math.round(rec.cpu) + "% em uso" + (rec.nucleos > 0 ? " · " + rec.nucleos + " núcleos" : "")
            valor: rec.cpu
            cor: rec.cpu >= 90 ? Tema.critico : Tema.primaria
        }

        // btop
        Rectangle {
            width: parent.width
            height: 38
            radius: 12
            color: toqueBtop.containsMouse ? Tema.alfa(Tema.primaria, 0.25) : Tema.alfa(Tema.primaria, 0.12)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.4)
            Row {
                anchors.centerIn: parent
                spacing: 8
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(0xf012a)
                    color: Tema.primaria
                    font.family: Tema.icones
                    font.pixelSize: 16
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Abrir o btop"
                    color: Tema.texto
                    font.family: Tema.fonte
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "b"
                    color: Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 11
                }
            }
            MouseArea {
                id: toqueBtop
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sis.btop()
            }
        }
    }

    component Linha: Column {
        id: l
        property int icone: 0
        property string titulo: ""
        property string detalhe: ""
        property real valor: 0 // 0-100
        property color cor: Tema.primaria
        width: parent.width
        spacing: 7
        Item {
            width: parent.width
            height: 34
            Text {
                id: ic
                anchors.verticalCenter: parent.verticalCenter
                width: 26
                text: String.fromCodePoint(l.icone)
                color: l.cor
                font.family: Tema.icones
                font.pixelSize: 20
            }
            Column {
                anchors.left: ic.right
                anchors.leftMargin: 10
                anchors.right: pct.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                Text { text: l.titulo; color: Tema.texto; font.family: Tema.fonte; font.pixelSize: 13; font.weight: Font.Bold }
                Text {
                    width: parent.width
                    text: l.detalhe
                    color: Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 11
                    elide: Text.ElideRight
                }
            }
            Text {
                id: pct
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: Math.round(l.valor) + "%"
                color: Tema.texto
                font.family: Tema.fonte
                font.pixelSize: 15
                font.weight: Font.Bold
            }
        }
        Rectangle {
            width: parent.width
            height: 6
            radius: 3
            color: Tema.alfa(Tema.texto, 0.08)
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, l.valor / 100))
                height: parent.height
                radius: 3
                color: l.cor
                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
            }
        }
    }
}
