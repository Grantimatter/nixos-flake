{
  description = "Nixos config flake";

  inputs = {
    # Nix Inputs
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

   # hyprland-plugins = {
   #    url = "github:hyprwm/hyprland-plugins";
   #    inputs.hyprland.follows = "hyprland";
   #  };   
    
    terminaltexteffects.url = "github:ChrisBuilds/terminaltexteffects";

    nixos-hardware = {
      url = "github:nixos/nixos-hardware";
    };

    # Community Inputs
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    wired.url = "github:Toqozz/wired-notify";

    ez-configs = {
      url = "github:ehllie/ez-configs";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
      };
    };


    hytale-launcher.url = "github:JPyke3/hytale-launcher-nix";

    eden = {
      url = "github:grantimatter/eden-flake";
    };

    catppuccin = {
      url = "github:catppuccin/nix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Rust Overlay
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    musnix = {
      url = "github:musnix/musnix";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
      inputs.home-manager.follows = "home-manager";
    };

    opencode-v2 = {
      url = "github:anomalyco/opencode/v2.0.21";
      inputs.nixpkgs.follows = "opencode-v2-nixpkgs";
    };

    opencode-v2-nixpkgs.url = "github:NixOS/nixpkgs/3181085bfd08663b6b9e60bc7a8395c2aaa741bd";
  };

  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.ez-configs.flakeModule
      ];

      systems = [
        "aarch64-linux"
        "x86_64-linux"
        "aarch64-darwin"
        "x86_64-darwin"
      ];

      ezConfigs = {
        root = ./.;
        globalArgs = { inherit inputs; };
        earlyModuleArgs = {
          catppuccin = {
            flavor = "mocha";
            accent = "red";
            secondary = "pink";
          };
        };
      };

      perSystem =
        {
          pkgs,
          lib,
          system,
          ...
        }:
        {

          _module.args.pkgs = import inputs.nixpkgs {
            inherit system;
            overlays = import ./pkgs/default.nix ++ [
              inputs.sops-nix.overlays.default
              inputs.rust-overlay.overlays.default
            ];
            environment.systemPackages = [
              pkgs.rust-bin.selectLatestNightlyWith
              (toolchain: toolchain.default)
            ];
          };

          formatter = pkgs.nixpkgs-fmt;
          
          devShells.default = pkgs.mkShell {
            name = "default-shell";
            packages = lib.attrValues {
              inherit (pkgs)
                age
                cloudflared
                nixos-rebuild
                sops
                ssh-to-age
                ;
            };
          };
        };
    };
}
