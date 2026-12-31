// Bluetooth (clique no ícone de bluetooth da barra): o conteúdo
// (BluetoothConteudo.qml) num painel no canto. Fecha com Esc, novo clique no
// ícone ou ao tirar o mouse. O mesmo conteúdo está no menu central (SUPER + Espaço).
//   quickshell -c shell ipc call bluetooth toggle
import QtQuick
import Quickshell
import Quickshell.Io

Painel {
    id: painel
    nome: "qs-bluetooth"
    largura: 380

    IpcHandler {
        target: "bluetooth"
        function toggle(): void { painel.alternar() }
        function abrir(): void { painel.abrir() }
        function fechar(): void { painel.fechar() }
    }

    BluetoothConteudo {
        width: parent.width
        ativo: painel.aberto
    }
}
