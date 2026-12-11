{
  config,
  lib,
  pkgs,
}:
let
  cfg = config.custom.claudeCode;

  claudeProcessWaitGuard = pkgs.writeShellApplication {
    name = "claude-process-wait-guard";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      if jq -e '
        (.tool_input.command // "")
        | test("\\b(while|until)\\s+(!\\s+)?pgrep\\s+(-[a-zA-Z]*f[a-zA-Z]*|--full)\\b")
      ' >/dev/null; then
        echo 'Do not poll pgrep -f in a wait loop: it can match the waiting shell itself and never finish. Capture the background build PID and wait on it in the launching shell, or use the tool task handle. Bound any external-process wait with a timeout.' >&2
        exit 2
      fi
    '';
  };

  claudeZellijAttention = pkgs.writeShellApplication {
    name = "claude-zellij-attention";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.libnotify
      pkgs.procps
      pkgs.zellij
    ];
    text = ''
      cat >/dev/null
      if [ -z "''${ZELLIJ:-}" ] || [ -z "''${ZELLIJ_PANE_ID:-}" ]; then
        exit 0
      fi

      pid=$$
      while [ "$pid" -gt 1 ]; do
        read -r pane_tty ppid < <(ps -o tty=,ppid= -p "$pid") || break
        if [ "$pane_tty" != "?" ] && [ -w "/dev/$pane_tty" ]; then
          printf '\a' >"/dev/$pane_tty" || true
          break
        fi
        pid=$ppid
      done

      tab_id=$(timeout 2 zellij action list-panes -j \
        | jq -r --argjson id "$ZELLIJ_PANE_ID" '.[] | select(.id == $id and (.is_plugin | not)) | .tab_id') || tab_id=""
      tab_active=false
      if [ -n "$tab_id" ]; then
        tab_active=$(timeout 2 zellij action list-tabs -j \
          | jq -r --argjson id "$tab_id" 'any(.[]; .tab_id == $id and .active)') || tab_active=false
      fi

      window_class=""
      if command -v hyprctl >/dev/null; then
        window_class=$(timeout 2 hyprctl activewindow -j | jq -r '.class // empty') || window_class=""
      fi

      if [ "$tab_active" = true ] && { [ "$window_class" = com.mitchellh.ghostty ] || [ "$window_class" = kitty ]; }; then
        exit 0
      fi

      timeout 5 notify-send --app-name "Claude Code" "Claude Code" "requires your input" || true
    '';
  };

  claudeZellijMarker = pkgs.writeShellApplication {
    name = "claude-zellij-marker";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
    ];
    text = ''
      if [ -z "''${CLAUDE_ZELLIJ_MARKER:-}" ]; then
        exit 0
      fi
      case "$CLAUDE_ZELLIJ_MARKER" in
        ????????-????-????-????-????????????) ;;
        *) exit 0 ;;
      esac

      if [ -z "''${CLAUDE_PID:-}" ]; then
        exit 0
      fi
      case "$CLAUDE_PID" in
        *[!0-9]*) exit 0 ;;
      esac
      claude_stdin=$(readlink "/proc/$CLAUDE_PID/fd/0" 2>/dev/null) || exit 0
      case "$claude_stdin" in
        /dev/pts/*) ;;
        *) exit 0 ;;
      esac

      session_id=$(jq -er '.session_id // empty' 2>/dev/null) || exit 0
      case "$session_id" in
        ????????-????-????-????-????????????) ;;
        *) exit 0 ;;
      esac

      marker_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/claude-zellij/markers"
      mkdir -p "$marker_dir" 2>/dev/null || exit 0
      printf '%s\n' "$session_id" >"$marker_dir/$CLAUDE_ZELLIJ_MARKER" 2>/dev/null || true
    '';
  };

  claudeAgentStatus = pkgs.writeShellApplication {
    name = "claude-agent-status";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.util-linux
    ];
    text = ''
      dir="''${XDG_RUNTIME_DIR:-/nonexistent}/${cfg.agentStatus.dir}"
      if [ ! -d "$dir" ] || [ ! -w "$dir" ]; then
        cat >/dev/null
        exit 0
      fi

      state="$dir/state.json"
      variant=$(basename "''${CLAUDE_CONFIG_DIR:-claude}")
      variant=''${variant%-claude}
      next=$(mktemp "$dir/.state.XXXXXX")
      trap 'rm -f "$next"' EXIT

      exec 9>"$dir/.lock"
      flock -w 3 9 || exit 0

      current=/dev/null
      if jq -e 'type == "object"' "$state" >/dev/null 2>&1; then
        current=$state
      fi

      jq -c \
        --argjson now "$(date +%s%3N)" \
        --arg variant "$variant" \
        --arg realm "''${CLAUDE_VARIANT_REALM:-}" \
        --arg zsession "''${ZELLIJ_SESSION_NAME:-}" \
        --arg zpane "''${ZELLIJ_PANE_ID:-}" \
        --slurpfile cur "$current" \
        -f ${../claude-agent-status.jq} >"$next"
      mv -f "$next" "$state"
    '';
  };

  claudeIpGuard = pkgs.writeShellApplication {
    name = "claude-ip-guard";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.jq
    ];
    text = builtins.readFile ./scripts/claude-ip-guard.sh;
  };

  claudeStatusLine = pkgs.writeShellApplication {
    name = "claude-statusline";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.git
    ];
    text = builtins.readFile ./scripts/claude-statusline.sh;
  };

  healClaudeState = pkgs.writeShellApplication {
    name = "heal-claude-json";
    runtimeInputs = [
      pkgs.jq
      pkgs.coreutils
    ];
    text = builtins.readFile ./scripts/heal-claude-json.sh;
  };

  localPluginSkillUsageRecorder = pkgs.writeShellApplication {
    name = "claude-local-plugin-skill-usage";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      skill=$(jq -er '.skill_name // empty' 2>/dev/null) || exit 0
      if [ -n "$skill" ]; then
        ${lib.escapeShellArg cfg.localPlugin.launcher} usage record skill "$skill" || true
      fi
    '';
  };

  processWaitGuardHooks = {
    PreToolUse = [
      {
        matcher = "Bash";
        hooks = [
          {
            type = "command";
            command = lib.getExe claudeProcessWaitGuard;
            timeout = 5;
          }
        ];
      }
    ];
  };

  zellijAttentionHooks =
    let
      hook = {
        type = "command";
        command = lib.getExe claudeZellijAttention;
        timeout = 10;
        async = true;
      };
    in
    {
      Stop = [ { hooks = [ hook ]; } ];
      StopFailure = [ { hooks = [ hook ]; } ];
      Notification = [
        {
          matcher = "permission_prompt|elicitation_dialog";
          hooks = [ hook ];
        }
      ];
    };

  zellijMarkerHooks = {
    SessionStart = [
      {
        matcher = "startup|clear|resume|compact|fork";
        hooks = [
          {
            type = "command";
            command = lib.getExe claudeZellijMarker;
            timeout = 5;
            async = true;
          }
        ];
      }
    ];
  };

  agentStatusHooks = lib.optionalAttrs cfg.agentStatus.enable (
    lib.genAttrs
      [
        "SessionStart"
        "SessionEnd"
        "UserPromptSubmit"
        "PreToolUse"
        "PostToolUse"
        "PostToolUseFailure"
        "Notification"
        "SubagentStart"
        "SubagentStop"
        "PreCompact"
        "Stop"
        "StopFailure"
      ]
      (_: [
        {
          hooks = [
            {
              type = "command";
              command = lib.getExe claudeAgentStatus;
              timeout = 5;
              async = true;
            }
          ];
        }
      ])
  );

  ntfyHooks =
    lib.optionalAttrs
      ((config.custom.ntfy.enable or false) && (config.custom.ntfy.enableClaudeHook or false))
      (
        lib.genAttrs
          [
            "Stop"
            "StopFailure"
            "Notification"
          ]
          (_: [
            {
              hooks = [
                {
                  type = "command";
                  command = lib.getExe config.custom.ntfy.claudeHookPackage;
                  timeout = 10;
                  async = true;
                }
              ];
            }
          ])
      );

  claudeIpGuardHooks =
    let
      hook = {
        type = "command";
        command = lib.getExe claudeIpGuard;
        timeout = 33;
      };
    in
    {
      SessionStart = [ { hooks = [ hook ]; } ];
      UserPromptSubmit = [ { hooks = [ hook ]; } ];
    };

  localPluginSkillUsageHooks =
    lib.optionalAttrs (cfg.localPlugin.enable && cfg.localPlugin.launcher != "")
      {
        PostToolUse = [
          {
            matcher = "Skill";
            hooks = [
              {
                type = "command";
                command = lib.getExe localPluginSkillUsageRecorder;
              }
            ];
          }
        ];
      };
in
{
  inherit
    claudeIpGuard
    claudeStatusLine
    healClaudeState
    processWaitGuardHooks
    zellijAttentionHooks
    zellijMarkerHooks
    agentStatusHooks
    ntfyHooks
    claudeIpGuardHooks
    localPluginSkillUsageHooks
    ;
}
