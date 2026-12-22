{ pkgs, inputs, ... }:
let
  pkgs-unstable = import inputs.nixpkgs-unstable { inherit (pkgs.stdenv.hostPlatform) system; };
in
{
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;

    enableBashIntegration = true;
    enableNushellIntegration = true;
    silent = true;
  };

  home.packages = with pkgs; [
    # devenv
  ] ++ (with pkgs-unstable; [
    devenv
  ]);
}
