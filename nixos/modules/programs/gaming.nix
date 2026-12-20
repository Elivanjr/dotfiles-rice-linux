{ pkgs, ... }:

{
  programs.steam.enable = true;
  programs.gamemode.enable = true;
  programs.gamescope.enable = true;

  environment.systemPackages = with pkgs; [
    bottles
    # O projeto original Ryujinx foi substituído no nixpkgs pelo fork Ryubing.
    ryubing
    mangohud
    protonup-qt
    wineWowPackages.stable
    winetricks
  ];
}
