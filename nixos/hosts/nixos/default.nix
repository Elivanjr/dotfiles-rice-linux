{ lib, pkgs, ... }:

{
  # Aceleração Intel (Ice Lake / Gen11) para VA-API, OpenGL e Vulkan (Mesa).
  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [
      intel-media-driver
      libvdpau-va-gl
    ];
    extraPackages32 = with pkgs.driversi686Linux; [
      intel-media-driver
    ];
  };

  imports = [
    ../../modules/desktop/hyprland.nix
    ../../modules/desktop/niri.nix
    ../../modules/programs/firefox.nix
    ../../modules/programs/gaming.nix
    ../../modules/programs/neovim.nix
    ../../modules/programs/zsh.nix
    ../../modules/services/audio.nix
    ../../modules/services/bluetooth.nix
    ../../modules/services/printing.nix
    ../../modules/services/flatpak.nix
    ../../modules/services/ollama.nix
    ../../modules/services/atd.nix
    ../../modules/services/docker.nix
    ../../modules/services/power-profiles.nix
    ../../modules/services/upower.nix
    ../../modules/services/usbmuxd.nix
    ../../modules/services/openssh.nix
    ../../modules/system/boot.nix
    ../../modules/system/locale.nix
    ../../modules/system/networking.nix
    ../../modules/system/users.nix
    ../../packages/default.nix
    ../../modules/system/version.nix
  ] ++ lib.optional (builtins.pathExists ../../hardware-configuration.nix)
    ../../hardware-configuration.nix;
}
