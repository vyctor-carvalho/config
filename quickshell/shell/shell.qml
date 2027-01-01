// Quickshell principal do Hyprland (iniciado em hypr/conf/autostart.lua):
//   Dock.qml         dock que aparece ao encostar o mouse embaixo (apps em dock_apps)
//   Barra.qml        barra do topo: data, janela, áreas, música, rede, volume, sistema... (SUPER + B oculta)
//   Central.qml      menu central com tudo da barra em blocos (SUPER + Espaço ou botão na barra)
//   Osd.qml          aviso de volume e brilho
//   Energia.qml      menu de energia (SUPER + X ou botão na barra)
//   Notificacoes.qml avisos e central de notificações (SUPER + SHIFT + N ou sino na barra)
//   Calendario.qml   mês + Google Agenda e Tarefas (SUPER + N ou relógio na barra)
//   Temas.qml        seletor de tema com prévia num terminal com Neovim (SUPER + T)
//   Wallpapers.qml   seletor de wallpaper com prévia na tela (SUPER + W)
//   Musica.qml       o que está tocando, controles pelo teclado (SUPER + M ou pílula de música)
//   Wifi.qml         Wi-Fi: rede conectada, redes por perto e senha (ícone de rede na barra)
//   Bluetooth.qml    dispositivos pareados e por perto, conectar e parear (ícone de bluetooth na barra)
//   Volume.qml       alto-falante, microfone e brilho (SUPER + A ou volume/brilho na barra)
//   Sistema.qml      bateria, memória, CPU e btop (memória, CPU ou bateria na barra)
//   Celular.qml      painel do celular pelo KDE Connect (pílula do celular na barra)
//   Monitores.qml    monitor principal e lado do outro monitor (SUPER + SHIFT + M)
//   Tokens.qml       tokens de acesso do GitHub/GitLab no chaveiro (ícone do git na barra)
//   Recorte.qml      seleção ajustável da área do print (SHIFT + Print, SUPER + SHIFT + P)
//   Atalhos.qml      lista de atalhos no canto, como o which-key (dois toques no SUPER)
//   Lancador.qml     lançador no lugar do rofi: apps, janelas, comandos, arquivos, atalhos (SUPER + R / SUPER + F1)
// Cada widget (Wi-Fi, Bluetooth, música, calendário, volume, sistema…) mora num
// XConteudo.qml, usado tanto no painel da barra (Painel.qml) quanto no menu central.
// Cores em Tema.qml, gerado pelo comando `tema` (modelo em temas/modelos/quickshell.qml).
// Salvar qualquer arquivo daqui recarrega na hora.
import Quickshell

ShellRoot {
    Osd {}
    Energia { id: energia }
    Notificacoes { id: notificacoes }
    Barra { notificacoes: notificacoes }
    Dock {}
    Central { notificacoes: notificacoes; energia: energia }
    Calendario {}
    Wallpapers {}
    Temas {}
    Lancador {}
    Atalhos {}
    Celular {}
    Wifi {}
    Bluetooth {}
    Volume {}
    Sistema {}
    Musica {}
    Monitores {}
    Tokens {}
    Recorte {}
}
