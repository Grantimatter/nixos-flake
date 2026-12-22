{ ezModules, config, lib, pkgs, inputs, ... }:
let
  pkgs-unstable = import inputs.nixpkgs-unstable { inherit (pkgs.stdenv.hostPlatform) system; config.allowUnfree = true; };
in
{
  imports = lib.attrValues {
    inherit (ezModules)
      wezterm
      helix
      shell-generic
      shell-utils
      eza
      nushell
      ghostty
      # rio
      # zsh
      xdg
      # `linux` is imported automatically by ez-configs for Linux hosts;
      # importing it here too defines every option in it twice.
      # linux
      eww
      hyprland
      themes
      zen-browser
      direnv
      zellij
      zed-editor
      ;
  };

  home = {
    packages = [
      pkgs.bitwarden-cli
      pkgs.zettlr
    ];

  };


  nixpkgs.config = import ../nixpkgs-config.nix;
  xdg.configFile."nixpkgs/config.nix".source = ../nixpkgs-config.nix;
  programs.home-manager.enable = true;
}
