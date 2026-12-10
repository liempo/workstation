{
  description = "My nix-darwin configuration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nix-darwin,
    home-manager,
    ...
  }: let
    system = "aarch64-darwin";
  in {
    darwinConfigurations.workstation = nix-darwin.lib.darwinSystem {
      inherit system;
      modules = [
        ./system/configuration.nix
        home-manager.darwinModules.home-manager
        {
          home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.backupFileExtension = "backup";
          home-manager.extraSpecialArgs = {
            dots = self;
          };
          home-manager.users.liempo = import ./home/liempo.nix;

          users.users.liempo = {
            name = "liempo";
            home = "/Users/liempo";
          };
        }
      ];
    };
  };
}
