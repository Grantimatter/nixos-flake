-- Hyprland configuration.
-- Values sourced from Nix are provided in the generated prelude.

-- Programs
local terminal = "uwsm-app -- ghostty -e zellij -l welcome"
local shell = nix.shell
local file_manager = "uwsm-app -- cosmic-files"
local menu = "uwsm-app -- vicinae toggle"

local mod = "SUPER"

-- Load the hy3 layout plugin before registering its binds.
hl.plugin.load(nix.hy3_plugin)

-- Plugin settings only exist after the plugin has registered them. The
-- first pass skips these; Hyprland reloads after loading the plugin and
-- the settings apply on the second pass.
if hl.get_config("plugin.hy3.no_gaps_when_only") ~= nil then
  hl.config({
    plugin = {
      hy3 = {
        no_gaps_when_only = 1,
      },
    },
  })
end

if hl.get_config("plugin.dynamic_cursors.mode") ~= nil then
  hl.config({
    plugin = {
      dynamic_cursors = {
        mode = "tilt",
        rotate = {
          length = 16,
        },
        tilt = {
          limit = 5000,
          ["function"] = "negative_quadratic",
        },
        stretch = {
          limit = 3000,
          ["function"] = "quadratic",
        },
        shake = {
          enabled = true,
          nearest = true,
          effects = true,
          base = 4.0,
        },
        hyprcursor = {
          enabled = true,
          resolution = -1,
          fallback = "default",
        },
      },
    },
  })
end

hl.config({
  debug = {
    full_cm_proto = true,
  },

  general = {
    gaps_in = 0,
    gaps_out = 0,
    border_size = 2,
    -- col.active_border = "red pink 45deg"
    col = {
      inactive_border = "rgba(595959aa)",
    },

    -- Tearing forces the direct-scanout path, which stutters/artifacts
    -- when the Steam (Big Picture) overlay is brought up over a running
    -- game.
    allow_tearing = false,
    layout = "hy3",
  },

  input = {
    sensitivity = 0.5,
    accel_profile = "flat",
  },

  xwayland = {
    force_zero_scaling = true,
    use_nearest_neighbor = false,
  },

  opengl = {
    nvidia_anti_flicker = true,
  },

  render = {
    -- 0 = off. Direct scanout makes the compositor hand a fullscreen
    -- game straight to the display; when the Steam overlay
    -- appears/disappears it has to enter/leave direct scanout, which on
    -- NVIDIA + software cursor + VRR causes the overlay to become slow,
    -- stuttery and glitchy.
    -- See hyprwm/Hyprland discussions #13243 and #14124.
    direct_scanout = 0,
    cm_auto_hdr = 1,
  },

  decoration = {
    rounding = 0,
    dim_inactive = true,
    dim_strength = 0.05,
    shadow = {
      enabled = true,
      range = 4,
      render_power = 3,
    },
    blur = {
      enabled = true,
      size = 8,
      passes = 2,
      ignore_opacity = true,
      xray = false,
      new_optimizations = true,
      noise = 0.03,
      contrast = 1.0,
    },
  },

  dwindle = {
    -- pseudotile = false
    force_split = 2,
    preserve_split = true,
    default_split_ratio = 1.3,
  },

  master = {
    new_on_top = false,
    orientation = "top",
    mfact = 0.6,
  },

  misc = {
    -- vfr = true
    vrr = 1,
    animate_manual_resizes = true,
    force_default_wallpaper = 0,

    -- Without this, a crashed lock client leaves the session permanently
    -- locked (Hyprland shows the "lockdead" screen and denies re-locking).
    -- hyprlock 0.9.5 died on a monitor/KVM hotplug while locked.
    allow_session_lock_restore = true,

    -- FPS for windows kept alive by the render_unfocused rule (e.g.
    -- Steam while a fullscreen game covers it). Default is 15, too low
    -- for the Big Picture overlay.
    render_unfocused_fps = 144,
  },

  cursor = {
    no_hardware_cursors = true,
  },

  animations = {
    enabled = true,
  },
})

hl.curve("myBezier", {
  type = "bezier",
  points = { { 0.05, 0.9 }, { 0.1, 1.05 } },
})

hl.animation({ leaf = "windows", enabled = true, speed = 7, bezier = "myBezier" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 7, bezier = "myBezier", style = "popin 80%" })
hl.animation({ leaf = "border", enabled = true, speed = 10, bezier = "myBezier" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 8, bezier = "myBezier" })
hl.animation({ leaf = "fade", enabled = true, speed = 7, bezier = "myBezier" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 6, bezier = "myBezier" })

hl.window_rule({
  match = { fullscreen = true },
  border_size = 0,
})

hl.window_rule({
  match = { fullscreen = false },
  border_size = 0,
})

-- Keep the Steam client rendering while a fullscreen game obscures it.
-- XWayland otherwise throttles it (and the Big Picture overlay) to ~1 Hz.
hl.window_rule({
  match = { class = "^(steam)$" },
  render_unfocused = true,
})

-- Float Steam's secondary windows, such as game properties, Friends, and
-- Settings, while leaving the main Steam window (initial title "Steam") and
-- the Big Picture window tiled/fullscreen.
hl.window_rule({
  name = "steam-secondary-floating",
  match = {
    class = "^(steam)$",
    initial_title = "negative:^(Steam|Steam Big Picture Mode)$",
  },
  float = true,
  center = true,
})

-- Steam recreates the Big Picture window at its native 1280x800 (without
-- requesting fullscreen) when a game exits, including when Sunshine ends a
-- stream. Apply fullscreen on map so it does not land as a small centered
-- window. Static rules run on map regardless of focus, so this also works
-- when a gamepad cannot re-focus the Steam window.
hl.window_rule({
  name = "steam-big-picture-fullscreen",
  match = {
    class = "^(steam)$",
    initial_title = "^Steam Big Picture Mode$",
  },
  fullscreen_state = "2 2",
})

-- Browser extension popups get their useful title after the window is
-- created, so a static float rule cannot match them. Float them once their
-- title changes (for example, Bitwarden's vault popup).
local function float_browser_extension(w)
  if w == nil or w.floating or w.title == nil then
    return
  end

  local is_browser = w.class == "firefox" or w.class == "zen" or w.class == "zen-twilight"
  if is_browser and w.title:match("^Extension:.*Bitwarden") then
    hl.dispatch(hl.dsp.window.float({ window = w, action = "set" }))
    hl.dispatch(hl.dsp.window.center({ window = w }))
  end
end

hl.on("window.open", float_browser_extension)
hl.on("window.title", float_browser_extension)

-- A fullscreen game on the same workspace can unfullscreen an existing Big
-- Picture window in place. Restore fullscreen once Big Picture becomes the
-- active window again. Only acts on the active window, so it never steals
-- fullscreen from a running game, and F11 can still leave fullscreen.
local function steam_bigpicture_fullscreen(w)
  if w == nil or w.class ~= "steam" or w.title ~= "Steam Big Picture Mode" then
    return
  end

  -- 2 = FSMODE_FULLSCREEN (internal fullscreen state)
  if w.fullscreen ~= 2 then
    hl.dispatch(hl.dsp.window.fullscreen({ window = w, action = "set", mode = "fullscreen" }))
  end
end

hl.on("window.active", steam_bigpicture_fullscreen)

hl.monitor({
  output = "DP-3",
  mode = "highres@highrr",
  position = "0x0",
  scale = 1,
  vrr = 1,
  bitdepth = 10,
})

-- hl.monitor({
--   output = "DP-2",
--   mode = "highres@highrr",
--   position = "auto",
--   scale = 1,
--   vrr = 1,
--   bitdepth = 10,
-- })

hl.monitor({
  output = "HDMI-A-1",
  mode = "3840x2160@119.88",
  position = "auto",
  scale = 2,
  bitdepth = 10,
  mirror = "DP-2",
})

-- hl.monitor({
--   output = "",
--   mode = "highres@highrr",
--   position = "auto",
--   scale = 1,
-- })

-- General binds
hl.bind(mod .. " + F", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind("F11", hl.dsp.window.fullscreen())
hl.bind(mod .. " + Q", hl.dsp.exec_cmd(terminal))
hl.bind(mod .. " + SHIFT + L", hl.dsp.exit())
hl.bind(mod .. " + E", hl.dsp.exec_cmd(file_manager))
hl.bind(mod .. " + SHIFT + F", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + R", hl.dsp.exec_cmd(menu))
hl.bind(mod .. " + CTRL + V", hl.dsp.exec_cmd("uwsm-app -- vicinae vicinae://extensions/vicinae/clipboard/history"))
hl.bind(mod .. " + CTRL + E", hl.dsp.exec_cmd("uwsm-app -- vicinae vicinae://extensions/vicinae/vicinae/search-emojis"))
hl.bind(mod .. " + SHIFT + V", hl.dsp.exec_cmd("uwsm-app -- pwvucontrol"))
hl.bind(mod .. " + B", hl.dsp.exec_cmd("systemctl --user restart wireplumber"))
hl.bind(mod .. " + P", hl.dsp.exec_cmd("uwsm-app -- hyprpicker -a"))
hl.bind("CTRL + SHIFT + M", hl.dsp.send_shortcut({
  mods = "CTRL SHIFT",
  key = "M",
  window = "class:^(vesktop)",
}))

hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd("uwsm-app -- hyprshot -m region --clipboard-only"))
hl.bind(mod .. " + SHIFT + W", hl.dsp.exec_cmd("uwsm-app -- hyprshot -m window --clipboard-only"))
hl.bind(mod .. " + SHIFT + M", hl.dsp.exec_cmd("uwsm-app -- hyprshot -m output --clipboard-only"))

-- Move Monitors
hl.bind("ALT + SHIFT + 1", hl.dsp.window.move({ monitor = 0 }))
hl.bind("ALT + SHIFT + 2", hl.dsp.window.move({ monitor = 1 }))

-- Toggle Horizontal / Vertical Split
hl.bind(mod .. " + T", hl.dsp.layout("togglesplit"))

-- Resize windows
hl.bind("ALT + L", hl.dsp.window.resize({ x = -200, y = 0, relative = true }))
hl.bind("ALT + apostrophe", hl.dsp.window.resize({ x = 200, y = 0, relative = true }))
hl.bind("ALT + U", hl.dsp.window.resize({ x = 0, y = -100, relative = true }))
hl.bind("ALT + Y", hl.dsp.window.resize({ x = 0, y = 100, relative = true }))

hl.bind(mod .. " + U", hl.dsp.focus({ workspace = "previous" }))

-- Workspaces: 1-9 on the number row, 0 for workspace 10.
for i = 1, 9 do
  hl.bind(mod .. " + " .. i, hl.dsp.focus({ workspace = i }))
end
hl.bind(mod .. " + 0", hl.dsp.focus({ workspace = 10 }))

-- Hy3 binds. These are skipped on the first pass until the plugin has
-- been loaded, then registered on the automatic reload.
local hy3 = hl.plugin.hy3
if hy3 then
  hl.bind(mod .. " + C", hy3.kill_active())
  hl.bind(mod .. " + TAB", hy3.toggle_focus_layer())

  hl.bind(mod .. " + H", hy3.make_group("h"))
  hl.bind(mod .. " + V", hy3.make_group("v"))
  hl.bind(mod .. " + Z", hy3.make_group("tab"))

  -- Move focus with ALT + NEIO
  hl.bind("ALT + N", hy3.move_focus("l"))
  hl.bind("ALT + O", hy3.move_focus("r"))
  hl.bind("ALT + I", hy3.move_focus("u"))
  hl.bind("ALT + E", hy3.move_focus("d"))

  -- Move focus with mod + arrow keys
  hl.bind(mod .. " + left", hy3.move_focus("l"))
  hl.bind(mod .. " + right", hy3.move_focus("r"))
  hl.bind(mod .. " + up", hy3.move_focus("u"))
  hl.bind(mod .. " + down", hy3.move_focus("d"))

  -- Move windows with ALTCTRL + NEIO
  hl.bind("ALT + CTRL + N", hy3.move_window("l", { once = true }))
  hl.bind("ALT + CTRL + O", hy3.move_window("r", { once = true }))
  hl.bind("ALT + CTRL + I", hy3.move_window("u", { once = true }))
  hl.bind("ALT + CTRL + E", hy3.move_window("d", { once = true }))

  -- Move windows to workspaces: 1-9 on the number row, 0 for workspace 10.
  for i = 1, 9 do
    hl.bind(mod .. " + SHIFT + " .. i, hy3.move_to_workspace(tostring(i)))
  end
  hl.bind(mod .. " + SHIFT + 0", hy3.move_to_workspace("10"))
end

hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

hl.env("MOZ_ENABLE_WAYLAND", "1")

-- Electron
hl.env("NIXOS_OZONE_WL", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "wayland")
hl.env("ELECTRON_ENABLE_WAYLAND", "1")

-- Toolkit env
hl.env("SDL_VIDEODRIVER", "wayland")
hl.env("GDK_BACKEND", "wayland,x11")
-- hl.env("GDK_THEME", "mocha")
hl.env("CLUTTER_BACKEND", "wayland")
hl.env("QT_QPA_PLATFORM", "wayland-egl")

-- XDG env
hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

-- Nvidia env
hl.env("GBM_BACKEND", "nvidia-drm")
hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
hl.env("LIBVA_DRIVER_NAME", "nvidia")
hl.env("__GL_GSYNC_ALLOWED", "1")
hl.env("__GL_VRR_ALLOWED", "1")
hl.env("NVD_BACKEND", "direct")

-- Theme
hl.env("HYPRCURSOR_THEME", nix.cursor_theme)
hl.env("HYPRCURSOR_SIZE", nix.cursor_size)
hl.env("XCURSOR_THEME", nix.cursor_theme)

-- Scaling
hl.env("GDK_SCALE", "1")
hl.env("GDK_DPI_SCALE", "1")
hl.env("QT_SCALE_FACTOR", "1.25")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "0")
hl.env("XCURSOR_SIZE", nix.cursor_size)
hl.env("XDG_SCALE_FACTOR", "1")

-- Extra
-- hl.env("_JAVA_AWT_WM_NONREPARENTING", "1")
-- hl.env("WLR_NO_HARDWARE_CURSORS", "1")
-- hl.env("__NV_PRIME_RENDER_OFFLOAD", "1")
-- hl.env("__VK_LAYER_NV_optimus", "NVIDIA_only")
-- hl.env("PROTON_ENABLE_NGX_UPDATER", "1")
hl.env("WLR_DRM_NO_ATOMIC", "1")
-- hl.env("WLR_USE_LIBINPUT", "1")
-- hl.env("__GL_MaxFramesAllowed", "1")
-- hl.env("WLR_RENDERER_ALLOW_SOFTWARE", "1")

-- Fixes Hytale Launcher
hl.env("WEBKIT_DISABLE_DMABUF_RENDERER", "1")

hl.on("hyprland.start", function()
  hl.exec_cmd(nix.controller_doubletap)
  -- hyprpaper is started by its Home Manager systemd user service; starting
  -- it here too would run a second instance.
  hl.exec_cmd("uwsm-app -- vicinae server -d")
  -- hl.exec_cmd("uwsm-app -- clipse -listen")
  -- hl.exec_cmd("systemctl --user start clipse.service")
  -- hl.exec_cmd("systemctl --user enable --now clipse.service")
  hl.exec_cmd("systemctl --user start hyprpolkitagent")
  hl.exec_cmd("systemctl --user enable --now hypridle.service")
  hl.exec_cmd("walker --gapplication-service")
  hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
  hl.exec_cmd("dbus-update-activation-environment --systemd --all")
  hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP QT_QPA_PLATFORMTHEME")
end)

