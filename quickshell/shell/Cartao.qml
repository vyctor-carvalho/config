// Uma notificação: ícone, app, título, texto, imagem e botões de ação.
// Usado nos avisos do canto (popup) e na central.
// Começa recolhida; a seta (ou Espaço na central) expande e mostra a
// imagem grande (thumbnail do YouTube, foto do WhatsApp...) e os botões.
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Rectangle {
    id: cartao

    required property var notificacao
    property bool popup: false
    property string hora: "" // quando chegou
    property bool expandido: false
    property bool selecionado: false // escolhida pelo teclado na central
    signal fechou() // popup: some da tela, mas fica na central
    signal alternar() // pediu para recolher/expandir (a seta)

    readonly property bool critica: notificacao && notificacao.urgency === NotificationUrgency.Critical
    // O notify-send -i <arquivo> chega como imagem, igual a uma foto (o print usa).
    // Com o hint x-icone (ex.: aviso do token copiado) a imagem vai no quadradinho do ícone
    readonly property bool imagemEhIcone: notificacao && notificacao.hints["x-icone"] === true
    readonly property bool temImagem: notificacao && notificacao.image !== "" && !imagemEhIcone
    readonly property bool mostraImagem: temImagem && expandido
    // vale a pena a seta: tem imagem, botões ou texto que não cabe recolhido
    readonly property bool recolhivel: temImagem || repetidor.count > 0
                                       || (notificacao && notificacao.body.length > 90)
    readonly property string iconeApp: {
        if (!notificacao) return ""
        // a imagem vai grande embaixo; o quadradinho fica com o ícone do app
        if (temImagem && !mostraImagem) return notificacao.image
        var ic = notificacao.appIcon
        if (ic === "" && imagemEhIcone) return notificacao.image
        if (ic === "") return ""
        if (ic.startsWith("/") || ic.startsWith("file://")) return ic
        return Quickshell.iconPath(ic, true)
    }

    width: parent ? parent.width : 360
    implicitHeight: conteudo.implicitHeight + 28
    radius: 16
    color: selecionado ? Tema.alfa(Tema.primaria, 0.12) : Tema.alfa(Tema.fundo, popup ? 0.92 : 0.75)
    border.width: selecionado ? 2 : 1
    border.color: critica ? Tema.critico
                : selecionado ? Tema.primaria
                : Tema.alfa(Tema.primaria, hover.hovered ? 0.7 : 0.3)
    Behavior on color { ColorAnimation { duration: 120 } }
    Behavior on border.color { ColorAnimation { duration: 150 } }

    HoverHandler { id: hover }

    // Clique no cartão: ação padrão do app (se houver) ou fecha o popup
    TapHandler {
        onTapped: {
            var acoes = cartao.notificacao.actions
            for (var i = 0; i < acoes.length; i++) {
                if (acoes[i].identifier === "default") {
                    acoes[i].invoke()
                    return
                }
            }
            if (cartao.popup) cartao.fechou()
        }
    }

    Row {
        id: conteudo
        x: 14
        y: 14
        width: parent.width - 28
        spacing: 12

        // Ícone ou imagem do app: opcional, sem ela o texto ocupa o espaço
        Rectangle {
            id: caixaIcone
            visible: cartao.iconeApp !== "" && icone.status === Image.Ready
            width: 40
            height: 40
            radius: 12
            color: Tema.alfa(Tema.primaria, 0.15)
            Image {
                id: icone
                anchors.fill: parent
                anchors.margins: 4
                source: cartao.iconeApp
                sourceSize: Qt.size(64, 64)
                fillMode: Image.PreserveAspectFit
            }
        }

        Column {
            width: parent.width - (caixaIcone.visible ? 52 : 0)
            spacing: 3

            Item {
                width: parent.width
                height: app.height
                Text {
                    id: app
                    width: parent.width - 60
                    elide: Text.ElideRight
                    text: cartao.notificacao ? cartao.notificacao.appName : ""
                    color: cartao.critica ? Tema.critico : Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                Text {
                    id: quando
                    anchors.right: seta.left
                    anchors.rightMargin: 8
                    text: cartao.hora
                    color: Tema.apagado
                    font.family: Tema.fonte
                    font.pixelSize: 11
                }
                // Seta: recolhe (▾ para expandir) ou expande (▴ para recolher)
                Text {
                    id: seta
                    anchors.right: fechar.left
                    anchors.rightMargin: cartao.recolhivel ? 10 : 0
                    width: cartao.recolhivel ? implicitWidth : 0
                    visible: cartao.recolhivel
                    text: String.fromCodePoint(cartao.expandido ? 0xF0143 : 0xF0140)
                    color: areaSeta.containsMouse ? Tema.primaria : Tema.apagado
                    font.family: Tema.icones
                    font.pixelSize: 14
                    MouseArea {
                        id: areaSeta
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: cartao.alternar()
                    }
                }
                // X: no popup só esconde; na central apaga de vez
                Text {
                    id: fechar
                    anchors.right: parent.right
                    text: String.fromCodePoint(0xF0156)
                    color: areaX.containsMouse ? Tema.primaria : Tema.apagado
                    font.family: Tema.icones
                    font.pixelSize: 14
                    MouseArea {
                        id: areaX
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: cartao.popup ? cartao.fechou() : cartao.notificacao.dismiss()
                    }
                }
            }

            Text {
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: cartao.notificacao ? cartao.notificacao.summary : ""
                color: Tema.texto
                font.family: Tema.fonte
                font.pixelSize: 14
                font.weight: Font.Bold
            }
            Text {
                width: parent.width
                visible: text !== ""
                wrapMode: Text.Wrap
                maximumLineCount: !cartao.expandido ? 2 : cartao.popup ? 4 : 12
                elide: Text.ElideRight
                textFormat: Text.StyledText
                // o KDE Connect manda quebras de linha do WhatsApp escapadas (&lt;br/&gt;)
                text: cartao.notificacao ? cartao.notificacao.body.replace(/&lt;br\s*\/?&gt;/g, "<br>") : ""
                color: Tema.alfa(Tema.texto, 0.8)
                linkColor: Tema.primaria
                font.family: Tema.fonte
                font.pixelSize: 13
                onLinkActivated: function (link) { Qt.openUrlExternally(link) }
            }

            // Imagem grande (thumbnail): só expandida
            Rectangle {
                width: parent.width
                height: visible ? Math.min(180, Math.max(60, imagem.implicitHeight * width / Math.max(1, imagem.implicitWidth))) : 0
                visible: cartao.mostraImagem && imagem.status === Image.Ready
                radius: 10
                color: Tema.alfa(Tema.texto, 0.05)
                clip: true
                Image {
                    id: imagem
                    anchors.fill: parent
                    source: cartao.mostraImagem ? cartao.notificacao.image : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                    mipmap: true
                }
            }

            // Botões de ação (menos o "default", que é o clique no cartão)
            Flow {
                width: parent.width
                spacing: 6
                topPadding: visible ? 6 : 0
                visible: repetidor.count > 0 && cartao.expandido
                Repeater {
                    id: repetidor
                    model: cartao.notificacao
                        ? cartao.notificacao.actions.filter(function (a) { return a.identifier !== "default" })
                        : []
                    Rectangle {
                        required property var modelData
                        height: 28
                        width: rotulo.implicitWidth + 24
                        radius: 14
                        color: areaAcao.containsMouse ? Tema.alfa(Tema.primaria, 0.35) : Tema.alfa(Tema.primaria, 0.15)
                        Text {
                            id: rotulo
                            anchors.centerIn: parent
                            text: parent.modelData.text
                            color: Tema.texto
                            font.family: Tema.fonte
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            id: areaAcao
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: parent.modelData.invoke()
                        }
                    }
                }
            }
        }
    }
}
