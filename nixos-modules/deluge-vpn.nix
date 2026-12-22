{ config, lib, pkgs, ... }:

# Route only Deluge's traffic through a PIA OpenVPN tunnel and drop anything
# that tries to leave another way.
#
# How it fits together:
#   * PIA's legacy `*.privacy.network` / port 1198 fleet is retired: it still
#     completes the handshake and answers on the gateway, but no longer
#     forwards traffic. This module uses the current next-gen network instead:
#     at start it exchanges the account credentials for a token, picks a live
#     `openvpn_udp` server from PIA's server list, and writes an OpenVPN
#     config (AES-256-CBC/SHA256, port 8080) into /run/pia. Nothing has to be
#     downloaded by hand on a fresh machine.
#   * openvpn-pia runs with `route-nopull`, so the host's default route is
#     untouched.
#   * When the tunnel comes up, a uid-scoped policy route sends every packet
#     owned by the deluge user into routing table <routingTable>, whose default
#     is the tunnel device.
#   * deluged is started with --interface/--outgoing-interface pointed at the
#     tunnel, and gets its own /etc/resolv.conf so DNS goes through the tunnel
#     too.
#   * An iptables chain drops all other traffic from the deluge uid. It is the
#     killswitch: if the tunnel goes down, Deluge has nowhere to leak to.
#   * NixOS' strict reverse-path filter is bypassed for the tunnel device;
#     otherwise it drops every reply that arrives on it.
#
let
  cfg = config.delugeVpn;

  uid = toString config.ids.uids.deluge;
  delugeConfigDir = "${config.services.deluge.dataDir}/.config/deluge";

  piaRuntimeDir = "/run/pia";

  # 4096-bit CA used by PIA's next-gen servers. It is public and stable; the
  # hash pins it. Refresh with:
  #   nix store prefetch-file --hash-type sha256 --json --name ca.rsa.4096.crt \
  #     https://raw.githubusercontent.com/pia-foss/manual-connections/master/ca.rsa.4096.crt
  piaCa = pkgs.fetchurl {
    url = cfg.piaCaUrl;
    hash = cfg.piaCaHash;
  };

  # Picks a random live openvpn_udp server for the requested region out of the
  # JSON returned by serverlist.piaservers.net (which has a signature line
  # after the JSON, hence raw_decode).
  piaServerPicker = pkgs.writeText "pia-pick-server.py" ''
    import json, random, sys

    raw = open(sys.argv[1]).read().lstrip()
    obj, _ = json.JSONDecoder().raw_decode(raw)
    region = sys.argv[2]
    ips = [
        entry["ip"]
        for r in obj["regions"]
        if r["id"] == region
        for entry in r["servers"].get("ovpnudp", [])
    ]
    if not ips:
        sys.exit(f"PIA region {region} has no openvpn_udp servers")
    random.shuffle(ips)
    print(ips[0])
  '';

  # @SERVER@ is substituted with a live IP at service start.
  piaClientTemplate = pkgs.writeText "pia-client.ovpn.template" ''
    client
    dev ${cfg.interface}
    dev-type tun
    proto udp
    remote @SERVER@ 8080
    cipher aes-256-cbc
    auth sha256
    tls-client
    remote-cert-tls server
    auth-user-pass ${piaRuntimeDir}/cred
    ca ${piaCa}
    auth-nocache
    reneg-sec 0
    nobind
    persist-key
    persist-tun
    resolv-retry infinite
    # PIA pushes redirect-gateway; keep the host's routing table untouched.
    route-nopull
    disable-occ
    verb 3
  '';
in
{
  options.delugeVpn = {
    enable = lib.mkEnableOption "PIA-only networking for the Deluge daemon";

    piaRegion = lib.mkOption {
      type = lib.types.str;
      default = "us_south_west";
      description = ''
        PIA region id to pick servers from, as used by
        `serverlist.piaservers.net` (for example `us_south_west`,
        `us_california`, `nl_netherlands`). A random live `openvpn_udp`
        server in that region is chosen at every start.
      '';
    };

    piaServerIp = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Pin one PIA server IP instead of choosing a live one from the server
        list. Useful for debugging; leave `null` in normal use.
      '';
    };

    piaTokenUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://www.privateinternetaccess.com/api/client/v2/token";
      description = "PIA token endpoint used to turn the account credentials into a 24h token.";
    };

    piaServerListUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://serverlist.piaservers.net/vpninfo/servers/v6";
      description = "PIA server list used to pick a live `openvpn_udp` server.";
    };

    piaCaUrl = lib.mkOption {
      type = lib.types.str;
      default = "https://raw.githubusercontent.com/pia-foss/manual-connections/master/ca.rsa.4096.crt";
      description = "CA certificate used by PIA's next-gen servers.";
    };

    piaCaHash = lib.mkOption {
      type = lib.types.str;
      default = "sha256-Mumx0UM+qXYU8qFMbjWOP1fAVwzJ9rLugSaZumlsZqs=";
      description = "SRI hash of {option}`piaCaUrl`.";
    };

    authFile = lib.mkOption {
      type = lib.types.str;
      description = ''
        Path to a file containing the PIA username on the first line and the
        password on the second. Typically a sops-nix secret.
      '';
    };

    interface = lib.mkOption {
      type = lib.types.str;
      default = "pia";
      description = "Name of the tun device the tunnel runs on.";
    };

    routingTable = lib.mkOption {
      type = lib.types.int;
      default = 83;
      description = "Policy-routing table number used for the Deluge traffic.";
    };

    dns = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "10.0.0.242" "10.0.0.243" ];
      description = ''
        Nameservers handed to deluged only. PIA serves DNS inside the tunnel
        on these addresses; the host resolver is left untouched. 10.0.0.241 is
        deliberately avoided because it enables PIA's MACE filtering.
      '';
    };

    downloadDir = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = ''
        Directory Deluge should be able to write to. When set, a tmpfiles rule
        makes it group-writable for {option}`sharedGroup`.
      '';
    };

    downloadOwner = lib.mkOption {
      type = lib.types.str;
      default = "grant";
      description = "Owner kept on {option}`downloadDir`.";
    };

    sharedGroup = lib.mkOption {
      type = lib.types.str;
      default = "users";
      description = ''
        Group shared with {option}`downloadDir`. deluged is added to it so it
        can write there without owning the directory.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.deluge.enable;
        message = "delugeVpn.enable requires services.deluge.enable.";
      }
    ];

    services.openvpn.servers.pia = {
      autoStart = true;
      updateResolvConf = false;
      # Everything (remote, credentials, CA, ciphers) is generated at start.
      config = "config ${piaRuntimeDir}/client.ovpn";

      # Runs every time the tunnel is (re)established, so the policy route
      # follows reconnects and IP changes.
      up = ''
        ${pkgs.iproute2}/bin/ip route replace default dev ${cfg.interface} table ${toString cfg.routingTable}
        ${pkgs.iproute2}/bin/ip rule add uidrange ${uid}-${uid} table ${toString cfg.routingTable} priority 1000 2>/dev/null || true
      '';

      down = ''
        ${pkgs.iproute2}/bin/ip rule del uidrange ${uid}-${uid} table ${toString cfg.routingTable} priority 1000 2>/dev/null || true
      '';
    };

    # Generate /run/pia/{cred,client.ovpn} before OpenVPN starts. Runs on every
    # start, so the 24h token is always fresh and a rotated PIA server IP is
    # picked up.
    systemd.services.openvpn-pia = {
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      path = [ pkgs.coreutils pkgs.curl pkgs.python3 pkgs.gnused ];
      serviceConfig = {
        RestartSec = 10;
        TimeoutStartSec = "3min";
      };
      preStart = ''
        set -eu
        install -d -m 0700 ${piaRuntimeDir}

        # Account credentials -> 24h token, PIA's auth method on the next-gen
        # network. Fails closed: no token means no tunnel, and the killswitch
        # then keeps Deluge offline.
        curl -fsS --retry 2 --retry-delay 2 --max-time 20 \
          -X POST ${cfg.piaTokenUrl} \
          --form "username=$(head -n1 ${cfg.authFile})" \
          --form "password=$(tail -n1 ${cfg.authFile})" \
          -o ${piaRuntimeDir}/token.json

        token=$(python3 -c \
          'import json,sys; print(json.load(open(sys.argv[1]))["token"])' \
          ${piaRuntimeDir}/token.json)
        printf '%s\n%s\n' "''${token:0:62}" "''${token:62}" > ${piaRuntimeDir}/cred
        chmod 600 ${piaRuntimeDir}/cred

        ${lib.optionalString (cfg.piaServerIp == null) ''
          curl -fsS --retry 2 --retry-delay 2 --max-time 20 \
            ${cfg.piaServerListUrl} -o ${piaRuntimeDir}/servers.json
          server=$(python3 ${piaServerPicker} ${piaRuntimeDir}/servers.json ${cfg.piaRegion})
        ''}
        ${lib.optionalString (cfg.piaServerIp != null) ''
          server=${cfg.piaServerIp}
        ''}

        sed "s|@SERVER@|$server|" ${piaClientTemplate} > ${piaRuntimeDir}/client.ovpn
        chmod 600 ${piaRuntimeDir}/client.ovpn
      '';
    };

    # Give deluged a resolv.conf whose only server is reached through the
    # tunnel, without touching the host resolver.
    environment.etc."deluge/resolv.conf".text = ''
      ${lib.concatMapStrings (server: "nameserver ${server}\n") cfg.dns}
    '';

    systemd.services.deluged = {
      # Start after the tunnel so the interfaces exist, but do not couple
      # shutdown: if OpenVPN reconnects, the killswitch keeps Deluge safe and
      # the daemon just retries its connections.
      wants = [ "openvpn-pia.service" ];
      after = [ "openvpn-pia.service" ];

      serviceConfig = {
        # The upstream module has no option for the interfaces, so extend the
        # same command line.
        ExecStart = lib.mkForce ''
          ${config.services.deluge.package}/bin/deluged \
            --do-not-daemonize \
            --config ${delugeConfigDir} \
            --interface ${cfg.interface} \
            --outgoing-interface ${cfg.interface}
        '';
        SupplementaryGroups = [ cfg.sharedGroup ];
        BindReadOnlyPaths = [ "/etc/deluge/resolv.conf:/etc/resolv.conf" ];
      };
    };

    systemd.tmpfiles.settings = lib.mkIf (cfg.downloadDir != null) {
      "10-deluge-downloads" = {
        "${cfg.downloadDir}".z = {
          user = cfg.downloadOwner;
          group = cfg.sharedGroup;
          mode = "2775";
        };
      };
    };

    # Killswitch. Only lo and the tunnel are allowed for the deluge uid; the
    # daemon talks to deluge-web over loopback, so that has to stay open.
    networking.firewall.extraCommands = ''
      iptables -w -N deluge-vpn 2>/dev/null || iptables -w -F deluge-vpn || true
      iptables -w -A deluge-vpn -o lo -j RETURN || true
      iptables -w -A deluge-vpn -o ${cfg.interface} -j RETURN || true
      iptables -w -A deluge-vpn -j DROP || true
      iptables -w -C OUTPUT -m owner --uid-owner ${uid} -j deluge-vpn 2>/dev/null \
        || iptables -w -I OUTPUT 1 -m owner --uid-owner ${uid} -j deluge-vpn || true

      ip6tables -w -N deluge-vpn6 2>/dev/null || ip6tables -w -F deluge-vpn6 || true
      ip6tables -w -A deluge-vpn6 -o lo -j RETURN || true
      ip6tables -w -A deluge-vpn6 -o ${cfg.interface} -j RETURN || true
      ip6tables -w -A deluge-vpn6 -j DROP || true
      ip6tables -w -C OUTPUT -m owner --uid-owner ${uid} -j deluge-vpn6 2>/dev/null \
        || ip6tables -w -I OUTPUT 1 -m owner --uid-owner ${uid} -j deluge-vpn6 || true

      # NixOS' strict reverse-path filter (networking.firewall.checkReversePath)
      # drops replies arriving on the tunnel: their reverse route is the normal
      # default route via the physical NIC, not the tunnel. The tunnel is a
      # trusted interface, so skip the rpfilter chain for it. Everything else
      # keeps the strict check.
      iptables -w -t mangle -C PREROUTING -i ${cfg.interface} -j ACCEPT 2>/dev/null \
        || iptables -w -t mangle -I PREROUTING 1 -i ${cfg.interface} -j ACCEPT
    '';

    networking.firewall.extraStopCommands = ''
      iptables -w -D OUTPUT -m owner --uid-owner ${uid} -j deluge-vpn 2>/dev/null || true
      ip6tables -w -D OUTPUT -m owner --uid-owner ${uid} -j deluge-vpn6 2>/dev/null || true
      iptables -w -t mangle -D PREROUTING -i ${cfg.interface} -j ACCEPT 2>/dev/null || true
    '';
  };
}
