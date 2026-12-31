// Wi-Fi (clique no ícone de rede da barra): o conteúdo (WifiConteudo.qml) num
// painel no canto. Fecha com Esc, novo clique no ícone ou ao tirar o mouse
// (menos digitando a senha). O mesmo conteúdo está no menu central (SUPER + Espaço).
//   quickshell -c shell ipc call wifi toggle
import QtQuick
import Quickshell
import Quickshell.Io

Painel {
    id: painel
    nome: "qs-wifi"
    largura: 380
    fechaAoSair: !wifi.digitandoSenha

    IpcHandler {
        target: "wifi"
        function toggle(): void { painel.alternar() }
        function abrir(): void { painel.abrir() }
        function fechar(): void { painel.fechar() }
    }

    WifiConteudo {
        id: wifi
        width: parent.width
        ativo: painel.aberto
    }
}
