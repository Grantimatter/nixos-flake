{ pkgs, ... }:
{
  programs.helix = {
    enable = true;
    defaultEditor = true;
    settings = {
      keys.normal = {
        C-right = "jump_view_right";
        C-left = "jump_view_left";
        C-up = "jump_view_up";
        C-down = "jump_view_down";
        C-y = "jump_forward";
        C-u = "jump_backward";
        C-A-v = "vsplit";
        C-A-h = "hsplit";
        C-A-c = "wclose";
        C-A-w = ":bclose";
      };
      editor = {
        line-number = "relative";
        scrolloff = 15;

        lsp.display-messages = true;
        completion-timeout = 100;
        completion-trigger-len = 1;

        color-modes = true;
        popup-border = "all";
        clipboard-provider = "wayland";
        indent-guides.render = true;
        indent-guides.skip-levels = 2;

        end-of-line-diagnostics = "error";
        inline-diagnostics = {
          cursor-line = "warning";
        };

      };
    };
    languages = {
      language = [
        {
          name = "rust";
          language-servers = [ "rust-analyzer" ];
          # debugger = {
          #   command = "bs";
          #   name = "bugstalker";
          #   # port-arg = "-p {}";
          #   transport = "stdio";
          #   templates = [{
          #     name = "binary";
          #     request = "launch";
          #     completion = [{
          #       completion = "filename";
          #       name = "binary";
          #     }];
          #     args = {
          #       program = "{0}";
          #       # runInTerminal = true;
          #     };
          #   }];
          # };
        }
        {
          name = "nix";
          language-servers = [ "nil" "nixd" ];
        }
        {
          name = "markdown";
          language-servers = [ "marskman" "markdown-oxide" ];
        }
      ];
      language-server.rust-analyzer.config = {
        check.command = "clippy";
      };
    };
    ignores = [
      "!.gitignore"
      ".build/"
      "target/"
      "flake.lock"
    ];
  };

  home = {
    packages = with pkgs; [
        # LSPs
        nil
        rust-analyzer
        markdown-oxide
        lua-language-server
        typescript-language-server
        vscode-langservers-extracted
        zls
        bash-language-server
        dockerfile-language-server
        docker-compose-language-service
        gopls
        haskell-language-server
        jdt-language-server

        # Linters
        clippy
        shellcheck

        # Formatters
        nixpkgs-fmt
        kdlfmt

        # Debuggers
        bugstalker # Rust debugger

        # Preview
        gh-markdown-preview
    ];
  };
}
