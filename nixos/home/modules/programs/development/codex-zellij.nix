{ pkgs, lib }:
let
  uuid = "^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$";
  record = pkgs.writeShellApplication {
    name = "codex-zellij-session";
    runtimeInputs = [
      pkgs.jq
      pkgs.coreutils
    ];
    text = ''
      [[ ''${CODEX_ZELLIJ_MARKER:-} =~ ^pane\.[a-zA-Z0-9]{12}$ ]] || exit 0
      file="''${CODEX_HOME:-$HOME/.codex}/zellij/$CODEX_ZELLIJ_MARKER"
      [[ -f $file ]] || exit 0
      thread=$(jq -er '.session_id | select(test("${uuid}"))') || exit 0
      temporary=$(mktemp "$file.XXXXXX")
      trap 'rm -f -- "$temporary"' EXIT
      printf '%s\n' "$thread" > "$temporary"
      mv -T -- "$temporary" "$file"
    '';
  };

  resume = pkgs.writeShellApplication {
    name = "codex-zellij-resume";
    text = ''
      marker=$1
      fallback=$2
      shift 2
      export CODEX_HOME="''${marker%/zellij/*}"
      thread=""
      if [[ -f $marker ]] && IFS= read -r thread < "$marker" && [[ $thread =~ ${uuid} ]]; then
        exec "$@" resume "$thread"
      elif [[ -n $fallback ]]; then
        exec "$@" resume "$fallback"
      fi
      exec "$@" resume
    '';
  };

  run = pkgs.writeShellApplication {
    name = "codex-zellij-run";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      launcher=$1
      shift
      outer=()
      while [[ $1 != -- ]]; do
        outer+=("$1")
        shift
      done
      shift
      child=$1
      shift
      unset CODEX_ZELLIJ_MARKER
      if [[ -z ''${ZELLIJ_PANE_ID:-} || -n ''${NVIM:-} || -n ''${TMUX:-} || -n ''${CODEX_THREAD_ID:-} || ! -t 0 || ! -t 1 ]]; then
        exec "$child" "$@"
      fi

      args=("$@")
      options=()
      selector=""
      mode=start
      positional=false
      while (($#)); do
        case "$1" in
          -c|--config|--enable|--disable|-m|--model|-p|--profile|-s|--sandbox|-a|--ask-for-approval|-C|--cd|--add-dir|--local-provider)
            (($# >= 2)) || exec "$child" "''${args[@]}"
            options+=("$1" "$2")
            shift 2
            ;;
          --yolo|--dangerously-bypass-approvals-and-sandbox|--approve-for-me|--no-daemon|--no-alt-screen|--search|--oss|--strict-config|--config=*|--enable=*|--disable=*|--model=*|--profile=*|--sandbox=*|--ask-for-approval=*|--cd=*|--add-dir=*|--local-provider=*)
            options+=("$1")
            shift
            ;;
          -i|--image)
            (($# >= 2)) || exec "$child" "''${args[@]}"
            shift 2
            ;;
          --image=*|--worktree) shift ;;
          --last)
            positional=true
            shift
            ;;
          --all|--include-non-interactive) shift ;;
          --)
            if [[ $mode == resume && $positional == false ]]; then selector=''${2:-}; fi
            break
            ;;
          -*)
            exec "$child" "''${args[@]}"
            ;;
          *)
            if [[ $positional == false ]]; then
              if [[ $mode == start ]]; then
                case "$1" in
                  resume|fork)
                    mode=$1
                    shift
                    continue ;;
                  agents|exec|e|review|login|logout|mcp|plugin|app-server|remote-control|completion|update|doctor|sandbox|debug|apply|a|queue|archive|delete|migrate-rollouts|migrate-nfs-db|unarchive|cloud|cloud-tasks|exec-server|features|help|tcp-tunnel|git-credential|app|execpolicy|responses-api-proxy)
                    exec "$child" "''${args[@]}" ;;
                esac
              elif [[ $mode == resume ]]; then
                selector=$1
              fi
              positional=true
            fi
            shift
            ;;
        esac
      done

      zellij=(${lib.getExe pkgs.zellij} action set-resurrect-command)
      pane=(--pane-id "$ZELLIJ_PANE_ID")
      dir="''${CODEX_HOME:-$HOME/.codex}/zellij"
      install -d -m 700 -- "$dir"
      marker=$(mktemp "$dir/pane.XXXXXXXXXXXX")
      export CODEX_ZELLIJ_MARKER="''${marker##*/}"
      if ! "''${zellij[@]}" "''${pane[@]}" --cwd "$PWD" -- codex-zellij-resume "$marker" "$selector" "$launcher" "''${outer[@]}" "''${options[@]}" >/dev/null; then
        rm -f -- "$marker"
        exec "$child" "''${args[@]}"
      fi
      status=0
      "$child" "''${args[@]}" || status=$?
      if "''${zellij[@]}" "''${pane[@]}" --clear >/dev/null 2>&1 && ((status == 0)); then
        rm -f -- "$marker"
      fi
      exit "$status"
    '';
  };
in
{
  inherit run resume;
  hooks.SessionStart = [
    {
      hooks = [
        {
          type = "command";
          command = lib.getExe record;
        }
      ];
    }
  ];
}
