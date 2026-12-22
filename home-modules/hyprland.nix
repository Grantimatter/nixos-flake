{ inputs, catppuccin, pkgs, osConfig, ...}:

let
  pkgs-unstable = import inputs.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
  };
  cursor_theme = "catppuccin-${catppuccin.flavor}-${catppuccin.accent}-cursors";
  cursor_size = 32;
  wallpaper = builtins.fetchurl {
    url = "https://raw.githubusercontent.com/NixOS/nixos-artwork/refs/heads/master/wallpapers/nixos-wallpaper-catppuccin-mocha.png";
    sha256 = "7e6285630da06006058cebf896bf089173ed65f135fbcf32290e2f8c471ac75b";
  };
  inherit (osConfig.users) defaultUserShell;

  controllerDoubletap = pkgs.writeShellScript "controller-doubletap" ''
    DEVICE="/dev/input/by-id/usb-Flydigi_Flydigi_VADER3-event-joystick"
    TAP_FILE="/tmp/controller-home-tap"
    TIMEOUT_MS=400

    if [ ! -e "$DEVICE" ]; then exit 1; fi

    while IFS= read -r line; do
      case "$line" in
        *"Event: time"*"319"*"value 1"*)
          now=$(date +%s%N)
          if [ -f "$TAP_FILE" ]; then
            last=$(cat "$TAP_FILE")
            elapsed_ms=$(( (now - last) / 1000000 ))
            if [ "$elapsed_ms" -lt "$TIMEOUT_MS" ]; then
              rm -f "$TAP_FILE"
              steam -bigpicture &
              continue
            fi
          fi
          printf '%s' "$now" > "$TAP_FILE"
          (sleep 0.5; [ -f "$TAP_FILE" ] && rm -f "$TAP_FILE") &
          ;;
      esac
    done < <(stdbuf -oL evtest "$DEVICE" 2>/dev/null)
  '';

  # hyprlock needs a 4K EGL surface. A game using nearly all VRAM (GTA VI was
  # at ~10.4/12 GB) makes that allocation fail with EGL_BAD_ALLOC, leaving the
  # session on a black/stuck lock screen. Skip auto-lock with a notification
  # when free VRAM is too low; the user can quit the game and lock manually.
  hyprlockGuard = pkgs.writeShellScript "hyprlock-guard" ''
    set -euo pipefail
    export PATH="${pkgs.coreutils}/bin:${pkgs.libnotify}/bin:/run/current-system/sw/bin:/run/wrappers/bin:$PATH"

    if command -v nvidia-smi >/dev/null 2>&1; then
      free_vram="$(nvidia-smi --query-gpu=memory.free --format=csv,noheader,nounits 2>/dev/null | head -n1 | tr -d '[:space:]' || true)"
      if [[ "$free_vram" =~ ^[0-9]+$ ]] && [ "$free_vram" -lt 512 ]; then
        notify-send -u critical -a hyprlock "Auto-lock skipped" \
          "GPU VRAM is low (''${free_vram} MiB free). Quit the game or lock manually." 2>/dev/null || true
        exit 0
      fi
    fi

    exec ${pkgs-unstable.hyprlock}/bin/hyprlock
  '';
in
{
  imports = [
    # inputs.vicinae.homeManagerModules.default
    ./notifications.nix
  ];

  wayland.windowManager.hyprland.enable = true;
  home.sessionVariables.NIXOS_OZONE_WL = "1";

  programs.mangohud = {
    enable = true;
    enableSessionWide = true;
    settings = {
      toggle_hud = "Shift_L+F12";
      no_display = true;
      
      cpu_temp = true;
      gpu_temp = true;
      throttling_status = true;

      procmem = true;
      procmem_shared = true;
      procmem_virt = true;
      ram = true;
      vram = true;
      gpu_core_clock = true;
      gpu_mem_clock = true;
      gpu_voltage = true;
      swap = true;
      resolution = true;
      show_fps_limit = true;

      io_read = true;
      io_write = true;

      frametime = true;

      arch = true;
      display_server = true;
      gamemode = true;
      wine = true;
    };
  };

  # Hyprland Config
  wayland.windowManager.hyprland = {
    configType = "lua";

    extraConfig = /* lua */ ''
      -- Values injected by Nix for the Lua config in ./hyprland.lua.
      local nix = {
        shell = "${defaultUserShell}";
        hy3_plugin = "${pkgs.hyprlandPlugins.hy3}/lib/libhy3.so";
        cursor_theme = "${cursor_theme}";
        cursor_size = "${toString cursor_size}";
        controller_doubletap = "${controllerDoubletap}";
      }
    '' + builtins.readFile ./hyprland.lua;
  };

  # Wallpaper
  home.file.".local/share/wallpapers/wallpaper".source = "${wallpaper}";

  programs.hyprlock = {
    enable = true;
    # 0.9.5 crashes when an output is hotplugged while the session is locked
    # (e.g. KVM/monitor input switch), leaving Hyprland stuck on the
    # "lockdead" screen. 0.9.7 contains the output/session-lock surface fixes.
    package = pkgs-unstable.hyprlock;
  };

  gtk = {
    enable = true;
  };

  services.clipse.enable = true;

  services.hyprpaper = {
    enable = true;
    settings = {
      splash = false;
      wallpaper = [
        {
          # hyprpaper requires the monitor key first in each wallpaper block.
          # "*" applies to every output (empty strings are dropped by Hyprlang).
          monitor = "*";
          path = "${wallpaper}";
        }
      ];
    };
  };

  services.hypridle = {
    enable = true;
    settings = {
        general = {
          # The hypridle unit's PATH is pinned to the system hyprlock 0.9.5,
          # which crashes on output hotplug. Use the absolute 0.9.7 path and a
          # guard that refuses to lock when VRAM is too low to render the lock
          # surface. "pidof" avoids starting multiple hyprlock instances.
          lock_cmd = "pidof hyprlock || ${hyprlockGuard}";
          # before_sleep_cmd = "loginctl lock-session";    # lock before suspend.
          # after_sleep_cmd = "hyprctl dispatch dpms on"; # to avoid having to press a key twice to turn on the display.
        };

      listener = [
        # {
        #   timeout = 150;                                  # 2.5min.
        #   "on-timeout" = "brightnessctl -s set 10";       # set monitor backlight to minimum, avoid 0 on OLED monitor.
        #   "on-resume" = "brightnessctl -r";               # monitor backlight restore.
        # }
        {
          timeout = 600;                                    # 10min
          on-timeout = "loginctl lock-session";             # lock screen when timeout has passed
        }

        # {
        #   timeout = 1800;                                   # 30min
        #   on-timeout = "hyprctl dispatch dpms off";         # screen off when timeout has passed
        #   on-resume = "hyprctl dispatch dpms on";           # screen on when activity is detected after timeout has fired.
        # }
        # {
        #   timeout = 1800;                                 # 30min
        #   on-timeout = "systemctl suspend";               # suspend pc
        # }
      ];
    };
  };
}
