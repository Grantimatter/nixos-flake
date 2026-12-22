{ config, pkgs, inputs, ... }:
let
  pkgs-unstable = import inputs.nixpkgs-unstable { inherit (pkgs.stdenv.hostPlatform) system; config.allowUnfree = true; };
in
{
  home.packages =
    with pkgs;
    [
      git
      git-lfs
      git-filter-repo
      lazygit
      cloudflared
      docker-buildx

      ffmpeg
      wget
      zip
      unzip
      croc     # Send and receive files over the network
      caligula # Disk Imager

      erdtree
      bottom
      eza
      ripgrep
      ripgrep-all
      bat-extras.batman
      fd
      procs
      sd
      dust
      duf

      # Network Diagnostics
      iw
      iperf3

      jaq
      tailspin # Commented due to build error
      jless
      rustscan
      grex
      glow
      killall

    ]
    ++ (with pkgs-unstable; [
      witr
      github-copilot-cli
      ratty
    ]);

  services.tldr-update.enable = true;

  programs = {
    atuin = {
      enable = true;
      daemon.enable = true;
      package = pkgs-unstable.atuin;
      
      enableBashIntegration = true;
      enableNushellIntegration = true;
      settings = {
        style = "full";
        inline_height = 0;
        filter_mode = "session-preload";
        filter_mode_shell_up_key_binding = "session-preload";
        pty_proxy.enabled = true;
        output = {
          enabled = true;
          max_output_size = "1MB";
          max_disk_usage = "500MB";
        };
      };
    };

    bat.enable = true;

    broot = {
      enable = true;
      enableNushellIntegration = true;
    };

    bun.enable = true;

    carapace = {
      enable = true;
      enableNushellIntegration = true;
    };

    fzf = {
      enable = true;
    };

    git = {
      enable = true;
      settings = {
        init.defaultBranch = "main";
        merge.conflictStyle = "diff3";
      };
    };

    delta.enable = true;
    delta.enableGitIntegration = true;

    git-cliff.enable = true;

    gh = {
      enable = true;
    };

    lazydocker.enable = true;

    skim = {
      enable = true;
      enableBashIntegration = true;
      enableZshIntegration = true;
    };

    starship = {
      enable = true;
      enableBashIntegration = true;
      enableNushellIntegration = true;
    };

    vivid = {
      enable = true;
      activeTheme = "catppuccin-mocha";
      enableBashIntegration = true;
    };

    vicinae = {
      enable = true;
      systemd.enable = true;
      settings = {
        providers = {
          files = {
            preferences = {
              excludedIndexingPaths = [
                "${config.home.homeDirectory}/.local/share/Steam"
              ];
            };
          };
        };
      };
    };

    yazi = {
      enable = true;
      shellWrapperName = "y";
      enableBashIntegration = true;
      enableNushellIntegration = true;
    };

    zoxide = {
      enable = true;
      enableBashIntegration = true;
      enableNushellIntegration = true;
    };
  };
}
