// O que está tocando (SUPER + M ou clique na pílula de música da barra): o
// conteúdo (MusicaConteudo.qml) num painel embaixo da pílula. Fecha com Esc/q,
// novo clique na pílula ou ao tirar o mouse (depois de ter passado por ele).
// O mesmo conteúdo está no menu central (SUPER + Espaço).
//   quickshell -c shell ipc call musica toggle | tocarPausar | proxima | anterior
import QtQuick
import Quickshell
import Quickshell.Io

Painel {
    id: painel
    nome: "qs-musica"
    largura: 420
    margemDireita: 330

    IpcHandler {
        target: "musica"
        function toggle(): void { painel.alternar() }
        function abrir(): void { painel.abrir() }
        function fechar(): void { painel.fechar() }
        function tocarPausar(): void { musica.tocarPausar() }
        function proxima(): void { musica.proxima() }
        function anterior(): void { musica.anterior() }
    }

    MusicaConteudo {
        id: musica
        width: parent.width
        ativo: painel.aberto
    }
}
