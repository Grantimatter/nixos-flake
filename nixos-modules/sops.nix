{ inputs, ... }: {
  imports = [ inputs.sops-nix.nixosModules.default ];

  sops = {
    age.keyFile = "/home/grant/.config/sops/age/keys.txt";

    secrets."openrouter-key" = {
      sopsFile = ../nixos-configurations/nixos-desktop/sops/openrouter-key.yaml;
      format = "binary";
    };

    secrets."opencode-zen-key" = {
      sopsFile = ../nixos-configurations/nixos-desktop/sops/opencode-zen-key.yaml;
      format = "binary";
    };

    secrets."opencode-go-key" = {
      sopsFile = ../nixos-configurations/nixos-desktop/sops/opencode-zen-key.yaml;
      format = "binary";
    };

    secrets."jev-openrouter-key" = {
      sopsFile = ../nixos-configurations/nixos-desktop/sops/openrouter-key.yaml;
      format = "binary";
      owner = "grant";
    };

    secrets."searx-env" = {
      sopsFile = ../nixos-configurations/nixos-desktop/sops/searx-env;
      format = "binary";
    };

    # PIA OpenVPN credentials: username on line 1, password on line 2.
    secrets."pia-openvpn-auth" = {
      sopsFile = ../nixos-configurations/nixos-desktop/sops/pia-openvpn-auth;
      format = "binary";
    };

    # Env file for the Cur8 -> Discord shows bot: DISCORD_TOKEN=...
    secrets."cur8-discord-bot-env" = {
      sopsFile = ../nixos-configurations/nixos-desktop/sops/cur8-discord-bot-env;
      format = "binary";
      owner = "grant";
    };
  };
}
