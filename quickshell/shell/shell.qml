// Quickshell principal do Hyprland (iniciado em hypr/conf/autostart.lua):
//   Osd.qml          aviso de volume e brilho
//   Energia.qml      menu de energia (SUPER + X ou botão na barra)
//   Notificacoes.qml avisos e central de notificações (SUPER + SHIFT + N ou sino na barra)
//   Calendario.qml   mês + Google Agenda e Tarefas (SUPER + N ou relógio na barra)
//   Wallpapers.qml   seletor de wallpaper com prévia na tela (SUPER + W)
// Cores em Tema.qml, gerado pelo comando `tema` (modelo em temas/modelos/quickshell.qml).
// Salvar qualquer arquivo daqui recarrega na hora.
import Quickshell

ShellRoot {
    Osd {}
    Energia {}
    Notificacoes {}
    Calendario {}
    Wallpapers {}
}
