{ pkgs, inputs, ...}:
let
  pkgs-unstable = import inputs.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    # config.allowUnfree = true;
    # overlays = import ../pkgs/default.nix;
  };
in
{
  programs.onlyoffice.enable = true;

  programs.vesktop = {
    enable = true;
    package = pkgs-unstable.vesktop;
  };

  programs.obsidian.enable = true;

  services.udiskie = {
    enable = true;
  };
  services.gnome-keyring.enable = true;

  home.packages = with (pkgs); [
    libreoffice
    dmenu
    kdePackages.spectacle
    prismlauncher
    revolt-desktop
    vlc
    loupe
    spotify
    blender
    gimp
    inkscape
    wl-clipboard-rs
    signal-cli
  ];

}
