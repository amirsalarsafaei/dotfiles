{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.keys;

  keysLib = import ./lib.nix { inherit lib; };

  registry = import ./registry {
    inherit lib keysLib;
    cmd = cfg.commands;
  };

  enabled = {
    hyprland = config.wayland.windowManager.hyprland.enable or false;
    tmux = config.programs.tmux.enable or false;
    zellij = config.programs.zellij.enable or false;
    ghostty = config.programs.ghostty.enable or false;
    nvim = config.programs.nixvim.enable or false;
    wlogout = config.programs.wlogout.enable or false;
    zsh = config.programs.zsh.enable or false;
  };

  inherit (keysLib) rowsFor;

  tmuxCopyMode = lib.partition (b: (b.table or null) != null) registry.tmux.binds;

  nvimDesc =
    km:
    let
      desc = km.options.desc or null;
    in
    if desc != null then
      desc
    else if lib.isString km.action then
      lib.removeSuffix "<CR>" (
        lib.removeSuffix "<cr>" (lib.removePrefix "<Cmd>" (lib.removePrefix "<cmd>" km.action))
      )
    else
      "(lua function)";

  nvimRows = map (km: {
    app = "nvim";
    group = "Mode ${lib.concatStringsSep "/" (lib.toList km.mode)}";
    keys = km.key;
    desc = nvimDesc km;
  }) config.programs.nixvim.keymaps;

  nvimLspRows = lib.optionals (config.programs.nixvim.plugins.lsp.enable or false) (
    let
      lsp = config.programs.nixvim.plugins.lsp.keymaps;

      strip = value: lib.removePrefix "vim.lsp.buf." (lib.removePrefix "vim.diagnostic." value);

      fromAttrs =
        group: attrs:
        lib.mapAttrsToList (key: value: {
          app = "nvim";
          inherit group;
          keys = key;
          desc = strip (if lib.isAttrs value then value.action else value);
        }) attrs;
    in
    fromAttrs "LSP diagnostics" lsp.diagnostic
    ++ fromAttrs "LSP (buffer-local)" lsp.lspBuf
    ++ map (km: {
      app = "nvim";
      group = "LSP (buffer-local)";
      keys = km.key;
      desc = km.options.desc or "(lua function)";
    }) lsp.extra
  );

  wlogoutRows = map (button: {
    app = "wlogout";
    group = "Power menu";
    keys = "Super+Esc then ${button.keybind}";
    desc = button.text or button.label;
  }) (lib.filter (button: button ? keybind) config.programs.wlogout.layout);

  rows =
    lib.optionals enabled.hyprland (
      rowsFor { app = "hyprland"; } registry.hyprland.binds
      ++ rowsFor { app = "hyprland"; } registry.hyprland.docs
    )
    ++ lib.optionals enabled.tmux (
      rowsFor {
        app = "tmux";
        prefix = registry.tmux.prefix;
      } tmuxCopyMode.wrong
      ++ rowsFor {
        app = "tmux";
        prefix = "copy-mode";
      } tmuxCopyMode.right
    )
    ++ lib.optionals enabled.zellij (
      let
        inherit (registry.zellij) prefix;
        inMode =
          via: binds:
          rowsFor {
            app = "zellij";
            prefix = "${prefix} ${via} then";
          } binds;
      in
      rowsFor { app = "zellij"; } registry.zellij.navigation
      ++ rowsFor { app = "zellij"; } registry.zellij.prefixEnter
      ++ rowsFor { app = "zellij"; } registry.zellij.leaveMode
      ++ rowsFor {
        app = "zellij";
        inherit prefix;
      } registry.zellij.prefixed
      ++ inMode "Ctrl+p" registry.zellij.paneMode
      ++ inMode "Ctrl+t" registry.zellij.tabMode
      ++ inMode "Ctrl+n" registry.zellij.resizeMode
      ++ inMode "m" registry.zellij.moveMode
      ++ inMode "Ctrl+o" registry.zellij.sessionMode
      ++ inMode "[" registry.zellij.scrollMode
      ++ inMode "[ s" registry.zellij.searchMode
      ++ rowsFor { app = "zellij"; } registry.zellij.docs
    )
    ++ lib.optionals enabled.ghostty (rowsFor { app = "ghostty"; } registry.ghostty.binds)
    ++ lib.optionals enabled.wlogout wlogoutRows
    ++ lib.optionals enabled.zsh (rowsFor { app = "zsh"; } registry.zsh.docs)
    ++ lib.optionals enabled.nvim (nvimRows ++ nvimLspRows);

  zellijSections = [
    (keysLib.zellij.section {
      except = [
        "locked"
        "tmux"
      ];
      binds = registry.zellij.navigation ++ registry.zellij.prefixEnter;
    })
    (keysLib.zellij.section {
      except = [
        "normal"
        "locked"
      ];
      binds = registry.zellij.leaveMode;
    })
    (keysLib.zellij.section {
      mode = "tmux";
      binds = registry.zellij.prefixed;
    })
    (keysLib.zellij.section {
      mode = "pane";
      binds = registry.zellij.paneMode;
    })
    (keysLib.zellij.section {
      mode = "tab";
      binds = registry.zellij.tabMode;
    })
    (keysLib.zellij.section {
      mode = "resize";
      binds = registry.zellij.resizeMode;
    })
    (keysLib.zellij.section {
      mode = "move";
      binds = registry.zellij.moveMode;
    })
    (keysLib.zellij.section {
      mode = "scroll";
      binds = registry.zellij.scrollMode;
    })
    (keysLib.zellij.section {
      mode = "search";
      binds = registry.zellij.searchMode;
    })
    (keysLib.zellij.section {
      mode = "entersearch";
      binds = registry.zellij.enterSearchMode;
    })
    (keysLib.zellij.section {
      mode = "renametab";
      binds = registry.zellij.renameTabMode;
    })
    (keysLib.zellij.section {
      mode = "renamepane";
      binds = registry.zellij.renamePaneMode;
    })
    (keysLib.zellij.section {
      mode = "session";
      binds = registry.zellij.sessionMode;
    })
  ];

  checkErrors =
    let
      dups =
        keysLib.duplicatesIn keysLib.hyprChordNorm "hyprland" (
          registry.hyprland.binds ++ map (s: { on = s.enter; }) registry.hyprland.submaps
        )
        ++ lib.concatMap (
          s: keysLib.duplicatesIn keysLib.hyprChordNorm "hyprland submap ${s.name}" s.binds
        ) registry.hyprland.submaps
        ++ lib.concatLists (
          lib.mapAttrsToList (table: binds: keysLib.duplicatesIn keysLib.tmuxChord "tmux ${table}" binds) (
            lib.groupBy (b: if b.table or null == null then "prefix" else b.table) (
              lib.filter (b: b ? on) registry.tmux.binds
            )
          )
        )
        ++ keysLib.duplicatesIn keysLib.ghosttyChord "ghostty" registry.ghostty.binds;
    in
    dups ++ keysLib.zellijModeConflicts zellijSections;

  rowsJson = pkgs.writeText "keybindings.json" (
    if checkErrors == [ ] then
      builtins.toJSON rows
    else
      throw (builtins.concatStringsSep "\n" checkErrors)
  );

  keysScript = pkgs.writeShellApplication {
    name = "keys";
    runtimeInputs = [
      pkgs.fzf
      pkgs.jq
      pkgs.gawk
      pkgs.coreutils
    ];
    text = builtins.readFile ./keys.sh;
  };
in
{
  options.custom.keys = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Declare keybindings centrally and install the `keys` cheatsheet.";
    };

    commands = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.str;
      default = { };
      example = lib.literalExpression "{ agentsPick = lib.getExe agentsPick; }";
      description = ''
        Commands that bindings in registry/ run, keyed by the name the
        registry uses. Set by whichever module builds the command, so the
        registry never has to reach for `pkgs`.
      '';
    };

    registry = lib.mkOption {
      type = lib.types.raw;
      internal = true;
      readOnly = true;
      description = "The parsed keybinding registry.";
    };

    rendered = lib.mkOption {
      type = lib.types.raw;
      internal = true;
      readOnly = true;
      description = "Per-app config text generated from the registry.";
    };

    rows = lib.mkOption {
      type = lib.types.listOf (lib.types.attrsOf (lib.types.nullOr lib.types.str));
      internal = true;
      readOnly = true;
      description = "Flat cheatsheet rows: app, group, keys, desc.";
    };
  };

  config = lib.mkIf cfg.enable {
    custom.keys = {
      inherit registry rows;

      rendered = {
        hyprland = keysLib.hypr.render {
          inherit (registry.hyprland) binds submaps;
        };
        tmux = keysLib.tmux.render registry.tmux.binds;
        zellij = keysLib.zellij.render { sections = zellijSections; };
        ghostty = keysLib.ghostty.render registry.ghostty.binds;
      };

      commands.keysRofi = "${lib.getExe keysScript} --rofi";
    };

    home.packages = [
      keysScript
    ]
    ++ lib.optional enabled.zellij (
      pkgs.writeShellScriptBin "zellij-keys" ''
        exec ${lib.getExe keysScript} --plain zellij
      ''
    );

    xdg.configFile."keys/keybindings.json".source = rowsJson;
  };
}
