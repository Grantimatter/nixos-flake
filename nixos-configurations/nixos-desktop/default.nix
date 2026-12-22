{
  config,
  inputs,
  modulesPath,
  pkgs,
  ...
}:
let
  nvidiaDriverFix = import ./nvidia-fix-overlay.nix;
  pkgs-unstable = import inputs.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
    overlays = [ nvidiaDriverFix ];
  };
in
{
  disabledModules = [ "services/misc/n8n.nix" ];
  imports = [
    ./hardware-configuration.nix
    ../../nixos-modules/monitoring.nix
    ../../nixos-modules/sops.nix
    ../../nixos-modules/deluge-vpn.nix
    ../nvidia.nix
    ../nix-ld.nix
    inputs.musnix.nixosModules.musnix
    inputs.eden.nixosModules.default
    (inputs.nixpkgs-unstable + "/nixos/modules/services/misc/n8n.nix")
    # inputs.hytale-launcher.hytale-launcher
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  nixpkgs.hostPlatform = "x86_64-linux";
  musnix.enable = true;

  monitoring = {
    enable = true;
    nvidiaGpu = true;
  };

  # WordPress site from /mnt/sdb2/dev/house-party-improv-wp-docker.
  # Caddy terminates TLS with a Let's Encrypt certificate and proxies to the
  # WordPress container's published port. See REVERSE-PROXY.md in that repo.
  services.caddy.virtualHosts."houseparty.grantwiswell.dev" = {
    extraConfig = ''
      encode zstd gzip
      reverse_proxy 127.0.0.1:8080
    '';
  };

  # Resolve the site name locally so it keeps working on this machine when the
  # router's temporary public port forwarding is removed.
  networking.hosts."127.0.0.1" = [ "houseparty.grantwiswell.dev" ];

  # Split DNS for tailnet devices: the router has no NAT loopback, so the
  # public name is unreachable from the home network. Answer the name with the
  # tailnet IP instead. Add 100.80.40.68 as a restricted nameserver for
  # houseparty.grantwiswell.dev in the Tailscale admin console (DNS page).
  services.dnsmasq = {
    enable = true;
    settings = {
      interface = "tailscale0";
      bind-dynamic = true;
      no-resolv = true;
      no-hosts = true;
      cache-size = 1000;
      server = [ "1.1.1.1" "1.0.0.1" ];
      address = [ "/houseparty.grantwiswell.dev/100.80.40.68" ];
    };
  };

  networking.firewall.interfaces."tailscale0" = {
    allowedTCPPorts = [ 53 ];
    allowedUDPPorts = [ 53 ];
  };

  # Keep Nix build scratch space off the root filesystem. Downloads and final
  # store paths still go to /nix/store.
  #
  # /mnt/sdb2 is NTFS, which exposes world-writable permissions that Nix
  # rejects for build directories. Use an ext4 image on it instead.
  fileSystems."/mnt/nix-build" = {
    device = "/mnt/sdb2/nix-build.img";
    fsType = "ext4";
    options = [
      "loop"
      "noatime"
      "x-systemd.requires-mounts-for=/mnt/sdb2"
    ];
  };

  nix.settings.build-dir = "/mnt/nix-build";

  systemd.tmpfiles.rules = [
    "d /mnt/nix-build 0755 root root -"

    # VODKA's Linux launcher shells out to hard-coded FHS paths that NixOS
    # does not provide. Without them folder selection and the runner check
    # fail with "No such file or directory (os error 2)":
    #   /usr/bin/realpath  resolves the chosen game folder (-mz --)
    #   /bin/bash          runs linux/run.sh and linux/setup.sh
    #   /usr/bin/xdg-open  opens folders and links
    #   /usr/bin/nvidia-smi  reports the GPU driver to the launcher
    "L+ /bin/bash - - - - ${pkgs.bashInteractive}/bin/bash"
    "L+ /usr/bin/realpath - - - - ${pkgs.coreutils}/bin/realpath"
    "L+ /usr/bin/xdg-open - - - - ${pkgs.xdg-utils}/bin/xdg-open"
    "L+ /usr/bin/nvidia-smi - - - - ${config.hardware.nvidia.package.bin}/bin/nvidia-smi"
  ];

  systemd.services.nix-daemon = {
    after = [ "mnt-nix-build.mount" ];
    wants = [ "mnt-nix-build.mount" ];
    environment.TMPDIR = "/mnt/nix-build";
  };

  nixpkgs.config = {
    packageOverrides = pkgs: {
      unstable = import inputs.nixpkgs-unstable {
        config = config.nixpkgs.config;
      };
    };

    cudaCapabilities = [ "8.9" ];
    cudaEnableForwardCompat = false;
  };

  boot = {
    plymouth = {
      enable = true;
      theme = "lone";
      themePackages = with pkgs; [
        (adi1090x-plymouth-themes.override {
          selected_themes = [
            "lone"
          ];
        })
      ];
    };
    consoleLogLevel = 3;
    initrd.verbose = false;
    loader.systemd-boot = {
      enable = true;
      consoleMode = "auto";
      editor = false;
    };
    loader.timeout = 0;
    kernelPackages = pkgs-unstable.linuxPackages_zen;
    kernelParams = [
      "nvidia.NVreg_PreserveVideoMemoryAllocations=1"
      "nvidia.NVreg_TemporaryFilePath=/var/tmp"
      "module_blacklist=amdgpu"
      "nvidia_drm.fbdev=1"
      "nvidia_drm.modeset=1"
      "nvidia_modeset.hdmi_deepcolor=1"
      "hdmi_deepcolor=1"
      "nvidia-modeset.hdmi_deepcolor=1"
      "quiet"
      "splash"
      "boot.shell_on_fail"
      "udev.log_priority=3"
      "rd.systemd.show_status=auto"
      # Sunshine Virtual Display
      # "video=DP-2:1920x1080R@60D"
    ];
    kernelModules = [
      "snd-seq"
      "snd-rawmidi"
    ];
  };

  hardware.nvidia.forceFullCompositionPipeline = false;
  hardware.nvidia.open = true;

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
    extraPackages = with pkgs; [ vulkan-loader ];
    extraPackages32 = with pkgs.pkgsi686Linux; [ vulkan-loader ];
  };

  hardware.sane = {
    enable = true;
    brscan5.enable = true;
  };

  hardware.i2c.enable = true;

  fileSystems."/mnt/ssd-1tb" = {
    device = "/dev/disk/by-uuid/b05e7b44-655d-45b8-b672-67fe0dd3b251";
    fsType = "ext4";
    options = [
      "nofail"
      "rw"
      "x-gvfs-show"
      "x-initrd.mount"
    ];
  };

  fileSystems."/mnt/sdb2" = {
    device = "/dev/disk/by-uuid/3E0C584A0C57FB7B";
    fsType = "ntfs";
    neededForBoot = false;
    options = [
      "rw"
      "uid=1000"
      "x-gvfs-show"
      "nofail"
    ];
  };

  fileSystems."/mnt/NVMEG" = {
    device = "/dev/disk/by-uuid/70EC442EEC43ECC2";
    fsType = "ntfs";
    neededForBoot = false;
    options = [
      "rw"
      "uid=1000"
      "x-gvfs-show"
      "nofail"
    ];
  };

  fileSystems."/mnt/Games" = {
    device = "/dev/disk/by-uuid/ee7603cd-7a67-4b24-a6c2-eecb0a92075c";
    neededForBoot = false;
    fsType = "ext4";
    options = [
      "nofail"
      "rw"
      "x-gvfs-show"
      "x-initrd.mount"
    ];
  };

  fileSystems."/mnt/sda2" = {
    device = "/dev/disk/by-uuid/C076DEC576DEBB7C";
    fsType = "ntfs";
    neededForBoot = false;
    options = [
      "rw"
      "uid=1000"
      "x-gvfs-show"
      "nofail"
    ];
  };

  services.croc = {
    enable = true;
    openFirewall = true;
    # pass = "/run/secrets/croc";
  };

  services.flatpak.enable = true;

  # NixOS has no declarative "install these flatpak apps" option, so add the
  # Flathub remote and install Linux Show Player with a one-shot service.
  # `--or-update` keeps the app current on later boots; it is a no-op when the
  # app is already installed and up to date.
  systemd.services.flatpak-linux-show-player = {
    description = "Install/update Linux Show Player from Flathub";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [ pkgs.flatpak ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      # Retry instead of leaving the unit failed when the network is not up yet.
      Restart = "on-failure";
      RestartSec = 30;
    };
    script = ''
      flatpak remote-add --system --if-not-exists flathub \
        https://dl.flathub.org/repo/flathub.flatpakrepo
      flatpak install --system --noninteractive --or-update flathub \
        app/org.linuxshowplayer.LinuxShowPlayer/x86_64/stable
    '';
  };

  # services.rustdesk-server = {
  #   enable = true;
  # };

  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
  };


  services.printing = {
    enable = true;
    drivers = [
      pkgs.brlaser
    ];
  };

  services.avahi = {
    enable = true;
    nssmdns4 = true;
  };

  services.samba = {
    enable = true;
    openFirewall = true;
    settings = {
      global = {
        security = "user";
        "workgroup" = "WORKGROUP";
        "server string" = "smbnix";
        "netbios name" = "smbnix";
        "hosts allow" = "192.168.0. 192.168.50. 127.0.0.1 localhost";
        "hosts deny" = "0.0.0.0/0";
        "guest account" = "nobody";
        "map to guest" = "bad user";
      };
      "public" = {
        "path" = "/mnt/Shares/Public";
        "browseable" = "yes";
        "read only" = "no";
        "guest ok" = "yes";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = "username";
        "force group" = "groupname";
      };
      "private" = {
        "path" = "/mnt/Shares/Private";
        "browseable" = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = "username";
        "force group" = "groupname";
      };
    };
  };

  services.samba-wsdd = {
    enable = true;
    openFirewall = true;
  };

  networking = {
    hostName = "nixos-desktop";

    # Custom DNS - Disabled while using Pihole
    # networkmanager.enable = true;
    # networkmanager.dns = "none";
    # networkmanager.insertNameservers = [ "127.0.0.1" ];
    # useDHCP = false;
    # dhcpcd.enable = false;
    # nameservers = [
    #   "1.1.1.1"
    #   "1.0.0.1"
    #   "8.8.8.8"
    #   "8.8.4.4"
    # ];

    firewall = {
      enable = true;
      allowedUDPPortRanges = [
        { from = 2456; to = 2457; }
      ];
    };
    firewall.allowPing = true;
    firewall.extraCommands = "iptables -t raw -A OUTPUT -p udp -m udp --dport 137 -j CT --helper netbios-ns";
  };
  # networking = {
  #   networkmanager.enable = true;

  #   firewall = {
  #     allowedTCPPorts = [
  #       8096  # Jellyfin HTTP
  #       8920  # Jellyfin HTTPS

  #       # Sunshine
  #       47984
  #       47989
  #       47990
  #       48010 
  #     ];
  #     allowedUDPPortRanges = [
  #       { from = 47998; to = 48000; }
  #       { from = 8000; to = 8010; }
  #     ];
  #     enable = true;
  #     allowPing = true;
  #   };
  # };

  services.jellyfin = {
    enable = true;
  };
  services.sunshine = {
    enable = true;
    openFirewall = true;
    autoStart = true;
    capSysAdmin = true;
  };

  services.deluge = {
    enable = true;
    web.enable = true;
  };

  # Deluge only talks to the internet through PIA (OpenVPN + uid killswitch).
  # A live server from PIA's current fleet is chosen at start.
  delugeVpn = {
    enable = true;
    piaRegion = "us_south_west";
    authFile = config.sops.secrets."pia-openvpn-auth".path;
    downloadDir = "/mnt/ssd-1tb/GTA VI/Download";
  };

  # services.graphite.web = {
  #   enable = true;
  # };

  services.greetd = {
    enable = true;
    settings = {
      default_session = {
        command = "${pkgs.tuigreet}/bin/tuigreet -r --remember-session --time --user-menu --theme border=magenta;text=cyan;prompt=green;time=red;action=blue;button=yellow;container=black;input=red";
      };
    };
  };

  systemd.services.greetd.serviceConfig = {
    Type = "idle";
    StandardInput = "tty";
    StandardOuput = "tty";
    StandardError = "journal";

    TTYReset = true;
    TTYHangup = true;
    TTYVTDisallocate = true;
  };

  systemd.services.NetworkManager-wait-online.enable = false;

  # Cur8 -> Discord shows bot (repo at ~/dev/cur8-discord-bot).
  # Bun loads ./.env from the working directory and keeps state in ./data.
  systemd.services.cur8-discord-bot = {
    description = "Cur8 -> Discord shows bot";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      Type = "simple";
      User = "grant";
      Group = "users";
      WorkingDirectory = "${config.users.users.grant.home}/dev/cur8-discord-bot";
      Environment = "HOME=${config.users.users.grant.home}";
      # DISCORD_TOKEN comes from the sops secret; other config is in ./.env.
      EnvironmentFile = config.sops.secrets."cur8-discord-bot-env".path;
      ExecStart = "${pkgs.bun}/bin/bun run src/index.ts";
      Restart = "always";
      RestartSec = 10;
      NoNewPrivileges = true;
      PrivateTmp = true;
    };
  };

  services.xserver = {
    enable = true;
    desktopManager.xterm.enable = false;
    excludePackages = [ pkgs.xterm ];
  };

  services.pipewire = {
    extraConfig.pipewire = {
      "01-quantum" = {
        "context.properties" = {
          "default.clock.rate" = 48000;
          "default.clock.quantum" = 800;
          "default.clock.min-quantum" = 512;
          "default.clock.max-quantum" = 1024;
          "default.clock.allowed-rates" = [
            # 44100
            48000
            # 88200
            # 96000
            # 192000
          ];
        };
      };
    };
  };

  nix = {
    extraOptions = "experimental-features = nix-command flakes";

    settings = {
      substituters = [
        "https://cache.nixos.org"
        "https://cache.nixos-cuda.org"
      ];
      trusted-public-keys = [
        "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
        "nixos-cuda.cachix.org-1:eDflBMRbSZdJOaZ1Op4yBtMBbPU6FObEMK0VCMzrOAQ="
        "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
      ];
    };

    gc = {
      automatic = true;
      dates = "daily";
      options = "--delete-older-than 7d";
    };
  };

  environment.systemPackages = (
    with pkgs;
    [
      sops
      age

      # Dev
      git
      godot
      helix
      adbtuifm
      qemu
      # jetbrains.rider
      ghidra
      webkitgtk_4_1

      # Downloads
      motrix
      unrar
      gparted

      # nix
      cachix

      # Gaming
      lutris
      atlauncher
      dualsensectl
      umu-launcher
      heroic
      cabextract
      mesa-demos
      moonlight-qt
      steam-rom-manager
      # retroarch-full
      inputs.hytale-launcher.packages.x86_64-linux.hytale-launcher
      ultrastardx

      # Emulation
      ryubing
      tkmm
      # jdkWithFX
      xwayland-run

      mame-tools
      # duckstation-wayland
      # duckstation
      ares

      # Nvidia
      nvidia-vaapi-driver

      vulkan-tools

      # Hyprland
      xdg-desktop-portal-hyprland
      tuigreet
      nautilus
      cosmic-files
      cosmic-player
      cosmic-ext-calculator
      cosmic-settings
      gnome-calculator
      kdePackages.dolphin
      # shadps4

      # Creation
      kdePackages.kdenlive
      ardour
      # sfizz # VST Piano
      sfizz-ui
      # darktable # Lightroom alternative
      coppwr
      # audacity
      guitarix
      yabridge
      yabridgectl
      reaper
      zrythm

      # VST3 plugin requirements
      wineWow64Packages.yabridge
      mesa
      libGL

      # Desktop
      amberol
      termusic
      rofi
      brightnessctl
      ddcutil
      affine
      signal-desktop
      telegram-desktop
      google-chrome
      android-tools

      # Printers (yay)
      naps2
      glabels-qt
      cups-dymo

      # Automation
      # n8n
      balena-cli

    ]
    ++ (
      with pkgs-unstable;
      [
        # AI
        # graphite # Graphic Design
        audacity
        nvtop

        shadps4
        shadps4-qtlauncher

        vintagestory

        fluxer-bin # FOSS Discord alternative.
      ]
    )
  );

  programs = {
    eden.enable = true;
    eden.enableCache = true;
    steam.enable = true;
    steam.extraCompatPackages = with pkgs; [
      proton-ge-bin
      gamemode
    ];
    steam.gamescopeSession.enable = true;
    steam.protontricks.enable = true;
    java.enable = true;
    java.package = pkgs.jdk25_headless;
    partition-manager.enable = true;
    obs-studio.enable = true;
    obs-studio.enableVirtualCamera = true;
  };

  environment.variables = {
    # Point CUDA at the driver OpenGL libs NixOS provides
    CUDA_MODULE_LOADING     = "LAZY";
    # Uncomment to restrict to GPU 0 if you have multiple
    # CUDA_VISIBLE_DEVICES = "0";
    # Faster MTP: CUDA graph optimisation
    GGML_CUDA_GRAPH_OPT     = "1";

    NIXOS_OZONE_WL = "1";
  };

  system.stateVersion = "23.11";
}
