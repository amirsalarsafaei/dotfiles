{
  pkgs,
  lib,
  osConfig ? { },
  config,
  inputs,
  themeLib,
  ...
}:
let
  hyprCfg = osConfig.custom.hyprland or { };
  monitorConfig = hyprCfg.monitorConfig or "";
  xwaylandDpi = hyprCfg.xwaylandDpi or null;
  compactOutput = hyprCfg.compactOutput or null;

  theme = config.custom.theme.resolved;
  t = theme.colors;
  s = theme.surfaces;
  a = theme.accents;
  isLowPower = config.custom.powerProfile == "low-power";
  spotifyGreen = "1ed760";
  spotifyDeep = "1db954";

  hyprtasking = pkgs.hyprlandPlugins.mkHyprlandPlugin {
    pluginName = "hyprtasking";
    version = "0-unstable-2026-11-10";
    src = inputs.hyprtasking;
    nativeBuildInputs = [
      pkgs.meson
      pkgs.ninja
    ];
    meta = {
      description = "Powerful workspace management plugin for Hyprland";
      homepage = "https://github.com/raybbian/hyprtasking";
      license = lib.licenses.bsd3;
      platforms = lib.platforms.linux;
    };
  };

  luaString = builtins.toJSON;

  monitorRule =
    let
      fields = map lib.trim (lib.splitString "," monitorConfig);
    in
    if lib.trim monitorConfig == "" then
      {
        output = "";
        mode = "preferred";
        position = "auto";
        scale = "auto";
      }
    else if builtins.length fields != 4 then
      throw "custom.hyprland.monitorConfig must be output,mode,position,scale, got: ${monitorConfig}"
    else
      {
        output = builtins.elemAt fields 0;
        mode = builtins.elemAt fields 1;
        position = builtins.elemAt fields 2;
        scale = builtins.elemAt fields 3;
      };

  monitorRules = lib.concatStringsSep "\n      " (
    lib.optional (
      monitorRule.output != ""
    ) ''hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })''
    ++ [
      "hl.monitor({ output = ${luaString monitorRule.output}, mode = ${luaString monitorRule.mode}, position = ${luaString monitorRule.position}, scale = ${luaString monitorRule.scale} })"
    ]
  );

  scripts = import ./scripts.nix {
    inherit
      pkgs
      lib
      osConfig
      config
      monitorRule
      compactOutput
      ;
  };

  uwsm = lib.getExe (osConfig.programs.uwsm.package or pkgs.uwsm);
  ghostty = lib.getExe config.programs.ghostty.package;
  rofi = lib.getExe config.programs.rofi.package;

  startupCommands = [
    (lib.getExe scripts.displayWatch)
    "${lib.getExe scripts.spotifySpace} watch"
  ]
  ++ lib.optional (
    xwaylandDpi != null
  ) "printf 'Xft.dpi: ${toString xwaylandDpi}\\n' | ${lib.getExe pkgs.xrdb} -merge -";

  decorationBlock =
    if !isLowPower then
      ''
        hl.config({
          decoration = {
            rounding = 14,
            rounding_power = 2.6,
            active_opacity = 1.0,
            inactive_opacity = 1.0,
            fullscreen_opacity = 1.0,
            dim_inactive = true,
            dim_strength = 0.10,
            blur = {
              enabled = false,
            },
            shadow = {
              enabled = true,
              range = 18,
              render_power = 3,
              offset = { 0, 4 },
              color = "rgba(${themeLib.stripHash s.ink}b3)",
            },
          },
        })
      ''
    else
      ''
        hl.config({
          decoration = {
            rounding = 14,
            active_opacity = 1.0,
            inactive_opacity = 1.0,
            fullscreen_opacity = 1.0,
            dim_inactive = false,
            blur = {
              enabled = false,
            },
            shadow = {
              enabled = false,
            },
          },
        })
      '';

  animationBlock =
    if !isLowPower then
      ''
        hl.config({ animations = { enabled = true } })

        hl.curve("wind", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.05 } } })
        hl.curve("overshot", { type = "bezier", points = { { 0.13, 0.99 }, { 0.29, 1.1 } } })
        hl.curve("smoothOut", { type = "bezier", points = { { 0.36, 0 }, { 0.66, -0.56 } } })
        hl.curve("smoothIn", { type = "bezier", points = { { 0.25, 1 }, { 0.5, 1 } } })
        hl.curve("slide", { type = "bezier", points = { { 0.32, 0.85 }, { 0.18, 1.0 } } })
        hl.curve("drawer", { type = "bezier", points = { { 0.16, 1 }, { 0.3, 1 } } })

        hl.animation({ leaf = "windows", enabled = true, speed = 5, bezier = "overshot", style = "popin 88%" })
        hl.animation({ leaf = "windowsIn", enabled = true, speed = 4, bezier = "smoothIn", style = "popin 90%" })
        hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "smoothOut", style = "popin 90%" })
        hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "wind" })
        hl.animation({ leaf = "border", enabled = true, speed = 10, bezier = "default" })
        hl.animation({ leaf = "borderangle", enabled = true, speed = 10, bezier = "drawer", style = "once" })
        hl.animation({ leaf = "fade", enabled = true, speed = 6, bezier = "smoothIn" })
        hl.animation({ leaf = "fadeIn", enabled = false })
        hl.animation({ leaf = "fadeSwitch", enabled = false })
        hl.animation({ leaf = "fadeDim", enabled = false })
        hl.animation({ leaf = "workspaces", enabled = true, speed = 6, bezier = "slide" })
        hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 5, bezier = "wind", style = "slidevert" })
        hl.animation({ leaf = "layersIn", enabled = true, speed = 4, bezier = "drawer", style = "fade" })
        hl.animation({ leaf = "layersOut", enabled = true, speed = 3, bezier = "smoothIn", style = "fade" })
        hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 3, bezier = "smoothIn" })
        hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 2, bezier = "smoothIn" })
      ''
    else
      ''
        hl.config({ animations = { enabled = true } })

        hl.animation({ leaf = "windows", enabled = true, speed = 3, bezier = "default", style = "popin 90%" })
        hl.animation({ leaf = "windowsOut", enabled = true, speed = 3, bezier = "default", style = "popin 92%" })
        hl.animation({ leaf = "border", enabled = true, speed = 6, bezier = "default" })
        hl.animation({ leaf = "fade", enabled = true, speed = 3, bezier = "default" })
        hl.animation({ leaf = "fadeIn", enabled = false })
        hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "default" })
      '';

  pluginBlock = ''
    hl.config({
      plugin = {
        hyprtasking = {
          layout = "grid",
          gap_size = 14,
          bg_color = 0xff${themeLib.stripHash s.ink},
          border_size = 2,
          exit_on_hovered = false,
          warp_on_move_window = 1,
          close_overview_on_reload = true,
          drag_button = 0x110,
          select_button = 0x111,
          jump = {
            enabled = true,
            label_color = 0xff${themeLib.stripHash t.base06},
            label_background = 0xcc${themeLib.stripHash s.ink},
            label_size = 26,
            show_workspace_names = false,
          },
          gestures = {
            enabled = true,
            move_fingers = 5,
            open_fingers = 4,
            open_distance = 300,
            open_positive = true,
          },
          grid = {
            rows = 3,
            cols = 3,
            loop = false,
            layers = 1,
            gaps_use_aspect_ratio = true,
          },
        },
      },
    })
  '';

  layerRuleBlock = ''
    hl.layer_rule({ match = { namespace = "^(panel)$" }, animation = "slide top" })
    hl.layer_rule({ match = { namespace = "rofi" }, animation = "popin 92%", dim_around = true })
    hl.layer_rule({ match = { namespace = "wlogout" }, animation = "fade" })
    hl.layer_rule({ match = { namespace = "swaync-control-center" }, animation = "slide right" })
    hl.layer_rule({ match = { namespace = "swaync-notification-window" }, animation = "slide right" })
    hl.layer_rule({ match = { namespace = "selection|hyprpicker" }, no_anim = true })
    hl.layer_rule({ match = { namespace = "sidebar" }, no_anim = true })
    hl.layer_rule({ match = { namespace = "widgets" }, no_anim = true })
    hl.layer_rule({ match = { namespace = "^(osd)$" }, no_anim = true })
  '';
in
{
  home.packages = [
    scripts.focusMode
    scripts.displayMenu
    scripts.displayLid
    scripts.spotifySpace
    scripts.workspaceSplit
  ];

  custom.keys.commands = {
    terminal = "${uwsm} app -- ${ghostty}";
    terminalSessionPicker = "${config.custom.keys.commands.terminal} -e ${lib.getExe config.custom.zellij.launcher}";
    menu = "${rofi} -show drun -run-command '${uwsm} app -- {cmd}'";
    windows = "${rofi} -show window -run-command '${uwsm} app -- {cmd}'";
    screenshot = lib.getExe scripts.screenshot;
    focusMode = lib.getExe scripts.focusMode;
    spotifySpace = lib.getExe scripts.spotifySpace;
    displayMenu = lib.getExe scripts.displayMenu;
    displayLid = lib.getExe scripts.displayLid;
    workspaceSplit = lib.getExe scripts.workspaceSplit;
  };

  wayland.windowManager.hyprland = {
    enable = true;
    systemd.enable = false;
    configType = "lua";
    plugins = [
      hyprtasking
    ];
    extraConfig = ''
      hl.env("SSH_ASKPASS_REQUIRE", "force")

      ${monitorRules}

      hl.on("hyprland.start", function()
      ${lib.concatMapStrings (command: "  hl.exec_cmd(${luaString command})\n") startupCommands}end)

      hl.config({
        xwayland = {
          force_zero_scaling = true,
        },
        general = {
          gaps_in = 4,
          gaps_out = 12,
          border_size = 2,
          col = {
            active_border = {
              colors = {
                "rgba(${themeLib.stripHash a.border}ff)",
                "rgba(${themeLib.stripHash a.border}ff)",
                "rgba(${themeLib.stripHash a.secondary}66)",
              },
              angle = 45,
            },
            inactive_border = "rgba(${themeLib.stripHash s.line}99)",
          },
          resize_on_border = false,
          allow_tearing = false,
          layout = "dwindle",
        },
      })

      hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

      ${lib.optionalString (compactOutput != null) ''
        hl.workspace_rule({ workspace = ${luaString "m[${compactOutput}]"}, gaps_in = 3, gaps_out = 6 })
      ''}

      ${decorationBlock}

      ${layerRuleBlock}

      ${pluginBlock}

      ${animationBlock}

      hl.config({
        dwindle = {
          preserve_split = true,
        },
        master = {
          new_status = "master",
        },
        misc = {
          force_default_wallpaper = -1,
          disable_hyprland_logo = true,
          disable_splash_rendering = true,
          allow_session_lock_restore = true,
        },
        debug = {
          disable_logs = true,
        },
        input = {
          kb_layout = "us,ir",
          kb_options = "grp:alt_shift_toggle,caps:none",
          follow_mouse = 0,
          sensitivity = 0,
          touchpad = {
            natural_scroll = false,
            disable_while_typing = false,
          },
        },
      })

      ${config.custom.keys.rendered.hyprland}

      hl.workspace_rule({ workspace = "special:spotify", gaps_in = 6, gaps_out = { top = 36, right = 64, bottom = 36, left = 64 }, border_size = 3 })
      hl.window_rule({ match = { class = "^(spotify)$" }, workspace = "special:spotify" })
      hl.window_rule({ match = { class = "^(spotify)$" }, border_color = "rgba(${spotifyGreen}ff) rgba(${spotifyGreen}ff) rgba(${spotifyDeep}55) 45deg rgba(${spotifyDeep}88)" })

      hl.window_rule({ match = { class = "Godot", title = "^(Godot)(.*)$" }, tile = true })
      hl.window_rule({ match = { class = "Godot", title = "negative:^Godot.*$" }, float = true })
    '';
  };
}
