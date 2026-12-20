{ pkgs, ... }:

{
  users.users.biscoito = {
    isNormalUser = true;
    description = "biscoito";
    shell = pkgs.zsh;
    extraGroups = [ "networkmanager" "wheel" "docker" ];
  };
}
