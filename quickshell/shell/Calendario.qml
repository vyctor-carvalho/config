// Calendário (clique no relógio da barra ou SUPER + N): o conteúdo
// (CalendarioConteudo.qml) num painel no canto esquerdo. Fecha com Esc/q, novo
// clique no relógio ou ao tirar o mouse. O mesmo conteúdo está no menu central
// (SUPER + Espaço).
//   quickshell -c shell ipc call calendario toggle
import QtQuick
import Quickshell
import Quickshell.Io

Painel {
    id: painel
    nome: "qs-calendario"
    largura: 760
    esquerda: true
    margemDireita: 8
    margem: 0

    IpcHandler {
        target: "calendario"
        function toggle(): void { painel.alternar() }
        function abrir(): void { painel.abrir() }
        function fechar(): void { painel.fechar() }
    }

    CalendarioConteudo {
        width: parent.width
        ativo: painel.aberto
        onAbriuLink: painel.fechar()
    }
}
