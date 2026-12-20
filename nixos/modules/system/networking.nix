{ ... }:

{
  networking.hostName = "nixos";
  networking.networkmanager.enable = true;
  nixpkgs.config.allowUnfree = true;
}
