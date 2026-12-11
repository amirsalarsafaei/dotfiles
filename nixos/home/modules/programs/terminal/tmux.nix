{
  pkgs,
  config,
  lib,
  ...
}:
let
  t = config.custom.theme.resolved.colors;

  tmuxSshSplit = pkgs.writeShellApplication {
    name = "tmux-ssh-split";
    runtimeInputs = [
      pkgs.procps
      pkgs.tmux
    ];
    text = ''
      direction="$1"
      mode="$2"
      pane_tty="$3"
      pane_path="$4"
      size="''${5:-}"
      flag="-h"
      [ "$direction" = "down" ] && flag="-v"
      line="$(pgrep -o -a -t "''${pane_tty#/dev/}" -f '^ssh ' || true)"
      cmd="''${line#* }"
      size_args=()
      [ -n "$size" ] && size_args=(-l "$size")
      if [ -n "$cmd" ]; then
        if [ "$mode" = "new" ]; then
          cmd="''${cmd/ -o ControlMaster=auto/ -o ControlMaster=no}"
        fi
        exec tmux split-window "$flag" "$cmd" "''${size_args[@]}"
      else
        exec tmux split-window "$flag" -c "$pane_path" "''${size_args[@]}"
      fi
    '';
  };
in
{
  options.custom.tmux.tmuxinator.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Link tmuxinator project layouts into XDG config.";
  };

  config = {
    custom.keys.commands.tmuxSshSplit = lib.getExe tmuxSshSplit;

    programs.tmux = {
      enable = true;
      prefix = "C-Space";
      baseIndex = 1;
      disableConfirmationPrompt = true;
      historyLimit = 100000;
      keyMode = "vi";
      tmuxinator.enable = true;
      mouse = true;

      extraConfig = ''
        setw -g xterm-keys on
        set -s escape-time 10
        set -sg repeat-time 600
        set -s focus-events on
        set -g default-terminal "tmux-256color"
        set -ag terminal-overrides ",xterm-256color:RGB,tmux-256color:RGB"

        set -g set-clipboard on
        set -ag terminal-features ",xterm-256color:clipboard,tmux-256color:clipboard"
        set -g allow-passthrough on

        set -g prefix2 C-a

        ${config.custom.keys.rendered.tmux}

        set -g status on
        set -g status-position top
        set -g status-justify left
        set -g status-style "bg=${t.base00},fg=${t.base05}"
        set -g message-style "bg=${t.base02},fg=${t.base07}"
        set -g message-command-style "bg=${t.base02},fg=${t.base07}"
        set -g pane-border-style "fg=${t.base02}"
        set -g pane-active-border-style "fg=${t.base0D}"
        set -g pane-border-status off
        set -g mode-style "bg=${t.base0D},fg=${t.base00}"
        set -g display-panes-active-colour "${t.base0D}"
        set -g display-panes-colour "${t.base03}"
        set -g clock-mode-colour "${t.base0D}"
        set -g renumber-windows on

        setw -g window-status-style "fg=${t.base04},bg=${t.base00}"
        setw -g window-status-current-style "fg=${t.base00},bg=${t.base0D},bold"
        setw -g window-status-activity-style "fg=${t.base0A},bg=${t.base00}"
        setw -g window-status-bell-style "fg=${t.base08},bg=${t.base00}"
        setw -g window-status-separator ""
        setw -g window-status-format "#[fg=${t.base00},bg=${t.base02}]#[fg=${t.base05},bg=${t.base02}] #I  #W #{?window_zoomed_flag,󰍉 ,}#[fg=${t.base02},bg=${t.base00}]"
        setw -g window-status-current-format "#[fg=${t.base00},bg=${t.base0D}]#[fg=${t.base00},bg=${t.base0D},bold] #I  #W #{?window_zoomed_flag,󰍉 ,}#[fg=${t.base0D},bg=${t.base00}]"

        set -g status-left-length 48
        set -g status-right-length 100
        set -g status-left "#[fg=${t.base00},bg=${t.base0D},bold]  #S #[fg=${t.base0D},bg=${t.base02}]#[fg=${t.base05},bg=${t.base02}] #H #[fg=${t.base02},bg=${t.base00}] "
        set -g status-right "#{?client_prefix,#[fg=${t.base0A},bg=${t.base00}]#[fg=${t.base00},bg=${t.base0A},bold] 󰌌 PREFIX #[fg=${t.base0A},bg=${t.base00}] ,}#{?pane_synchronized,#[fg=${t.base08},bg=${t.base00}]#[fg=${t.base00},bg=${t.base08},bold] 󰓦 SYNC #[fg=${t.base08},bg=${t.base00}] ,}#[fg=${t.base02},bg=${t.base00}]#[fg=${t.base04},bg=${t.base02}] #{battery_icon_status} #{battery_percentage} #[fg=${t.base0E},bg=${t.base02}]#[fg=${t.base00},bg=${t.base0E},bold] %H:%M #[fg=${t.base0D},bg=${t.base0E}]#[fg=${t.base00},bg=${t.base0D},bold] %a %d %b "

        set-option -g status-interval 5
        set-option -g automatic-rename on

        set-option -g automatic-rename-format "#{?#{==:#{pane_current_command},zsh},#{b:pane_current_path},#{b:pane_current_path}:#{pane_current_command}}"
      '';

      plugins = [
        pkgs.tmuxPlugins.yank
        { plugin = pkgs.local.tmux-plugins.battery; }
      ];
    };

    xdg.configFile."tmuxinator" = lib.mkIf config.custom.tmux.tmuxinator.enable {
      source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/personal/dotfiles/tmuxinator";
      recursive = true;
    };
  };
}
