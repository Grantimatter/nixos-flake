{ config, pkgs, ...}:
{
  programs.eza = {
    enable = true;
    enableBashIntegration = true;
    enableNushellIntegration = true;
    icons = "auto";
    git = true;

    extraOptions = [
      "--group-directories-first"
      "--header"
    ];
  };
}
