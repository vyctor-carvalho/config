// Moldura dos painéis que abrem pela barra (Wi-Fi, Bluetooth, música, volume,
// sistema…): janela no canto, animação de entrada, Esc/q fecham, e fecha ao
// tirar o mouse (0,5 s, só se o mouse chegou a entrar; voltar a tempo cancela).
// O conteúdo vai dentro e recebe o teclado primeiro; o que ele não usar sobe
// para cá. O mesmo conteúdo aparece no menu central (Central.qml).
//   Painel { id: p; largura: 380; XConteudo { width: parent.width; ativo: p.aberto } }
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    id: p

    property bool aberto: false
    property bool mouseEntrou: false
    property string nome: "qs-painel"
    property int largura: 380
    property int margemTopo: 3
    property int margemDireita: 12
    property bool esquerda: false   // ancora à esquerda (margemDireita vira margem esquerda)
    property int margem: 18          // espaço entre a borda e o conteúdo
    property bool fechaAoSair: true  // o conteúdo pode segurar (ex.: digitando senha)
    default property alias conteudo: escopo.data

    signal abriu()

    function abrir() { mouseEntrou = false; aberto = true; abriu() }
    // Só um painel por vez; posição abaixo do item da barra (Paineis.qml)
    onAbertoChanged: aberto ? Paineis.abriu(nome) : Paineis.fechou(nome)
    Connections {
        target: Paineis
        function onAbertoChanged() { if (p.aberto && Paineis.aberto !== p.nome) p.fechar() }
    }
    function fechar() { aberto = false }
    function alternar() { aberto ? fechar() : abrir() }

    property real saida: aberto ? 0 : 1
    Behavior on saida { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

    PanelWindow {
        visible: p.aberto || p.saida < 1
        id: janelaPainel
        anchors { top: true; left: true }
        readonly property int tela: screen ? screen.width : 0
        margins {
            top: p.margemTopo
            left: Paineis.posicao(p.nome, p.largura, janelaPainel.tela,
                                   p.esquerda ? p.margemDireita : janelaPainel.tela - p.largura - p.margemDireita)
        }
        implicitWidth: p.largura
        implicitHeight: caixa.implicitHeight
        exclusiveZone: 0
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: p.nome
        // Sob demanda: recebe o teclado ao abrir sem prender o mouse (o clique na
        // barra fecha). Fixo enquanto a janela existe (trocar prendia o teclado)
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

        Rectangle {
            id: caixa
            width: parent.width
            implicitHeight: (escopo.children.length > 0 ? escopo.children[0].implicitHeight : 0) + p.margem * 2
            y: -p.saida * 24
            opacity: 1 - p.saida
            radius: 20
            color: Tema.alfa(Tema.fundo, 0.985)
            border.width: 1
            border.color: Tema.alfa(Tema.primaria, 0.35)

            HoverHandler {
                onHoveredChanged: {
                    if (hovered) { p.mouseEntrou = true; fecharAoSair.stop() }
                    else if (p.mouseEntrou && p.aberto && p.fechaAoSair) fecharAoSair.restart()
                }
            }
            Timer { id: fecharAoSair; interval: 500; onTriggered: p.fechar() }

            FocusScope {
                id: escopo
                x: p.margem; y: p.margem
                width: parent.width - p.margem * 2
                height: parent.height - p.margem * 2
                focus: p.aberto
                Keys.onPressed: function (e) {
                    if (!p.aberto) { e.accepted = true; return } // saindo da tela
                    if (e.key === Qt.Key_Escape || e.key === Qt.Key_Q) { p.fechar(); e.accepted = true }
                }
            }
        }
    }
}
