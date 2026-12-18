{
    description = "Home Manager configuration";

    inputs = {
        nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
        darwin.url = "github:lnl7/nix-darwin";
        darwin.inputs.nixpkgs.follows = "nixpkgs";
        home-manager = {
            url = "github:nix-community/home-manager";
            inputs.nixpkgs.follows = "nixpkgs";
        };
    };

    # The config is named "wac" instead of after the hostname, so it applies to any Mac.
    # Always select it explicitly: `--flake ~/.dotfiles/nix/Darwin#wac`.
    outputs = inputs@{ nixpkgs, home-manager, darwin, ... }: {
        darwinConfigurations.wac = darwin.lib.darwinSystem {
            system = "aarch64-darwin";
            modules = [
                ./configuration.nix
                home-manager.darwinModules.home-manager {
                    home-manager.useGlobalPkgs = true;
                    home-manager.useUserPackages = true;
                    home-manager.users.casper = import ./home.nix;
                    home-manager.extraSpecialArgs = { inherit inputs; };
                }
            ];
        };
    };
}