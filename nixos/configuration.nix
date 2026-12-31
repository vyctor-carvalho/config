# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

{ config, lib, pkgs, ambiente, ... }:

let
  # Usuário da máquina: a conta sai daqui
  usuario = "vyctor";

  # Ambiente desta máquina (home|work): vem do flake.nix, que tem uma versão para
  # cada um; o nixos/rebuild escolhe pelo `ambiente` (ambiente/atual, fora do git).
  trabalho = ambiente == "work";

  # Plugins de fora do oh-my-zsh usados no zsh/.zshrc, no formato que ele
  # procura em $ZSH_CUSTOM/plugins/<nome>/<nome>.plugin.zsh
  omz-custom = pkgs.runCommand "oh-my-zsh-custom" { } ''
    mkdir -p $out/plugins/zsh-autosuggestions $out/plugins/zsh-syntax-highlighting
    echo "source ${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh" \
      > $out/plugins/zsh-autosuggestions/zsh-autosuggestions.plugin.zsh
    echo "source ${pkgs.zsh-syntax-highlighting}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" \
      > $out/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.plugin.zsh
  '';

  # Tela de login no estilo da WACK - Sonoma Lockscreen (modo clássico) do
  # GNOME no Ubuntu: tema em nixos/sddm/wack, wallpapers de ../wallpapers.
  # Wallpaper sorteado; no work, das 17:00 às 06:00 usa a imagem da noite
  # (mesma regra de hypr/scripts/lockscreen).
  sddm-wack = pkgs.runCommand "sddm-wack-theme" { } ''
    tema=$out/share/sddm/themes/wack
    mkdir -p $tema/wallpapers
    cp ${./sddm/wack}/* $tema/
    cp ${../wallpapers}/* $tema/wallpapers/

    noite=dark-starry-sky-stars-4k-9m-3840x2160.jpeg
    dia=$(cd $tema/wallpapers && ls | grep -v -x "$noite" | paste -sd '|')
    cat > $tema/theme.conf <<EOF
    [General]
    Font=Ubuntu Sans
    Locale=pt_BR
    Ambiente=${ambiente}
    Night=$noite
    Day=$dia
    EOF
  '';
in
{
  # O hardware (nixos/hardware/nixos-btw.nix) entra pelo flake.nix

  # Use the systemd-boot EFI boot loader.
  boot.loader.systemd-boot.enable = true;
  # Mostra no máximo 5 gerações no menu de boot
  boot.loader.systemd-boot.configurationLimit = 5;
  boot.loader.efi.canTouchEfiVariables = true;

  # Limpeza automática de gerações antigas e do /nix/store
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 7d";
  };
  nix.settings.auto-optimise-store = true;

  networking.hostName = "nixos-btw"; # Define your hostname.

  # Configure network connections interactively with nmcli or nmtui.
  networking.networkmanager.enable = true;

  # Set your time zone.
  time.timeZone = "America/Belem";

  # Servidores NTP por IP: funcionam mesmo com o relógio errado no boot.
  # (Quando a bateria zera, o RTC volta para 2016; aí o DNS-over-TLS falha
  # porque os certificados "ainda não são válidos" e o NTP por nome não resolve.)
  networking.timeServers = [
    "200.160.7.186"    # a.st1.ntp.br
    "201.49.148.135"   # b.st1.ntp.br
    "162.159.200.1"    # Cloudflare
    "162.159.200.123"  # Cloudflare
  ];

  # Configure network proxy if necessary
  # networking.proxy.default = "http://user:password@proxy:port/";
  # networking.proxy.noProxy = "127.0.0.1,localhost,internal.domain";

  networking.nameservers = [
    "94.140.14.14#dns.adguard-dns.com"
    "94.140.15.15#dns.adguard-dns.com"
  ];

  services.resolved = {
    enable = true;

    settings.Resolve = {
      DNSOverTLS = "true";
      Domains = [ "~." ];
    };
 };

  # Select internationalisation properties.
  i18n.defaultLocale = "pt_BR.UTF-8";
  i18n.extraLocaleSettings = {
        LC_ADDRESS = "pt_BR.UTF-8";
        LC_IDENTIFICATION = "pt_BR.UTF-8";
        LC_MEASUREMENT = "pt_BR.UTF-8";
        LC_MONETARY = "pt_BR.UTF-8";
        LC_NAME = "pt_BR.UTF-8";
        LC_NUMERIC = "pt_BR.UTF-8";
        LC_PAPER = "pt_BR.UTF-8";
        LC_TELEPHONE = "pt_BR.UTF-8";
        LC_TIME = "pt_BR.UTF-8";
  };
  console = {
    keyMap = "br_abnt2";
  };

  # environment.sessionVariables = {
  #    GTK_IM_MODULE = "simple";
  # };

 
  # X11 habilitado para o greeter do SDDM (mouse funciona corretamente no X11)
  services.xserver.enable = true;

  # Na tela de login (X11): em home o monitor apaga sozinho (padrão do Xorg,
  # 10 min); no work, nunca
  services.xserver.serverFlagsSection = lib.optionalString trabalho ''
    Option "BlankTime" "0"
    Option "StandbyTime" "0"
    Option "SuspendTime" "0"
    Option "OffTime" "0"
  '';

  # Configure keymap in X11 (também vale para a tela de login)
  services.xserver.xkb = {
    layout = "br";
    variant = "abnt2";
  };
  # services.xserver.xkb.options = "eurosign:e,caps:escape";

  # Enable CUPS to print documents.
  # services.printing.enable = true;

  # Enable sound.
  # services.pulseaudio.enable = true;
  # OR
  services.pipewire = {
    enable = true;
    pulse.enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
  };
  
  security.rtkit.enable = true;  

  # Enable touchpad support (enabled default in most desktopManager).
  services.libinput.enable = true;

  # Bluetooth
  hardware.bluetooth.enable = true;
  services.blueman.enable = true;

  nix.settings.experimental-features = [
     "nix-command"
     "flakes"
  ];

  virtualisation.docker.enable = true;

  # Define a user account. Don't forget to set a password with ‘passwd’.
  users.users.${usuario} = {
    isNormalUser = true;
    extraGroups = [ "wheel" "docker" "networkmanager" "video" "audio" ]; # Enable ‘sudo’ for the user.
    packages = with pkgs; [
      tree
    ];
    shell = pkgs.zsh;
  };

  # List packages installed in system profile.
  # You can use https://search.nixos.org/ to find more packages (and options).
  environment.systemPackages = with pkgs; [
    vim # Do not forget to add an editor to edit configuration.nix! The Nano editor is also installed by default.
    gnome-tweaks
    gnomeExtensions.dash-to-dock
    xcursorgen
    gpclient
    dbeaver-bin
    openconnect
    wget
    git
    curl
    neovim
    tmux
    zsh
    ghostty
    yazi
    fastfetch
    btop
    ripgrep
    # waybar
    awww
    rofi
    # Notificações: quickshell/shell/Notificacoes.qml (o dunst disputaria o D-Bus com ele)
    fd
    fzf
    zoxide
    unzip
    zip
    jq
    lazygit
    cava
    htop
    tree
    gcc
    gnumake
    starship
    playerctl # teclas de mídia (hypr/conf/keybinds.lua)
    hypridle # tela parada: bloqueia e desliga (hypr/hypridle.conf)
    quickshell # bloqueio (quickshell/lock), barra, dock, painéis, OSD e notificações (quickshell/shell)
    libnotify # notify-send, usado pelo hypr/scripts/wallpaper
    wl-clipboard # wl-copy/wl-paste: o tmux copia para o clipboard (tmux/tmux.conf)
    grim # print da tela (hypr/scripts/print)
    slurp # selecionar a área do print
    satty # editar o print (setas, texto, destaque)
    python3 # quickshell/shell/scripts/gcal (Google Agenda e Tarefas no calendário)
    google-chrome # navegador (proprietário: liberado pelo nixpkgs.config.allowUnfree)
    libsecret # secret-tool: tokens do git no chaveiro (quickshell/shell/scripts/tokens)
    catppuccin-cursors.mochaPink # cursor do Hyprland (hypr/conf/env.lua)
    sddm-wack
  ];

  # KDE Connect: notificações do celular (Android) no PC, área de transferência,
  # arquivos e bateria. Também libera as portas 1714-1764 no firewall.
  # O daemon sobe sozinho nas duas sessões (autostart XDG; o Hyprland via UWSM).
  programs.kdeconnect.enable = true;

  programs.firefox.enable = true;

  # O Firefox é o navegador padrão: o Chrome não pergunta nem consegue se colocar
  # no lugar dele (regra do Chrome em /etc/opt/chrome/policies/managed)
  programs.chromium = {
    enable = true;
    extraOpts.DefaultBrowserSettingEnabled = false;
  };
  # Ctrl+H / Ctrl+L trocam de aba (esquerda / direita), como no Ghostty e no tmux.
  # O Firefox não deixa mudar atalhos nas configurações: este código roda dentro
  # do navegador (mozilla.cfg) e troca os atalhos em cada janela que abre.
  # Os atalhos antigos continuam em outras teclas:
  #   histórico → Ctrl+Shift+H   barra de endereço → Alt+D ou F6
  programs.firefox.autoConfig = ''
    try {
      Services.obs.addObserver(function (win) {
        const doc = win.document;
        const keyset = doc.getElementById("mainKeyset");
        if (!keyset || !win.gBrowser) return;
        // tira os Ctrl+H (histórico) e Ctrl+L (barra de endereço) originais
        for (const k of doc.querySelectorAll("key")) {
          const tecla = (k.getAttribute("key") || "").toLowerCase();
          if ((tecla === "h" || tecla === "l") && k.getAttribute("modifiers") === "accel")
            k.remove();
        }
        for (const [tecla, direcao] of [["h", -1], ["l", 1]]) {
          const k = doc.createXULElement("key");
          k.id = "aba-ctrl-" + tecla;
          k.setAttribute("key", tecla);
          k.setAttribute("modifiers", "accel");
          k.setAttribute("reserved", "true"); // vale mesmo se a página captura a tecla
          k.setAttribute("oncommand", "//");  // sem isso o Firefox ignora a tecla
          k.addEventListener("command", () =>
            win.gBrowser.tabContainer.advanceSelectedTab(direcao, true));
          keyset.appendChild(k);
        }
        // recolocar o keyset faz o Firefox reler os atalhos
        keyset.parentNode.insertBefore(keyset, keyset.nextSibling);
      }, "browser-delayed-startup-finished");
    } catch (e) {
      Components.utils.reportError(e);
    }
  '';
  
  programs.hyprland = {
     enable = true;
     withUWSM = true;
     xwayland.enable = true;
  };
  
  # Tela de bloqueio do Hyprland (o módulo também cria a regra PAM da senha)
  programs.hyprlock.enable = true;

  # Chaveiro (Secret Service): guarda os tokens do git do painel Tokens.qml.
  # O GNOME já liga o gnome-keyring; fica explícito porque o Hyprland também usa,
  # e o login no SDDM desbloqueia o chaveiro com a mesma senha.
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.sddm.enableGnomeKeyring = true;

  programs.zsh.enable = true;
  # Vai para o /etc/zshenv, lido por todo zsh antes de qualquer arquivo do usuário.
  # A config do zsh fica em ~/.config/zsh (dispensa o ~/.zshenv), e o
  # oh-my-zsh vem do nixpkgs: só leitura, então cache fora dele e sem auto-update.
  programs.zsh.shellInit = ''
    export ZDOTDIR="$HOME/.config/zsh"
    export ZSH="${pkgs.oh-my-zsh}/share/oh-my-zsh"
    export ZSH_CUSTOM="${omz-custom}"
    export ZSH_CACHE_DIR="$HOME/.cache/oh-my-zsh"
    export DISABLE_AUTO_UPDATE=true
  '';
  
  programs.nix-ld.enable = true;

  nixpkgs.config.allowUnfree = true;

  services.displayManager.sddm = {
    enable = true;
    # O greeter em Wayland (weston) não mostrava/movia o cursor; usando X11.
    # As sessões GNOME e Hyprland continuam rodando em Wayland normalmente.
    wayland.enable = false;
    # Tema no estilo da tela de bloqueio do Ubuntu (nixos/sddm/wack), com
    # seletor de sessão para escolher GNOME ou Hyprland no canto superior direito
    package = pkgs.kdePackages.sddm;
    theme = "wack";
  };

  # Sessão padrão pré-selecionada (dá pra trocar no seletor do SDDM)
  services.displayManager.defaultSession = "gnome";

  services.desktopManager.gnome.enable = true;
  
  fonts.packages = with pkgs; [
     ubuntu-sans # fonte da tela de login (nixos/sddm/wack), a mesma do Ubuntu
     nerd-fonts.jetbrains-mono
     noto-fonts
     noto-fonts-color-emoji
  ];

  # Some programs need SUID wrappers, can be configured further or are
  # started in user sessions.
  # programs.mtr.enable = true;
  # programs.gnupg.agent = {
  #   enable = true;
  #   enableSSHSupport = true;
  # };

  # List services that you want to enable:

  # Enable the OpenSSH daemon.
  # services.openssh.enable = true;

  # Open ports in the firewall.
  # networking.firewall.allowedTCPPorts = [ ... ];
  # networking.firewall.allowedUDPPorts = [ ... ];
  # Or disable the firewall altogether.
  # networking.firewall.enable = false;

  # Copy the NixOS configuration file and link it from the resulting system
  # (/run/current-system/configuration.nix). This is useful in case you
  # accidentally delete configuration.nix.
  # system.copySystemConfiguration = true;

  # This option defines the first version of NixOS you have installed on this particular machine,
  # and is used to maintain compatibility with application data (e.g. databases) created on older NixOS versions.
  #
  # Most users should NEVER change this value after the initial install, for any reason,
  # even if you've upgraded your system to a new NixOS release.
  #
  # This value does NOT affect the Nixpkgs version your packages and OS are pulled from,
  # so changing it will NOT upgrade your system - see https://nixos.org/manual/nixos/stable/#sec-upgrading for how
  # to actually do that.
  #
  # This value being lower than the current NixOS release does NOT mean your system is
  # out of date, out of support, or vulnerable.
  #
  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  system.stateVersion = "26.05"; # Did you read the comment?

}

