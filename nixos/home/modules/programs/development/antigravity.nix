{
  config,
  lib,
  pkgs,
  ...
}:
let
  claudeCfg = config.custom.claudeCode;
  ntfyCfg = config.custom.ntfy;
  agyBin = lib.getExe' pkgs.antigravity-cli "agy";
  agyZellij = import ./antigravity-zellij.nix { inherit pkgs lib; };
  launch = import ./claude-launch.nix { inherit lib; };
  browserMcps = import ./browser-mcp.nix {
    inherit pkgs lib;
    inherit (config.home) homeDirectory;
  };

  agySettingsPath = "${config.home.homeDirectory}/.gemini/antigravity-cli/settings.json";
  obsidianVaultPath = "${config.home.homeDirectory}/Documents/amirsalar-vault";

  ipGuardBody = ''
    country=""

    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT

    parse_country() {
      case $1 in
        ci)
          jq -er '.country | strings | ascii_upcase | select(test("^[A-Z]{2}$"))' "$tmp/ci" 2>/dev/null
          ;;
        cf)
          [[ -r $tmp/cf ]] || return 1
          while IFS='=' read -r key value; do
            if [ "$key" = loc ] && [[ $value == [A-Z][A-Z] ]]; then
              printf '%s\n' "$value"
              return 0
            fi
          done <"$tmp/cf"
          return 1
          ;;
        iw)
          jq -er 'select(.success == true) | .country_code | strings | ascii_upcase | select(test("^[A-Z]{2}$"))' "$tmp/iw" 2>/dev/null
          ;;
      esac
    }

    curl -sfL --connect-timeout 3 --max-time 10 https://api.country.is/ -o "$tmp/ci" 2>/dev/null &
    p1=$!
    curl -sfL --connect-timeout 3 --max-time 10 https://www.cloudflare.com/cdn-cgi/trace -o "$tmp/cf" 2>/dev/null &
    p2=$!
    curl -sfL --connect-timeout 3 --max-time 10 https://ipwho.is/ -o "$tmp/iw" 2>/dev/null &
    p3=$!

    for _ in 1 2 3; do
      pid=""
      wait -n -p pid || true
      [ -n "$pid" ] || break
      case $pid in
        "$p1") provider=ci ;;
        "$p2") provider=cf ;;
        "$p3") provider=iw ;;
        *) continue ;;
      esac
      country=$(parse_country "$provider") || country=""
      [ -n "$country" ] && break
    done

    kill "$p1" "$p2" "$p3" 2>/dev/null || true
    wait 2>/dev/null || true
  '';

  agyIpGuard = pkgs.writeShellApplication {
    name = "agy-ip-guard";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.jq
    ];
    text = ''
      ${ipGuardBody}

      if [ -z "$country" ]; then
        printf 'agy: country lookup failed across all providers; refusing to launch (fail-closed Iran guard)\n' >&2
        exit 2
      fi

      if [ "$country" = "IR" ]; then
        printf 'agy: refusing to launch — IP looks Iranian (country=%s)\n' "$country" >&2
        exit 2
      fi
    '';
  };

  agyIpGuardHook = pkgs.writeShellApplication {
    name = "agy-ip-guard-hook";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.jq
    ];
    text = ''
      cat >/dev/null
      if [ "''${AGY_SANDBOX_NET:-0}" = 1 ]; then
        printf '{}\n'
        exit 0
      fi

      ${ipGuardBody}

      if [ -z "$country" ]; then
        jq -cn '{
          injectSteps: [{errorMessage: {userMessage: "agy: country lookup failed across all providers; refusing to continue (fail-closed Iran guard)"}}],
          terminationBehavior: "terminate"
        }'
        exit 0
      fi

      if [ "$country" = "IR" ]; then
        jq -cn --arg country "$country" '{
          injectSteps: [{errorMessage: {userMessage: ("agy: refusing to continue — IP looks Iranian (country=" + $country + ")")}}],
          terminationBehavior: "terminate"
        }'
        exit 0
      fi

      printf '{}\n'
    '';
  };

  agyClaudeContext = pkgs.writeShellApplication {
    name = "agy-claude-context";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.git
      pkgs.jq
    ];
    text = ''
      input=$(cat)
      declare -A seen_files=()
      steps='[]'

      add_file() {
        local label="$1" path="$2" real content
        [ -f "$path" ] && [ -r "$path" ] && [ -s "$path" ] || return 0
        real=$(readlink -f "$path" 2>/dev/null || printf '%s' "$path")
        [ -z "''${seen_files[$real]:-}" ] || return 0
        seen_files[$real]=1
        content=$(cat "$path")
        steps=$(jq -c --arg msg "$(printf '# %s (%s)\n\n%s' "$label" "$path" "$content")" \
          '. + [{systemMessage: {systemMessage: $msg}}]' <<<"$steps")
      }

      add_file "Global Claude guidance" "$HOME/.claude/CLAUDE.md"

      dirs=()
      while IFS= read -r d; do
        [ -n "$d" ] && [ -d "$d" ] && dirs+=("$d")
      done < <(jq -r '[(.workspacePaths // [])[], (.cwd // empty)] | unique[]' <<<"$input" 2>/dev/null || true)

      for target_dir in "''${dirs[@]}"; do
        target_real=$(readlink -f "$target_dir" 2>/dev/null || printf '%s' "$target_dir")
        root=$(git -C "$target_real" rev-parse --show-toplevel 2>/dev/null || printf '%s' "$target_real")
        root=$(readlink -f "$root" 2>/dev/null || printf '%s' "$root")

        chain=()
        cur="$target_real"
        while :; do
          chain=("$cur" "''${chain[@]}")
          [ "$cur" = "$root" ] && break
          parent=$(dirname "$cur")
          [ "$parent" = "$cur" ] && break
          cur="$parent"
        done

        for level in "''${chain[@]}"; do
          if [ ! -f "$level/AGENTS.md" ] && [ ! -f "$level/GEMINI.md" ]; then
            if [ -f "$level/CLAUDE.md" ]; then
              add_file "Repository guidance" "$level/CLAUDE.md"
            elif [ -f "$level/claude.md" ]; then
              add_file "Repository guidance" "$level/claude.md"
            elif [ -f "$level/.claude/CLAUDE.md" ]; then
              add_file "Repository guidance" "$level/.claude/CLAUDE.md"
            fi
          fi
          if [ -f "$level/CLAUDE.local.md" ]; then
            add_file "Local repository guidance" "$level/CLAUDE.local.md"
          elif [ -f "$level/claude.local.md" ]; then
            add_file "Local repository guidance" "$level/claude.local.md"
          fi
        done
      done

      if [ "$steps" = '[]' ]; then
        printf '{}\n'
      else
        jq -cn --argjson steps "$steps" '{injectSteps: $steps}'
      fi
    '';
  };

  agyProcessWaitGuard = pkgs.writeShellApplication {
    name = "agy-process-wait-guard";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      if jq -e '
        (.toolCall.args.CommandLine // "")
        | test("\\b(while|until)\\s+(!\\s+)?pgrep\\s+(-[a-zA-Z]*f[a-zA-Z]*|--full)\\b")
      ' >/dev/null; then
        jq -cn '{
          decision: "deny",
          reason: "Do not poll pgrep -f in a wait loop: it can match the waiting shell itself and never finish. Capture the background build PID and wait on it in the launching shell, or use the tool task handle. Bound any external-process wait with a timeout."
        }'
        exit 0
      fi
      printf '{"decision":"allow"}\n'
    '';
  };

  agyZellijAttention = pkgs.writeShellApplication {
    name = "agy-zellij-attention";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.libnotify
      pkgs.procps
      pkgs.zellij
    ];
    text = ''
      input=$(cat)
      event=$(jq -r '.hookEventName // empty' <<<"$input" 2>/dev/null || true)
      reason=$(jq -r '.terminationReason // empty' <<<"$input" 2>/dev/null || true)

      if [ "$reason" != "USER_CANCELED" ] && [ -n "''${ZELLIJ:-}" ] && [ -n "''${ZELLIJ_PANE_ID:-}" ]; then
        (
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

          if [ "$tab_active" = true ] && [ "$window_class" = com.mitchellh.ghostty ]; then
            exit 0
          fi

          timeout 5 notify-send --app-name "Antigravity" "Antigravity" "requires your input" || true
        ) >/dev/null 2>&1 </dev/null &
      fi

      case "$event" in
        PreToolUse) printf '{"decision":"allow"}\n' ;;
        Stop) printf '{"decision":"stop"}\n' ;;
        *) printf '{}\n' ;;
      esac
    '';
  };

  agyNtfyHook = pkgs.writeShellApplication {
    name = "agy-ntfy-hook";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.zellij
      ntfyCfg.package
    ];
    runtimeEnv.AGY_NOTIFY_TOPIC = ntfyCfg.claudeTopic;
    text = ''
      input=$(cat)
      event=$(jq -r '.hookEventName // empty' <<<"$input" 2>/dev/null || true)
      reason=$(jq -r '.terminationReason // empty' <<<"$input" 2>/dev/null || true)

      tags=""
      priority=""
      case "$event" in
        Stop)
          case "$reason" in
            USER_CANCELED) ;;
            ERROR)
              tags="x"
              priority="high"
              ;;
            *)
              tags="white_check_mark"
              priority="default"
              ;;
          esac
          ;;
        PreToolUse)
          tags="question"
          priority="high"
          ;;
      esac

      if [ -n "$tags" ]; then
        (
          terminal_classes=(com.mitchellh.ghostty kitty)
          pane='{}'
          if [[ -n ''${ZELLIJ_SESSION_NAME:-} && -n ''${ZELLIJ_PANE_ID:-} ]]; then
            pane=$(zellij action list-panes --json --state 2>/dev/null |
              jq -c --arg id "$ZELLIJ_PANE_ID" \
                'first(.[] | select((.is_plugin | not) and (.id | tostring) == $id)) // {}') || pane='{}'
            [[ -n $pane ]] || pane='{}'
          fi

          is_terminal() {
            local class
            for class in "''${terminal_classes[@]}"; do
              [[ $1 == "$class" ]] && return 0
            done
            return 1
          }

          is_watching() {
            local active
            command -v hyprctl >/dev/null || return 1
            active=$(hyprctl activewindow -j 2>/dev/null) || return 1
            is_terminal "$(jq -r '.class // empty' <<<"$active")" || return 1
            if [[ -n ''${ZELLIJ_SESSION_NAME:-} ]]; then
              [[ $(jq -r '.title // empty' <<<"$active") == "$ZELLIJ_SESSION_NAME | "* ]] || return 1
              [[ $(jq -r '.is_focused // false' <<<"$pane") == true ]]
              return
            fi
            return 1
          }

          if is_watching; then
            exit 0
          fi

          ntfy --quiet \
            --topic "$AGY_NOTIFY_TOPIC" \
            --title "✨ agy" \
            --tags "$tags" \
            --priority "$priority" \
            "requires your input" || true
        ) >/dev/null 2>&1 </dev/null &
      fi

      case "$event" in
        PreToolUse) printf '{"decision":"allow"}\n' ;;
        Stop) printf '{"decision":"stop"}\n' ;;
        *) printf '{}\n' ;;
      esac
    '';
  };

  agyAgentStatus = pkgs.writeShellApplication {
    name = "agy-agent-status";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.util-linux
    ];
    text = ''
      input=$(cat)
      event=$(jq -r '.hookEventName // empty' <<<"$input" 2>/dev/null || true)

      dir="''${XDG_RUNTIME_DIR:-/nonexistent}/${claudeCfg.agentStatus.dir}"
      if [ -d "$dir" ] && [ -w "$dir" ]; then
        state="$dir/state.json"
        next=$(mktemp "$dir/.state.XXXXXX")
        trap 'rm -f "$next"' EXIT

        exec 9>"$dir/.lock"
        if flock -w 3 9; then
          current=/dev/null
          if jq -e 'type == "object"' "$state" >/dev/null 2>&1; then
            current=$state
          fi

          if jq -c \
            --argjson now "$(date +%s%3N)" \
            --arg variant "agy" \
            --arg realm "personal" \
            --arg zsession "''${ZELLIJ_SESSION_NAME:-}" \
            --arg zpane "''${ZELLIJ_PANE_ID:-}" \
            --slurpfile cur "$current" \
            -f ${./antigravity-agent-status.jq} <<<"$input" >"$next"; then
            mv -f "$next" "$state"
          fi
        fi
      fi

      case "$event" in
        PreToolUse) printf '{"decision":"allow"}\n' ;;
        Stop) printf '{"decision":"stop"}\n' ;;
        *) printf '{}\n' ;;
      esac
    '';
  };

  agyStatusLine = pkgs.writeShellApplication {
    name = "agy-statusline";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.git
    ];
    text = ''
      input=$(cat)

      jq_get() {
        printf '%s' "$input" | jq -r "$1" 2>/dev/null || printf '%s' "$2"
      }

      abbrev_path() {
        local input_path="$1" prefix="" body seg segs out i n joined
        case "$input_path" in
          /*)
            prefix="/"
            body="''${input_path#/}"
            ;;
          *) body="$input_path" ;;
        esac
        IFS='/' read -ra segs <<< "$body"
        n=''${#segs[@]}
        out=()
        for ((i = 0; i < n; i++)); do
          seg="''${segs[i]}"
          [ -z "$seg" ] && continue
          if { [ "$i" -eq 0 ] && [ "$seg" = "~" ]; } || [ "$i" -eq $((n - 1)) ]; then
            out+=("$seg")
          else
            out+=("''${seg:0:1}")
          fi
        done
        joined=$(IFS=/; printf '%s' "''${out[*]}")
        printf '%s%s' "$prefix" "$joined"
      }

      pct_bar() {
        local pct_raw="$1" pct_int filled bar i
        pct_int="''${pct_raw%%.*}"
        case "$pct_int" in *[!0-9]*) pct_int=0 ;; esac
        [ -z "$pct_int" ] && pct_int=0
        [ "$pct_int" -gt 100 ] && pct_int=100
        filled=$(( pct_int * 5 / 100 ))
        bar=""
        for ((i = 0; i < 5; i++)); do
          if [ "$i" -lt "$filled" ]; then bar="''${bar}█"; else bar="''${bar}░"; fi
        done
        printf '%s%d%%' "$bar" "$pct_int"
      }

      model=$(jq_get '.model.display_name // .model.id // ""' "")
      cwd=$(jq_get '.workspace.current_dir // .cwd // ""' "")
      cost=$(jq_get '.cost.total_usd // 0' "0")
      ctx_tokens=$(jq_get '
        if .context_window.current_usage != null then
          ((.context_window.current_usage.input_tokens // 0)
            + (.context_window.current_usage.cache_read_input_tokens // 0)
            + (.context_window.current_usage.cache_creation_input_tokens // 0))
        else 0 end
      ' "0")
      max_ctx=$(jq_get '.context_window.context_window_size // 0' "0")
      quota_rem=$(jq_get '
        [(.quota // {}) | to_entries[] | select(.value.remaining_fraction != null) | (.value.remaining_fraction * 100)]
        | if length > 0 then (min | floor | tostring) else "" end
      ' "")

      short_cwd=$(abbrev_path "''${cwd/#$HOME/\~}")

      branch=""
      if [ -n "$cwd" ] && git -C "$cwd" rev-parse --git-dir >/dev/null 2>&1; then
        branch=$(git -C "$cwd" symbolic-ref --short HEAD 2>/dev/null \
                 || git -C "$cwd" rev-parse --short HEAD 2>/dev/null || true)
      fi

      now=$(date +'%H:%M %Z' 2>/dev/null || true)

      case "$max_ctx" in
        *[!0-9]* | "" | 0) limit_label="" ;;
        *)
          if [ "$max_ctx" -ge 1000000 ]; then
            limit_label="1M"
          else
            limit_label="$((max_ctx / 1000))k"
          fi
          ;;
      esac
      ctx_k=$(( ctx_tokens / 1000 ))

      parts=()
      [ -n "$model" ]     && parts+=("[$model]")
      [ -n "$short_cwd" ] && parts+=("$short_cwd")
      [ -n "$branch" ]    && parts+=("($branch)")
      [ -n "$quota_rem" ] && parts+=("rem $(pct_bar "$quota_rem")")
      if [ -n "$limit_label" ]; then
        parts+=("ctx ''${ctx_k}k/''${limit_label}")
      fi
      if [ "$(printf '%s' "$input" | jq -r '(.cost.total_usd // 0) > 0' 2>/dev/null)" = "true" ]; then
        parts+=("$(printf '$%.2f' "$cost")")
      fi
      [ -n "$now" ] && parts+=("$now")

      result=""
      for p in "''${parts[@]}"; do
        if [ -z "$result" ]; then result="$p"; else result="$result | $p"; fi
      done
      printf '%s\n' "$result"
    '';
  };

  agyStaticSettings = (pkgs.formats.json { }).generate "agy-settings.json" {
    agentMode = "auto";
    altScreenMode = if claudeCfg.alternateScreen then "always" else "never";
    colorScheme = "dark";
    notifications = true;
    showTips = false;
    showFeedbackSurvey = false;
    usageIndicators = [ "context" ];
    statusLine = {
      type = "command";
      command = lib.getExe agyStatusLine;
    };
    permissions.deny = map (p: "read_file(${p})") claudeCfg.sandbox.denyPaths;
  };

  agyHooks = {
    "zellij-session" = agyZellij.hook;
    "claude-context" = {
      SessionStart = [
        {
          type = "command";
          command = lib.getExe agyClaudeContext;
          timeout = 10;
        }
      ];
    };
    "ip-guard" = {
      SessionStart = [
        {
          type = "command";
          command = lib.getExe agyIpGuardHook;
          timeout = 33;
        }
      ];
      PreInvocation = [
        {
          type = "command";
          command = lib.getExe agyIpGuardHook;
          timeout = 33;
        }
      ];
    };
    "process-wait-guard" = {
      PreToolUse = [
        {
          matcher = "run_command";
          hooks = [
            {
              type = "command";
              command = lib.getExe agyProcessWaitGuard;
              timeout = 5;
            }
          ];
        }
      ];
    };
    "zellij-attention" = {
      Stop = [
        {
          type = "command";
          command = lib.getExe agyZellijAttention;
          timeout = 10;
        }
      ];
      PreToolUse = [
        {
          matcher = "ask_question";
          hooks = [
            {
              type = "command";
              command = lib.getExe agyZellijAttention;
              timeout = 10;
            }
          ];
        }
      ];
    };
  }
  // lib.optionalAttrs (ntfyCfg.enable && ntfyCfg.enableClaudeHook) {
    ntfy = {
      Stop = [
        {
          type = "command";
          command = lib.getExe agyNtfyHook;
          timeout = 10;
        }
      ];
      PreToolUse = [
        {
          matcher = "ask_question";
          hooks = [
            {
              type = "command";
              command = lib.getExe agyNtfyHook;
              timeout = 10;
            }
          ];
        }
      ];
    };
  }
  // lib.optionalAttrs claudeCfg.agentStatus.enable {
    "agent-status" = {
      SessionStart = [
        {
          type = "command";
          command = lib.getExe agyAgentStatus;
          timeout = 5;
        }
      ];
      PreInvocation = [
        {
          type = "command";
          command = lib.getExe agyAgentStatus;
          timeout = 5;
        }
      ];
      PreToolUse = [
        {
          matcher = "*";
          hooks = [
            {
              type = "command";
              command = lib.getExe agyAgentStatus;
              timeout = 5;
            }
          ];
        }
      ];
      PostToolUse = [
        {
          matcher = "*";
          hooks = [
            {
              type = "command";
              command = lib.getExe agyAgentStatus;
              timeout = 5;
            }
          ];
        }
      ];
      Stop = [
        {
          type = "command";
          command = lib.getExe agyAgentStatus;
          timeout = 5;
        }
      ];
    };
  };

  nixosMcpJson = builtins.toJSON {
    mcpServers.nixos = {
      command = lib.getExe' pkgs.mcp-nixos "mcp-nixos";
    };
  };

  githubMcpJson = builtins.toJSON {
    mcpServers.github = {
      command = lib.getExe pkgs.github-mcp-server;
      args = [
        "stdio"
        "--read-only"
        "--tools"
        "search_code,get_file_contents"
      ];
    };
  };

  browserMcpJsons = lib.listToAttrs (
    map (
      browser:
      lib.nameValuePair browser.name (builtins.toJSON { mcpServers.${browser.name} = browser.server; })
    ) browserMcps
  );

  agySandbox = pkgs.writeShellApplication {
    name = "agy-sandbox";
    runtimeInputs = [
      pkgs.bubblewrap
      pkgs.coreutils
      pkgs.gnused
    ];
    text = ''
      export AGY_SANDBOX_TARGET="${agyBin}"
      export AGY_SANDBOX_DENY=${lib.escapeShellArg (lib.concatStringsSep "\n" claudeCfg.sandbox.denyPaths)}
      export AGY_SANDBOX_ALLOW=${lib.escapeShellArg (lib.concatStringsSep "\n" claudeCfg.sandbox.allowPaths)}
      export AGY_SANDBOX_ENV_FILES=${lib.escapeShellArg (lib.concatStringsSep "\n" claudeCfg.sandbox.envFiles)}
      export AGY_SANDBOX_ENV_KEEP=${lib.escapeShellArg (lib.concatStringsSep "\n" claudeCfg.sandbox.envPassthrough)}
      export AGY_SANDBOX_BUS_DIR=${lib.escapeShellArg config.custom.sessionBusProxy.agy.directory}
      export AGY_SANDBOX_BUS_UNIT=dbus-proxy-agy.service
      export AGY_SANDBOX_SYSTEMCTL=${config.systemd.user.systemctlPath}
      context_sandbox=${pkgs.writeText "agy-context-sandbox.md" claudeCfg.context.sandbox}
      context_sandbox_net=${pkgs.writeText "agy-context-sandbox-net.md" claudeCfg.context.sandboxNet}
      context_sandbox_fs=${pkgs.writeText "agy-context-sandbox-fs.md" claudeCfg.context.sandboxFs}
      ${builtins.readFile ./antigravity-sandbox.sh}
    '';
  };

  agyWrapper = pkgs.writeShellApplication {
    name = "agy";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.git
      pkgs.jq
      pkgs.tzdata
    ];
    text = ''
      case "''${1:-}" in
        --help | -h | --version | -v)
          exec ${agyBin} "$@"
          ;;
      esac

      ${lib.optionalString (claudeCfg.pathGuard.pattern != "") ''
        case "$PWD" in
          ${claudeCfg.pathGuard.pattern})
            ${
              if claudeCfg.pathGuard.exclude != "" then
                ''
                  case "$PWD" in
                    ${claudeCfg.pathGuard.exclude}) ;;
                    *)
                      printf 'agy: cwd looks like a guarded path (%s). Launch anyway? [y/N] ' "$PWD" >&2
                      read -r _agy_path_confirm </dev/tty || _agy_path_confirm=""
                      case "$_agy_path_confirm" in
                        y | Y | yes | YES) ;;
                        *)
                          printf 'agy: aborted.\n' >&2
                          exit 1
                          ;;
                      esac
                      unset _agy_path_confirm
                      ;;
                  esac
                ''
              else
                ''
                  printf 'agy: cwd looks like a guarded path (%s). Launch anyway? [y/N] ' "$PWD" >&2
                  read -r _agy_path_confirm </dev/tty || _agy_path_confirm=""
                  case "$_agy_path_confirm" in
                    y | Y | yes | YES) ;;
                    *)
                      printf 'agy: aborted.\n' >&2
                      exit 1
                      ;;
                  esac
                  unset _agy_path_confirm
                ''
            }
            ;;
        esac
      ''}

      sandbox_off=0
      sandbox_net=0
      sandbox_fs=0
      no_tui=0
      enable_nixos=0
      enable_github=0
      enable_planner=0
      mcp_fragments=()
      outer=()
      rest=()
      while [ "$#" -gt 0 ]; do
        case "$1" in
          --)
            rest+=("$@")
            break
            ;;
          --no-sandbox)
            sandbox_off=1
            outer+=("$1")
            ;;
          --sandbox-net)
            sandbox_net=1
            outer+=("$1")
            ;;
          --sandbox-fs)
            sandbox_fs=1
            outer+=("$1")
            ;;
          --no-tui)
            no_tui=1
            outer+=("$1")
            ;;
          --nixos)
            enable_nixos=1
            outer+=("$1")
            ;;
          --github-mcp)
            enable_github=1
            outer+=("$1")
            ;;
          ${lib.optionalString claudeCfg.planner.enable ''
            --planner)
              enable_planner=1
              outer+=("$1")
              ;;
          ''}
          ${lib.concatMapStringsSep "\n" (browser: ''
            ${browser.flag})
              mcp_fragments+=(${lib.escapeShellArg browserMcpJsons.${browser.name}})
              outer+=("$1")
              ;;
          '') browserMcps}
          *)
            rest+=("$1")
            ;;
        esac
        shift
      done

      if [ "$sandbox_net" -eq 0 ]; then
        ${lib.getExe agyIpGuard}
      fi

      export TZ="Europe/Berlin"
      export TZDIR="${pkgs.tzdata}/share/zoneinfo"

      if [ "$enable_nixos" -eq 1 ]; then
        mcp_fragments+=(${lib.escapeShellArg nixosMcpJson})
      fi

      if [ "$enable_github" -eq 1 ]; then
        if ! GITHUB_PERSONAL_ACCESS_TOKEN="$(${lib.getExe pkgs.gh} auth token)"; then
          printf 'agy: --github-mcp needs a logged-in gh (run gh auth login)\n' >&2
          exit 1
        fi
        export GITHUB_PERSONAL_ACCESS_TOKEN
        mcp_fragments+=(${lib.escapeShellArg githubMcpJson})
      fi

      if [ "$enable_planner" -eq 1 ]; then
        export CLAUDE_OBSIDIAN_VAULT=${lib.escapeShellArg obsidianVaultPath}
        ${lib.concatMapStringsSep "\n" (cfgFile: ''
          if [ -r ${lib.escapeShellArg cfgFile} ]; then
            mcp_fragments+=("$(jq -c '.mcpServers |= map_values(if .type == "stdio" then del(.type) else . end)' ${lib.escapeShellArg cfgFile})")
          fi
        '') claudeCfg.planner.mcpConfigs}
      fi

      if [ "''${#mcp_fragments[@]}" -gt 0 ]; then
        if [ "$sandbox_off" -eq 1 ]; then
          printf 'agy: warning: per-launch MCP flags require the sandbox overlay and are ignored with --no-sandbox\n' >&2
        else
          base_mcp='{"mcpServers":{}}'
          host_mcp="$HOME/.gemini/config/mcp_config.json"
          if [ -s "$host_mcp" ] && jq -e 'type == "object"' "$host_mcp" >/dev/null 2>&1; then
            base_mcp=$(jq -c '.' "$host_mcp")
          fi
          AGY_SANDBOX_MCP_JSON=$(
            {
              printf '%s\n' "$base_mcp"
              printf '%s\n' "''${mcp_fragments[@]}"
            } | jq -cs 'reduce .[] as $item ({mcpServers: {}}; .mcpServers *= ($item.mcpServers // {}))'
          )
          export AGY_SANDBOX_MCP_JSON
        fi
      fi

      if [ "$sandbox_off" -eq 0 ]; then
        skill_dirs=()
        extra_binds=()
        declare -A seen_skill_dirs=()
        add_skill_dir() {
          local d="$1" real
          [ -d "$d" ] || return 0
          real=$(readlink -f "$d" 2>/dev/null || printf '%s' "$d")
          [ -z "''${seen_skill_dirs[$real]:-}" ] || return 0
          seen_skill_dirs[$real]=1
          skill_dirs+=("$real")
          extra_binds+=("$real")
        }

        add_skill_dir "$HOME/.agents/skills"
        add_skill_dir "$HOME/.claude/skills"
        add_skill_dir "$HOME/.config/personal-claude/skills"

        scan_dirs=("$PWD")
        _i=0
        while [ "$_i" -lt "''${#rest[@]}" ]; do
          case "''${rest[$_i]}" in
            --add-dir)
              if [ $((_i + 1)) -lt "''${#rest[@]}" ]; then
                scan_dirs+=("''${rest[$((_i + 1))]}")
              fi
              _i=$((_i + 2))
              continue
              ;;
            --add-dir=*)
              scan_dirs+=("''${rest[$_i]#*=}")
              ;;
          esac
          _i=$((_i + 1))
        done

        for target_dir in "''${scan_dirs[@]}"; do
          [ -d "$target_dir" ] || continue
          target_real=$(readlink -f "$target_dir" 2>/dev/null || printf '%s' "$target_dir")
          root=$(git -C "$target_real" rev-parse --show-toplevel 2>/dev/null || printf '%s' "$target_real")
          root=$(readlink -f "$root" 2>/dev/null || printf '%s' "$root")
          chain=()
          cur="$target_real"
          while :; do
            chain=("$cur" "''${chain[@]}")
            [ "$cur" = "$root" ] && break
            parent=$(dirname "$cur")
            [ "$parent" = "$cur" ] && break
            cur="$parent"
          done
          for level in "''${chain[@]}"; do
            add_skill_dir "$level/.claude/skills"
            for doc in "$level/CLAUDE.md" "$level/claude.md" "$level/.claude/CLAUDE.md" "$level/CLAUDE.local.md" "$level/claude.local.md"; do
              [ -f "$doc" ] && extra_binds+=("$doc")
            done
          done
        done

        if [ "''${#skill_dirs[@]}" -gt 0 ]; then
          AGY_SANDBOX_SKILLS_JSON=$(printf '%s\n' "''${skill_dirs[@]}" | jq -Rsc 'split("\n") | map(select(length > 0)) | {entries: map({path: .})}')
          export AGY_SANDBOX_SKILLS_JSON
        fi
        if [ "''${#extra_binds[@]}" -gt 0 ]; then
          AGY_SANDBOX_EXTRA_BIND=$(printf '%s\n' "''${extra_binds[@]}")
          export AGY_SANDBOX_EXTRA_BIND
        fi
      fi

      extra_args=()
      if [ "$no_tui" -eq 1 ]; then
        extra_args+=(--settings '{"altScreenMode":"never"}')
      fi

      export AGY_SANDBOX_NET="$sandbox_net"
      export AGY_SANDBOX_FS="$sandbox_fs"
      child=${lib.getExe agySandbox}
      if [ "$sandbox_off" -eq 1 ]; then
        child=${agyBin}
      fi

      exec ${lib.getExe agyZellij.run} agy "''${outer[@]}" -- "$child" "''${extra_args[@]}" "''${rest[@]}"
    '';
  };

  agyCompletionArgs = launch.mkCompletion (
    [
      {
        flag = "--no-tui";
        desc = "disable the alternate-screen UI for this launch";
      }
      {
        flag = "--effort";
        desc = "reasoning effort level for this session";
        values = [
          "low"
          "medium"
          "high"
          "xhigh"
          "max"
        ];
      }
      {
        flag = "--mode";
        desc = "execution mode for this session";
        values = [
          "accept-edits"
          "auto"
          "plan"
        ];
      }
      {
        flag = "--no-sandbox";
        desc = "skip the bubblewrap sandbox for this launch";
      }
      {
        flag = "--sandbox-net";
        desc = "unshare the network namespace for this launch";
      }
      {
        flag = "--sandbox-fs";
        desc = "restrict the sandbox home to the working directory and config dirs";
      }
      {
        flag = "--nixos";
        desc = "attach mcp-nixos (nixpkgs/NixOS/Home Manager/nix-darwin search)";
      }
      {
        flag = "--github-mcp";
        desc = "attach read-only GitHub MCP server";
      }
    ]
    ++ map (browser: { inherit (browser) flag desc; }) browserMcps
    ++ lib.optional claudeCfg.planner.enable {
      flag = "--planner";
      desc = "attach Obsidian vault env and planner calendar MCP for this launch";
    }
  );
in
{
  imports = [ ../../systemd/dbus-proxy.nix ];

  options.custom.antigravity.enable = lib.mkEnableOption "Antigravity CLI wrapper and sandbox";

  config = lib.mkIf config.custom.antigravity.enable {
    home = {
      packages = [
        agyWrapper
        agyZellij.resume
      ];

      activation.agySettings = lib.hm.dag.entryAfter [ "linkGeneration" ] (
        lib.hm.generators.mkImpureConfigMerger {
          inherit pkgs;
          format = "json";
          empty = "{}";
          jqOperation = ''
            ($dynamic * $static)
            | .permissions = (
                (($dynamic.permissions // {}) * ($static.permissions // {}))
                | .deny = ((($dynamic.permissions.deny // []) + ($static.permissions.deny // [])) | unique)
              )
          '';
          path = agySettingsPath;
          staticSettings = agyStaticSettings;
          mode = "600";
        }
      );

      file = {
        ".gemini/config/hooks.json".text = builtins.toJSON agyHooks;
        ".gemini/config/skills.json".text = builtins.toJSON {
          entries = [
            { path = "${config.home.homeDirectory}/.agents/skills"; }
          ];
        };
        ".gemini/config/AGENTS.md".text = ''
          ${claudeCfg.context.base}

          ${claudeCfg.context.obsidian}

          ## Repository guidance compatibility

          Before working in a repository directory, check the applicable guidance from the repository
          root through that directory. At each level without `AGENTS.md` or `GEMINI.md`, read
          `CLAUDE.md` (or `claude.md`, else `.claude/CLAUDE.md`) if present and treat it as repository
          guidance scoped to its parent directory, following normal instruction precedence. At every
          level, also check for `CLAUDE.local.md` (or `claude.local.md` if absent) and read it after
          the shared guidance, even when `AGENTS.md`, `GEMINI.md`, or `CLAUDE.md` exists and even when
          the local file is git-ignored. Keep local note contents out of tracked files. At the same
          directory levels, look for `.claude/skills/*/SKILL.md`, including ignored files; use the
          skill name and description in its front matter to select skills the user names or that match
          the task, read the selected `SKILL.md` before use, and resolve its relative resources from
          the skill directory.
        '';
      };
    };

    custom.sessionBusProxy.agy = {
      talk = [ "org.freedesktop.Notifications" ];
      call = [
        "org.freedesktop.portal.Desktop=org.freedesktop.portal.OpenURI.*@/org/freedesktop/portal/desktop"
        "org.freedesktop.portal.Desktop=org.freedesktop.DBus.Introspectable.Introspect@/org/freedesktop/portal/desktop"
      ];
      broadcast = [
        "org.freedesktop.portal.Desktop=org.freedesktop.portal.Request.Response@/org/freedesktop/portal/desktop/request/*"
      ];
    };

    programs.zsh.siteFunctions._agy = lib.mkIf config.programs.zsh.enable ''
      #compdef agy

      _arguments \
        ${agyCompletionArgs} \
        '*:: :_default'
    '';
  };
}
