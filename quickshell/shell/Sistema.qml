// Sistema (clique em memória, CPU ou bateria na barra): o conteúdo
// (SistemaConteudo.qml) num painel no canto, com bateria, memória, CPU e o btop.
// Fecha com Esc/q, novo clique ou ao tirar o mouse. O mesmo conteúdo está no
// menu central (SUPER + Espaço).
//   quickshell -c shell ipc call sistema toggle
import QtQuick
import Quickshell
import Quickshell.Io

Painel {
    id: painel
    nome: "qs-sistema"
    largura: 360
    margemDireita: 60

    IpcHandler {
        target: "sistema"
        function toggle(): void { painel.alternar() }
        function abrir(): void { painel.abrir() }
        function fechar(): void { painel.fechar() }
    }

    SistemaConteudo {
        width: parent.width
        ativo: painel.aberto
        onAbriuBtop: painel.fechar()
    }
}
