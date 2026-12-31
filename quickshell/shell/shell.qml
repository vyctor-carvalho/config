// Quickshell principal do Hyprland (iniciado em hypr/conf/autostart.lua):
//   Osd.qml          aviso de volume e brilho
//   Energia.qml      menu de energia (SUPER + X ou botão na barra)
//   Notificacoes.qml avisos e central de notificações (SUPER + SHIFT + N ou sino na barra)
//   Calendario.qml   mês + Google Agenda e Tarefas (SUPER + N ou relógio na barra)
//   Temas.qml        seletor de tema com prévia num terminal com Neovim (SUPER + T)
//   Wallpapers.qml   seletor de wallpaper com prévia na tela (SUPER + W)
//   Musica.qml       o que está tocando, controles pelo teclado (SUPER + M ou pílula de música)
//   Wifi.qml         Wi-Fi: rede conectada, redes por perto e senha (ícone de rede na barra)
//   Bluetooth.qml    dispositivos pareados e por perto, conectar e parear (ícone de bluetooth na barra)
//   Celular.qml      painel do celular pelo KDE Connect (pílula do celular na barra)
//   Monitores.qml    monitor principal e lado do outro monitor (SUPER + SHIFT + M)
//   Tokens.qml       tokens de acesso do GitHub/GitLab no chaveiro (ícone do git na barra)
//   Recorte.qml      seleção ajustável da área do print (SHIFT + Print, SUPER + SHIFT + P)
//   Lancador.qml     lançador no lugar do rofi: apps, janelas, comandos, arquivos, atalhos (SUPER + R / SUPER + F1)
// Cores em Tema.qml, gerado pelo comando `tema` (modelo em temas/modelos/quickshell.qml).
// Salvar qualquer arquivo daqui recarrega na hora.
import Quickshell

ShellRoot {
    Osd {}
    Energia {}
    Notificacoes {}
    Calendario {}
    Wallpapers {}
    Temas {}
    Lancador {}
    Celular {}
    Wifi {}
    Bluetooth {}
    Musica {}
    Monitores {}
    Tokens {}
    Recorte {}
}
