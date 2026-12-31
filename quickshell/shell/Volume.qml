// Volume (SUPER + A ou clique no volume/brilho da barra): o conteúdo
// (VolumeConteudo.qml) num painel no canto, com alto-falante, microfone e brilho.
// Fecha com Esc/q, novo clique ou ao tirar o mouse. O mesmo conteúdo está no
// menu central (SUPER + Espaço).
//   quickshell -c shell ipc call volume toggle | abrir | microfone | brilho
import QtQuick
import Quickshell
import Quickshell.Io

Painel {
    id: painel
    nome: "qs-volume"
    largura: 360
    margemDireita: 200

    // Abre já na barra pedida (o brilho da barra abre no brilho)
    function abrirEm(i) {
        if (painel.aberto && volume.sel === i) { painel.fechar(); return }
        volume.sel = i
        if (!painel.aberto) painel.abrir()
    }

    IpcHandler {
        target: "volume"
        function toggle(): void { painel.aberto ? painel.fechar() : painel.abrirEm(0) }
        function abrir(): void { painel.abrirEm(0) }
        function fechar(): void { painel.fechar() }
        function microfone(): void { painel.abrirEm(1) }
        function brilho(): void { painel.abrirEm(2) }
    }

    VolumeConteudo {
        id: volume
        width: parent.width
        ativo: painel.aberto
    }
}
