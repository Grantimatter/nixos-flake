{ lib, config, pkgs, ... }:

let
  ewwPkg = config.programs.eww.package;

  ewwScripts = pkgs.symlinkJoin {
    name = "eww-scripts";
    paths = with pkgs; [
      (writeShellScriptBin "eww-workspaces" ''
        active=$(hyprctl activeworkspace -j | ${jq}/bin/jq '.id')
        hyprctl workspaces -j | ${jq}/bin/jq "map({id: .id, name: .name, windows: .windows, active: (.id == $active)})"
      '')
      (writeShellScriptBin "eww-audio" ''
        info=$(${pulseaudio}/bin/pactl -f json info 2>/dev/null || echo '{}')
        sinks=$(${pulseaudio}/bin/pactl -f json list sinks 2>/dev/null || echo '[]')
        sources=$(${pulseaudio}/bin/pactl -f json list sources 2>/dev/null || echo '[]')
        inputs=$(${pulseaudio}/bin/pactl -f json list sink-inputs 2>/dev/null || echo '[]')
        ${jq}/bin/jq -nc \
          --argjson info "$info" \
          --argjson sinks "$sinks" \
          --argjson sources "$sources" \
          --argjson inputs "$inputs" '
            def vol: (try ([.volume[]? | .value_percent | rtrimstr("%") | tonumber] | max) // 0);
            ($info.default_sink_name // "") as $dsink |
            ($info.default_source_name // "") as $dsrc |
            ($sinks[]? | select(.name == $dsink)) as $sink |
            ($sources[]? | select(.name == $dsrc)) as $src |
            {
              default_sink: $dsink,
              sink_name: ($sink.description // "No output"),
              volume: ($sink | vol),
              muted: ($sink.mute // false),
              sinks: [$sinks[]? | {name: .name, description: .description, active: (.name == $dsink)}],
              default_source: $dsrc,
              source_name: ($src.description // "No input"),
              source_volume: ($src | vol),
              source_muted: ($src.mute // false),
              sources: [$sources[]? | select(.name | endswith(".monitor") | not) | {name: .name, description: .description, active: (.name == $dsrc)}],
              mixer: [$inputs[]? | {
                index: .index,
                app: (.properties["application.name"] // .properties["media.name"] // "Application"),
                media: (if (.properties["media.name"] // "") == "(null)" then "" else (.properties["media.name"] // "") end),
                volume: vol,
                muted: (.mute // false)
              }],
              mixer_count: ($inputs | length)
            }'
      '')
      (writeShellScriptBin "eww-audio-up" ''
        ${pulseaudio}/bin/pactl set-sink-volume @DEFAULT_SINK@ +5%
      '')
      (writeShellScriptBin "eww-audio-down" ''
        ${pulseaudio}/bin/pactl set-sink-volume @DEFAULT_SINK@ -5%
      '')
      (writeShellScriptBin "eww-audio-mute" ''
        ${pulseaudio}/bin/pactl set-sink-mute @DEFAULT_SINK@ toggle
      '')
      (writeShellScriptBin "eww-audio-set-sink" ''
        ${pulseaudio}/bin/pactl set-default-sink "$1"
      '')
      (writeShellScriptBin "eww-audio-set-source" ''
        ${pulseaudio}/bin/pactl set-default-source "$1"
      '')
      (writeShellScriptBin "eww-audio-set-volume" ''
        value=$(printf '%.0f' "$1")
        ${pulseaudio}/bin/pactl set-sink-volume @DEFAULT_SINK@ "$value%"
      '')
      (writeShellScriptBin "eww-source-set-volume" ''
        value=$(printf '%.0f' "$1")
        ${pulseaudio}/bin/pactl set-source-volume @DEFAULT_SOURCE@ "$value%"
      '')
      (writeShellScriptBin "eww-source-up" ''
        ${pulseaudio}/bin/pactl set-source-volume @DEFAULT_SOURCE@ +5%
      '')
      (writeShellScriptBin "eww-source-down" ''
        ${pulseaudio}/bin/pactl set-source-volume @DEFAULT_SOURCE@ -5%
      '')
      (writeShellScriptBin "eww-source-mute" ''
        ${pulseaudio}/bin/pactl set-source-mute @DEFAULT_SOURCE@ toggle
      '')
      (writeShellScriptBin "eww-mixer-volume" ''
        ${pulseaudio}/bin/pactl set-sink-input-volume "$1" "$2"
      '')
      (writeShellScriptBin "eww-mixer-set-volume" ''
        value=$(printf '%.0f' "$2")
        ${pulseaudio}/bin/pactl set-sink-input-volume "$1" "$value%"
      '')
      (writeShellScriptBin "eww-mixer-mute" ''
        ${pulseaudio}/bin/pactl set-sink-input-mute "$1" toggle
      '')
      (writeShellScriptBin "eww-network" ''
        ssid=$(${networkmanager}/bin/nmcli -t -f active,ssid device wifi list 2>/dev/null | ${gnugrep}/bin/grep "^yes" | cut -d: -f2 | head -1)
        signal=$(${networkmanager}/bin/nmcli -t -f active,signal device wifi list 2>/dev/null | ${gnugrep}/bin/grep "^yes" | cut -d: -f2 | head -1)
        connected=false
        [ -n "''${ssid:-}" ] && connected=true
        radio=$(${networkmanager}/bin/nmcli radio wifi 2>/dev/null || echo "disabled")
        connections=$(${networkmanager}/bin/nmcli -t -f DEVICE,TYPE,STATE,CONNECTION device status 2>/dev/null \
          | ${gnugrep}/bin/grep -E ':(ethernet|wifi):connected' \
          | ${jq}/bin/jq -R -s 'split("\n") | map(select(length > 0) | split(":") | {device: .[0], type: .[1], connection: (.[3] // "")})')
        networks=$(${networkmanager}/bin/nmcli -t -f ssid,signal,bars,security device wifi list 2>/dev/null \
          | head -20 \
          | ${jq}/bin/jq -R -s 'split("\n") | map(select(length > 0) | split(":") | {ssid: .[0], signal: (.[1]|tonumber), bars: .[2], security: .[3]}) | map(select(.ssid != "")) | sort_by(-.signal) | unique_by(.ssid)')
        ${jq}/bin/jq -nc \
          --arg ssid "''${ssid:-}" \
          --argjson signal "''${signal:-0}" \
          --argjson connected "$connected" \
          --arg radio "$radio" \
          --argjson connections "$connections" \
          --argjson networks "$networks" \
          '{ssid: $ssid, signal: $signal, connected: $connected, radio: $radio, connections: $connections, connections_count: ($connections | length), networks: $networks, networks_count: ($networks | length)}'
      '')
      (writeShellScriptBin "eww-wifi-toggle" ''
        if [ "$(${networkmanager}/bin/nmcli radio wifi 2>/dev/null)" = "enabled" ]; then
          ${networkmanager}/bin/nmcli radio wifi off
        else
          ${networkmanager}/bin/nmcli radio wifi on
        fi
      '')
      (writeShellScriptBin "eww-bluetooth" ''
        show=$(${bluez}/bin/bluetoothctl show 2>/dev/null || true)
        powered=false
        printf '%s\n' "$show" | ${gnugrep}/bin/grep -q 'Powered: yes' && powered=true
        discovering=false
        printf '%s\n' "$show" | ${gnugrep}/bin/grep -q 'Discovering: yes' && discovering=true
        adapter=$(printf '%s\n' "$show" | ${gnugrep}/bin/grep -m1 '^Controller' | awk '{print $2}')
        connected=$(${bluez}/bin/bluetoothctl devices Connected 2>/dev/null | awk '{print $2}' || true)
        paired=$(${bluez}/bin/bluetoothctl devices Paired 2>/dev/null | awk '{print $2}' || true)
        devices=$(${bluez}/bin/bluetoothctl devices 2>/dev/null | while read -r _ mac name; do
          [ -n "''${mac:-}" ] || continue
          is_connected=false
          is_paired=false
          case " $(printf '%s' "$connected" | tr '\n' ' ') " in *" $mac "*) is_connected=true ;; esac
          case " $(printf '%s' "$paired" | tr '\n' ' ') " in *" $mac "*) is_paired=true ;; esac
          ${jq}/bin/jq -nc \
            --arg mac "$mac" \
            --arg name "''${name:-$mac}" \
            --argjson connected "$is_connected" \
            --argjson paired "$is_paired" \
            '{mac: $mac, name: $name, connected: $connected, paired: $paired}'
        done | ${jq}/bin/jq -s 'sort_by([(if .connected then 0 else 1 end), .name])')
        ${jq}/bin/jq -nc \
          --argjson powered "$powered" \
          --argjson discovering "$discovering" \
          --arg adapter "''${adapter:-}" \
          --argjson devices "$devices" \
          '{powered: $powered, discovering: $discovering, adapter: $adapter, devices: $devices, device_count: ($devices | length)}'
      '')
      (writeShellScriptBin "eww-bluetooth-toggle" ''
        if ${bluez}/bin/bluetoothctl show 2>/dev/null | ${gnugrep}/bin/grep -q 'Powered: yes'; then
          ${bluez}/bin/bluetoothctl power off
        else
          ${bluez}/bin/bluetoothctl power on
        fi
      '')
      (writeShellScriptBin "eww-bluetooth-connect" ''
        exec ${bluez}/bin/bluetoothctl connect "$1"
      '')
      (writeShellScriptBin "eww-bluetooth-disconnect" ''
        exec ${bluez}/bin/bluetoothctl disconnect "$1"
      '')
      (writeShellScriptBin "eww-bluetooth-scan" ''
        ${bluez}/bin/bluetoothctl --timeout 12 scan on >/dev/null 2>&1 || true
      '')
      (writeShellScriptBin "eww-system" ''
        cpu=$(awk '/^cpu / {total=$2+$3+$4+$5+$6+$7+$8; idle=$5; printf "%.0f", (total-idle)/total*100}' /proc/stat)
        mem=$(awk '/MemTotal/ {t=$2} /MemAvailable/ {a=$2} END {printf "%.0f", (t-a)/t*100}' /proc/meminfo)
        disk=$(df -h / 2>/dev/null | awk 'NR==2 {gsub(/%/,""); print $5}')
        secs=$(awk '{print int($1)}' /proc/uptime)
        days=$((secs / 86400))
        hours=$(( (secs % 86400) / 3600 ))
        mins=$(( (secs % 3600) / 60 ))
        uptime=""
        [ "$days" -gt 0 ] && uptime="''${days}d"
        [ "$hours" -gt 0 ] && uptime="''${uptime} ''${hours}h"
        uptime="''${uptime} ''${mins}m"
        ${jq}/bin/jq -nc \
          --argjson cpu "$cpu" \
          --argjson mem "$mem" \
          --argjson disk "''${disk:-0}" \
          --arg uptime "$uptime" \
          '{cpu: $cpu, memory: $mem, disk: $disk, uptime: $uptime}'
      '')
      (writeShellScriptBin "eww-wifi-disconnect" ''
        iface=$(${networkmanager}/bin/nmcli -t -f type,device device status 2>/dev/null | ${gnugrep}/bin/grep "^wifi" | cut -d: -f2)
        [ -n "$iface" ] && ${networkmanager}/bin/nmcli device disconnect "$iface"
      '')
    ];
  };

  ewwDockToggle = pkgs.writeShellScriptBin "eww-dock-toggle" ''
    # Match the exact window name: `active-windows` would also match the
    # always-mapped `topdock-trigger` when grepping for "dock".
    if ! ${ewwPkg}/bin/eww list-windows 2>/dev/null | ${pkgs.gnugrep}/bin/grep -qx "dock"; then
      ${ewwPkg}/bin/eww open dock 2>/dev/null
    else
      ${ewwPkg}/bin/eww close dock 2>/dev/null
    fi
  '';

  ewwStart = pkgs.writeShellScriptBin "eww-start" ''
    ${ewwPkg}/bin/eww daemon 2>/dev/null || true
    for _ in $(seq 1 50); do
      ${ewwPkg}/bin/eww ping >/dev/null 2>&1 && break
      sleep 0.1
    done
    # The hot-corner/hot-edge trigger must stay mapped for hover to work.
    ${ewwPkg}/bin/eww open topdock-trigger >/dev/null 2>&1 || true
  '';
in {
  home.packages = with pkgs; [ ewwScripts jq ewwStart ];

  programs.eww = {
    enable = true;
  };

  xdg.configFile."eww".source = ./config;
  xdg.configFile."eww".recursive = true;

  wayland.windowManager.hyprland.settings = {
    on = lib.mkAfter [
      {
        _args = [
          "hyprland.start"
          (lib.generators.mkLuaInline ''
            function()
              hl.exec_cmd("${ewwStart}/bin/eww-start")
            end
          '')
        ];
      }
    ];

    bind = lib.mkAfter [
      {
        _args = [
          "SUPER + SPACE"
          (lib.generators.mkLuaInline ''
            hl.dsp.exec_cmd("${ewwDockToggle}/bin/eww-dock-toggle")
          '')
        ];
      }
    ];
  };
}
