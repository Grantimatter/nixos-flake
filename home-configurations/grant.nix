{ pkgs, inputs, ... }:
let
  pkgs-unstable = import inputs.nixpkgs-unstable {
    inherit (pkgs.stdenv.hostPlatform) system;
    config.allowUnfree = true;
    overlays = import ../pkgs/default.nix;
  };
  email = "grantwiswell@proton.me";

  jevCode = pkgs.fetchFromGitHub {
    owner = "FrancoisChastel";
    repo = "jev-code";
    rev = "v0.3.0";
    hash = "sha256-rblC5H7xCbnVQxlINvT2QsPdMq2fxCGUxY2D45gFP08=";
  };

  # Upstream's package-lock.json omits `integrity` for a few optional Pi
  # dependencies, which makes `prefetch-npm-deps` abort. Patch them in so the
  # npm dependencies can be fetched reproducibly. These packages are not used
  # by the MCP server (only integrations/pi imports them).
  jevCodeLockFix = pkgs.writeText "jev-code-lock-integrity.py" ''
    import json
    import sys

    integrities = {
        "node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/chord": "sha512-bg7IkJGFcEaMqqYgOGUiq5Ky9RghpRfrlZ8I/v/1b4bBZ02A7t3E+6uhPRbadwWb/kWsnVFbZsqOKRN4a3LLCg==",
        "node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-agent-core": "sha512-Zev3B0HK7YS5A4EZQ2XnEqiJuirx6QBiltJ+LpmjV5a/+2IU0cfKtIfnkNkORK707XOvKBY2WRtk7cAwHpbh2Q==",
        "node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-ai": "sha512-X/3PfQBnnoeVdO9Cv8zHghUMglzlgNZYGNzoPnbRoGnHl3Rw3TlA2UKSUB7BRHUOxMryHXYa8dnjWZlbRheDZA==",
        "node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-telemetry": "sha512-MC6TRQH5lgMXpcN+Vku2WMI2T8BsiUPzMQHGo81uqFZD3/9O79WWJAysEDGuzduP6R4tvtgwMLwmqIxynM10JQ==",
        "node_modules/@earendil-works/pi-coding-agent/node_modules/@earendil-works/pi-tui": "sha512-YEH2vRyOeiO7hhN6j6AE6YwKSq2Kz2f3XR8bj1TbR+aGE/JsnY1hLPMI2pvaZfRM1n9Y00tejxFQ4zbzvF7nkQ==",
    }

    path = sys.argv[1]
    with open(path) as handle:
        lock = json.load(handle)
    for package, integrity in integrities.items():
        lock["packages"][package]["integrity"] = integrity
    with open(path, "w") as handle:
        json.dump(lock, handle, indent=2)
  '';

  jevCodeSrc = pkgs.runCommand "jev-code-0.3.0-source" {
    nativeBuildInputs = [ pkgs.python3 ];
  } ''
    cp -r ${jevCode} $out
    chmod -R u+w $out
    python3 ${jevCodeLockFix} $out/package-lock.json
  '';

  # Build jev-code from source instead of shelling out to `npx` at runtime, so
  # the MCP server starts offline and does not need Node.js on PATH.
  jevCodePkg = pkgs.buildNpmPackage {
    pname = "jev-code";
    version = "0.3.0";
    src = jevCodeSrc;
    npmDepsHash = "sha256-+lYT2IuzndHVHqDLSNjZH57gqfDnv+I5KBxrDDRjDVg=";
    npmDepsFetcherVersion = 2;
    doCheck = false;
  };

  jevMcp = pkgs.writeShellScriptBin "jev-mcp" ''
    if [ -r /run/secrets/jev-openrouter-key ]; then
      export OPENROUTER_API_KEY="$(cat /run/secrets/jev-openrouter-key)"
    fi
    exec ${jevCodePkg}/bin/jev-code mcp
  '';

  opencode-v2-pkgs = inputs.opencode-v2-nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system};
  opencodeV2 = (opencode-v2-pkgs.callPackage "${inputs.opencode-v2}/nix/opencode.nix" {
    node_modules = opencode-v2-pkgs.callPackage "${inputs.opencode-v2}/nix/node_modules.nix" {
      rev = inputs.opencode-v2.shortRev or "8a8bd62";
      hash = "sha256-8c/wmYczopurElpy8jNYH66TlHG8RAQ1FGSGKqbQEaA=";
    };
  }).overrideAttrs (_: {
    postInstall = "";
    doInstallCheck = false;
  });

  # The opencode-mem plugin bundles onnxruntime-node, whose native binding
  # (onnxruntime_binding.node) links against libstdc++.so.6 but has no RUNPATH
  # entry for it. On NixOS that library is not on the default loader path, so
  # the memory plugin fails with:
  #   libstdc++.so.6: cannot open shared object file: No such file or directory
  # Put the C++ runtime on LD_LIBRARY_PATH for the opencode process so plugins
  # loaded in-process can resolve it.
  opencodeV2WithLibs = pkgs.symlinkJoin {
    name = "${opencodeV2.name}-libstdcxx";
    paths = [ opencodeV2 ];
    inherit (opencodeV2) meta;
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/opencode \
        --prefix LD_LIBRARY_PATH : ${pkgs.lib.makeLibraryPath [ pkgs.stdenv.cc.cc.lib ]}
    '';
  };
in
{
  home = {
    username = "grant";
    stateVersion = "23.11";
    homeDirectory = "/home/grant";
  };

  programs.foliate = {
    enable = true;
  };

  programs.git = {
    enable = true;
    lfs.enable = true;
    settings = {
      user.name = "Grant Wiswell";
      user.email = email;
      init.defaultBranch = "main";
    };
  };

  programs.jujutsu = {
    enable = true;
    settings = {
      user.name = "Grant Wiswell";
      user.email = email;
    };
  };

  programs.claude-code = {
    enable = true;
    package = pkgs-unstable.claude-code;
  };

  programs.opencode = {
    enable = true;
    package = opencodeV2WithLibs;
    settings = {
      autoupdate = false;
      plugins = [ "opencode-mem@2.36.1" ];
      mcp.servers.jev = {
        type = "local";
        command = [ "${jevMcp}/bin/jev-mcp" ];
        codemode = false;
      };
    };
    skills.jev = "${jevCode}/skills/jev";
  };

  xdg.configFile."opencode/cli.json".text = builtins.toJSON {
    theme.name = "catppuccin";
  };

  xdg.configFile."opencode/opencode-mem.jsonc".text = builtins.toJSON {
    autoCaptureEnabled = true;
    opencodeProvider = "opencode-go";
    opencodeModel = "inherit";
  };

  home.packages = with (pkgs-unstable); [
    claude-monitor
    claude-agent-acp
    opencode-monitor
    soundshow
  ];

  xdg.desktopEntries.soundshow = {
    name = "Sound Show";
    genericName = "Soundboard";
    comment = "Soundboard for live performances";
    exec = "soundshow %U";
    icon = "soundshow";
    categories = [ "AudioVideo" "Audio" ];
    terminal = false;
    settings.StartupWMClass = "SoundShow";
  };

  xdg.dataFile."icons/hicolor/405x405/apps/soundshow.png".source =
    "${pkgs-unstable.soundshow.appimageContents}/usr/share/icons/hicolor/405x405/apps/SoundShow.png";

  xdg.mimeApps = {
    enable = true;

    defaultApplications = {
      # Web Browser
      "text/html" = ["zen-twilight.desktop"];
      "application/pdf" = ["zen-twilight.desktop"];
      "application/x-extension-htm" = ["zen-twilight.desktop"];
      "application/x-extension-html"= ["zen-twilight.desktop"]; 
      "application/x-extension-shtml"= ["zen-twilight.desktop"]; 
      "application/x-extension-xht"= ["zen-twilight.desktop"]; 
      "application/x-extension-xhtml"= ["zen-twilight.desktop"]; 
      "application/xhtml+xml"= ["zen-twilight.desktop"]; 
      "x-scheme-handler/chrome"=["zen-twilight.desktop"];
      "x-scheme-handler/discord"=["vesktop.desktop"];
      "x-scheme-handler/http"=["zen-twilight.desktop"];
      "x-scheme-handler/https"=["zen-twilight.desktop"];
      "inode/directory"=["com.system76.CosmicFiles.desktop"];
      "org/gtk/Settings/FileChooser"=["com.system76.CosmicFiles.desktop"];

      # Media
      "image/jpeg" = ["org.gnome.Loupe.desktop"];
      "image/png" = ["org.gnome.Loupe.desktop"];
    };
  };
}
