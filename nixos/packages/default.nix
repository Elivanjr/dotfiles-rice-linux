{ pkgs, ... }:

let
  # O bluez instala o obexd em libexec/bluetooth/obexd, fora do PATH.
  # O app Bluetooth do Phone procura "obexd" no PATH para receber arquivos (OBEX).
  obexd = pkgs.writeShellScriptBin "obexd" ''
    exec ${pkgs.bluez}/libexec/bluetooth/obexd "$@"
  '';

  # mpv com o script MPRIS: o app Música do Phone usa Quickshell.Services.Mpris.
  mpv-mpris = pkgs.mpv-unwrapped.wrapper {
    mpv = pkgs.mpv-unwrapped;
    scripts = [ pkgs.mpvScripts.mpris ];
  };
in
{
  environment.systemPackages = with pkgs; [
    # Utilitarios de sistema e terminal
    git
    wget
    curl
    vim
    fastfetch
    ripgrep
    fd
    jq
    fzf
    zoxide
    btop

    # Desenvolvimento e linguagens (melhor o Luarocks msm)
    gcc
    tree-sitter
    vscode
    antigravity-ide-fhs
    uv
    nodejs
    lua
    luarocks
    rustc
    cargo
    go

    # Desktop e Wayland
    kitty
    alacritty
    gnome-terminal
    seahorse
    telegram-desktop
    slurp
    playerctl
    brightnessctl
    pavucontrol
    networkmanagerapplet
    networkmanager
    nm-connection-editor
    hyprpicker
    mangohud
    songrec
    obs-studio

    # Aparencia e papeis de parede
    waypaper
    awww
    qt6ct
    libinput-gestures
    xdg-user-dirs
    pciutils
    procps

    # Documentos, imagens e arquivos
    qview
    gwenview
    poppler
    ffmpegthumbnailer
    unar
    unzip
    zip
    p7zip
    unrar
    nautilus

    # Lazer e comunicacao
    brave-origin
    discord
    spotify

    # Diagnostico de teclado e entrada
    wev
    evtest
    htop
    transmission_4
    transmission_4-qt

    # ================================================================
    # Dependencias do Quickshell Phone
    # ================================================================

    # Shell, QML e utilitarios de linha de comando usados pelos helpers
    quickshell
    bash
    coreutils
    findutils
    gnugrep
    gnused
    gawk
    which
    file
    shared-mime-info

    # Sessao Wayland, clipboard e captura de tela
    wl-clipboard          # wl-copy, wl-paste
    cliphist              # historico do clipboard (watcher em home/biscoito/default.nix)
    grim                  # captura de tela pelo botao fisico
    xdg-utils             # xdg-open, xdg-mime
    xdg-user-dirs         # xdg-user-dir

    # Python dos helpers (Baixar, Noticias, Bolsa, Chat, Workspaces, Configuracoes, Conversor)
    # O modulo yt_dlp precisa estar no mesmo python3 chamado pelo QML.
    (python3.withPackages (ps: [ ps.yt-dlp ]))
    deno                  # runtime JS exigido pelo yt-dlp para suporte completo ao YouTube
    atomicparsley         # metadados/thumbnails do yt-dlp
    rtmpdump              # formatos RTMP do yt-dlp
    ffmpeg                # Baixar (juntar faixas/mp3) e Conversor (audio/video)

    # Audio e midia
    pipewire              # pw-play e servidor de audio
    wireplumber           # wpctl
    pulseaudio            # pactl e paplay (compatibilidade PipeWire-Pulse/PulseAudio)
    alsa-utils            # aplay
    mpv-mpris             # player MPRIS para o app Musica

    # Notificacoes, QR, segredos e autenticacao
    libnotify             # notify-send
    qrencode              # QR do hotspot (opcional)
    polkit_gnome          # agente Polkit configurado em home/biscoito/default.nix
    kdePackages.kwallet
    gnome-keyring
    libsecret

    # Sistema, rede e Bluetooth (Configuracoes, Audio, SSH, Informacoes)
    iw
    bluez                 # bluetoothctl, bluetoothd e libexec/bluetooth/obexd
    bluez-tools
    obexd                 # wrapper para o obexd do bluez (recebimento OBEX)
    iproute2              # ss (app SSH)
    util-linux            # rfkill, ...
    upower                # bateria e estimativas (servico em modules/services/upower.nix)
    power-profiles-daemon # powerprofilesctl (servico em modules/services/power-profiles.nix)
    flatpak               # Apps Padrao (servico em modules/services/flatpak.nix)

    # Agendamento, SSH e download
    at                    # at, atq, atrm (atd em modules/services/atd.nix)

    # Dispositivos Apple via USB (iPhone/iPad: confiar, dados e montagem)
    usbmuxd               # daemon de comunicacao USB com iOS
    libimobiledevice      # idevice_id, idevicepair, idevicebackup2, ...
    ifuse                 # montar o armazenamento do iPhone

    # Conversor: imagens, RAW, PDF, SVG, HEIC, AVIF e JPEG XL
    imagemagickBig        # magick/identify (ImageMagick 7 com ghostscript, libraw, libheif, libjxl, librsvg)
    libraw                # dcraw_emu
    poppler               # pdftoppm, pdftocairo
    ghostscript           # gs (delegate de PDF)
    librsvg               # rsvg-convert
    libheif               # heif-enc, heif-convert
    libavif               # avifenc, avifdec
    libjxl                # cjxl, djxl
    libwebp               # cwebp, dwebp
    libtiff               # tiffinfo, tiffcp
  ];

  fonts.packages = with pkgs; [ nerd-fonts.jetbrains-mono ];
}
