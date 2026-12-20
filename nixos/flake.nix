{
  description = "Configuracao NixOS do biscoito";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    artcraft = {
      url = "github:ipeglin/artcraft-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, artcraft, ... }:
    let
      system = "x86_64-linux";
    in {
      nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
        inherit system;
        modules = [
          ./hosts/nixos/default.nix
          home-manager.nixosModules.home-manager
          artcraft.nixosModules.default
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.users.biscoito = import ./home/biscoito;

            programs.artcraft = {
              enable = true;
              apps = [
                "filmcraft"
                "photocraft"
                "pdfcraft"
                "vectorcraft"
              ];
            };
          }
        ];
      };
    };
}
