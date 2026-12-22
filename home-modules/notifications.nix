{
  ...
}: {
  # Native Wayland notification daemon (gtk-layer-shell), replacing wired.
  # SwayNC owns org.freedesktop.Notifications, so wired must not be imported.
  services.swaync = {
    enable = true;
    settings = {
      positionX = "right";
      positionY = "top";
      layer = "overlay";
      layer-shell = true;

      control-center-layer = "top";
      control-center-positionX = "right";
      control-center-positionY = "top";
      control-center-width = 380;
      control-center-margin-top = 8;
      control-center-margin-right = 8;
      control-center-margin-bottom = 8;
      control-center-margin-left = 8;

      notification-window-width = 380;
      notification-icon-size = 48;
      notification-body-image-height = 100;
      notification-body-image-width = 200;
      notification-inline-replies = true;
      notification-2fa-action = true;

      fit-to-screen = true;
      image-visibility = "when-available";
      timeout = 10;
      timeout-low = 5;
      timeout-critical = 0;
      hide-on-action = true;
      transition-time = 200;
      script-fail-notify = true;
      keyboard-shortcuts = true;
      cssPriority = "application";
    };
  };

  # Catppuccin Mocha CSS for SwayNC (installs services.swaync.style).
  catppuccin.swaync = {
    enable = true;
    font = "FiraCode Nerd Font";
    fontSize = "13";
  };
}
