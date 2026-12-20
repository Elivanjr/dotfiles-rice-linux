# Entrada para instalações que ainda usam /etc/nixos/configuration.nix.
{ ... }:

{
  imports = [ ./hosts/nixos/default.nix ];
}
