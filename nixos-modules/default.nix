{ inputs, modulesPath, catppuccin, pkgs, lib, ... }:
{
  time.timeZone = "US/Central";
  i18n.defaultLocale = "en_US.UTF-8";
  virtualisation.docker.enable = true;
  virtualisation.docker.daemon.settings.features.cdi = true;
  virtualisation.docker.rootless.daemon.settings.featurse.cdi = true;
  console.keyMap = "us";
  systemd.services.upower.enable = true;
  systemd.enableEmergencyMode = false;
  services.pulseaudio.enable = false;
  services.pulseaudio.extraConfig = "load-module module-combine-sink";
  hardware.bluetooth.enable = true;
  hardware.bluetooth.powerOnBoot = true;

  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
    inputs.catppuccin.nixosModules.catppuccin
  ];

  nixpkgs.config = import ../nixpkgs-config.nix;

  environment.systemPackages = with pkgs; [
      # Hyprland
      hyprpolkitagent
      hyprshot
      egl-wayland
      hyprpaper
      hyprcursor
      hyprpicker

      # Theming
      kdePackages.qtstyleplugin-kvantum

      # Core
      bash
      nushell
      nnn
      coreutils
      usbutils
      home-manager
      tealdeer

      # Media
      emulsion # Image Viewer
      mpv
      celluloid

      # Audio
      libbs2b
      pavucontrol
      pwvucontrol
      libsForQt5.qt5ct
      libsForQt5.qtstyleplugin-kvantum
      qjackctl
      alsa-utils
      alsa-tools
      pulseaudio
      qpwgraph
      pamixer

      # Input
      evtest
      overskride

      kdePackages.polkit-kde-agent-1
    ];
  
  documentation = {
    enable = true;
    man.enable = true;
    dev.enable = true;
  };

  nix = {
    extraOptions = "experimental-features = nix-command flakes";

    settings = {
      trusted-users = [ "@wheel" ];
      auto-optimise-store = true;
    };

    gc = {
      automatic = true;
      dates = "daily";
      options = "--delete-older-than 7d";
    };

    registry.nixpkgs.flake = inputs.nixpkgs;

    nixPath = [
      "nixpkgs=${inputs.nixpkgs}"
    ];
  };

  catppuccin.enable = true;
  catppuccin.cache.enable = true;
  catppuccin.flavor = catppuccin.flavor;
  catppuccin.accent = catppuccin.accent;
  catppuccin.sddm.enable = false;
  catppuccin.fcitx5.enable = false;
  catppuccin.grub.enable = false;
  catppuccin.plymouth.enable = false;

  fonts.packages = with pkgs; [
    fira-code
    nerd-fonts.fira-code
    nerd-fonts.tinos
    fira-sans
  ];

  networking = {
    networkmanager.enable = true;
    networkmanager.wifi.powersave = false;

    firewall = {
      allowedTCPPorts = [
        8096  # Jellyfin HTTP
        8920  # Jellyfin HTTPS

        # Sunshine
        47984
        47989
        47990
        48010 
      ];
      allowedUDPPortRanges = [
        { from = 47998; to = 48000; }
        { from = 8000; to = 8010; }
      ];
      enable = true;
      allowPing = true;
    };
  };

  services.timesyncd = {
    enable = true;
    #servers = ["us.pool.ntp.org"];
  };

  services.udisks2.enable = true;

  users.defaultUserShell = "${pkgs.nushell}/bin/nu";

  users.users.grant = {
    isNormalUser = true;
    home = "/home/grant";
    description = "Grant";
    extraGroups = [ "wheel" "networkmanager" "docker" "jackaudio" "audio" "adbusers" ];
    initialPassword = "password";
    shell = pkgs.nushell;
    openssh.authorizedKeys.keys = [ 
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFY4/o4gfaJwr/B0+aB51QwiOI4jGCYodnCWM7Pj8iYH grant wiswell@Grant-Desktop"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDMpXeGgPkUi9Vfb3LBinNk03/x07y4pYoHcRWcReZ4E grant@wsl"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJDMez1O0MFXBZS1vQ6lYBb4SiGZwmlDwMzeJtdXIQLu grant@acer-laptop"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAyq7bB/Hdd8s2ZY5G2iB9w4O9DKd0EtvCU6wpjAp1n2 predator-laptop"
    ];
  };

  security = {
    rtkit.enable = true;
    polkit.enable = true;

    sudo = {
      enable = true;
      wheelNeedsPassword = true;
      extraRules = [{
        groups = [ "wheel" ];
        commands = builtins.map
          (command: { inherit command; options = [ "NOPASSWD" ]; })
          [ "${pkgs.systemd}/bin/shutdown" "${pkgs.systemd}/bin/reboot" ];
      }];
    };
  };

  system = {
    stateVersion = "23.11";

    activationScripts.restartVicinae = lib.stringAfter [ "users" ] ''
      runuser -u grant -- env XDG_RUNTIME_DIR="/run/user/$(id -u grant)" ${pkgs.systemd}/bin/systemctl --user restart vicinae.service || true
    '';

    autoUpgrade = {
      enable = true;
      flake = inputs.self.outPath;
      flags = [ "--update-input" "nixpkgs" "-L" ];
      dates = "02:00";
      randomizedDelaySec = "45min";
      allowReboot = false;
    };
  };

  services = {
    pipewire = {

      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      jack.enable = true;
      wireplumber.enable = true;
    };

    blueman.enable = true;
    thermald.enable = true;
    upower.enable = true;
    openssh.enable = true;
    tailscale.enable = true;
    displayManager.sddm.enable = true;
    hypridle.enable = true;
    input-remapper = {
      enable = true;
      enableUdevRules = true;
    };
  };


  programs = {
    dconf.enable = true;
    hyprland.enable = true;
    hyprland.withUWSM = true;
    gamemode.enable = true;
    gamemode.enableRenice = true;
    gamescope.enable = true;
    # gamescope.capSysNice = true;
    gamescope.args = [
      "--expose-wayland"
      "--backend wayland"
      # "--hdr-enabled"
      "--immediate-flips"
      "-W 3840"
      "-H 2160"
      "-w 3840"
      "-h 2160"
      "-r 144"
      "-o 144"
      "--adaptive-sync"
    ];
    # hyprlock.enable = true;
  };

  # programs.hyprlock.settings = {
    
  # };

  # hyprlock is installed by home-manager; give it a PAM service so it can
  # authenticate directly instead of falling back to the su helper.
  security.pam.services.hyprlock = { };

  environment.sessionVariables.NIXOS_OZONE_WL = "1";
}
