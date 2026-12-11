{ pkgs, lib }:
let
  uuid = "^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$";

  record = pkgs.writeShellApplication {
    name = "agy-zellij-session";
    runtimeInputs = [
      pkgs.jq
      pkgs.coreutils
    ];
    text = ''
      payload=$(cat)
      if [[ ''${AGY_ZELLIJ_MARKER:-} =~ ^pane\.[a-zA-Z0-9]{12}$ ]]; then
        file="$HOME/.gemini/antigravity-cli/zellij/$AGY_ZELLIJ_MARKER"
        if [[ -f $file ]]; then
          conv=$(jq -er '.conversationId // empty | select(test("${uuid}"))' <<<"$payload" 2>/dev/null || true)
          if [[ -n $conv ]]; then
            temporary=$(mktemp "$file.XXXXXX")
            trap 'rm -f -- "$temporary"' EXIT
            printf '%s\n' "$conv" > "$temporary"
            mv -T -- "$temporary" "$file"
          fi
        fi
      fi
      printf '{}\n'
    '';
  };

  resume = pkgs.writeShellApplication {
    name = "agy-zellij-resume";
    text = ''
      marker=$1
      fallback=$2
      shift 2
      conv=""
      if [[ -f $marker ]] && IFS= read -r conv < "$marker" && [[ $conv =~ ${uuid} ]]; then
        exec "$@" --conversation "$conv"
      elif [[ -n $fallback ]]; then
        exec "$@" --conversation "$fallback"
      fi
      exec "$@" --continue
    '';
  };

  run = pkgs.writeShellApplication {
    name = "agy-zellij-run";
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
      unset AGY_ZELLIJ_MARKER
      if [[ -z ''${ZELLIJ_PANE_ID:-} || -n ''${NVIM:-} || -n ''${TMUX:-} || ! -t 0 || ! -t 1 ]]; then
        exec "$child" "$@"
      fi

      args=("$@")
      options=()
      selector=""
      positional=false
      while (($#)); do
        case "$1" in
          --add-dir | --agent | --effort | --mode | --model | --project | --settings)
            (($# >= 2)) || exec "$child" "''${args[@]}"
            options+=("$1" "$2")
            shift 2
            ;;
          --add-dir=* | --agent=* | --effort=* | --mode=* | --model=* | --project=* | --settings=* | --sandbox | --dangerously-skip-permissions | --new-project | --remote-agent | --remote-control)
            options+=("$1")
            shift
            ;;
          --conversation)
            (($# >= 2)) || exec "$child" "''${args[@]}"
            selector=$2
            shift 2
            ;;
          --conversation=*)
            selector="''${1#*=}"
            shift
            ;;
          -c | --continue)
            shift
            ;;
          -i | --prompt-interactive)
            (($# >= 2)) || exec "$child" "''${args[@]}"
            shift 2
            ;;
          --prompt-interactive=*)
            shift
            ;;
          -p | --print | --print=* | --prompt | --prompt=* | -h | --help | -v | --version)
            exec "$child" "''${args[@]}"
            ;;
          --)
            break
            ;;
          -*)
            exec "$child" "''${args[@]}"
            ;;
          *)
            if [[ $positional == false ]]; then
              case "$1" in
                acp | agent | agents | changelog | conversations | help | install | mcp | mic-serve | models | plugin | plugins | remote-control | update | usage)
                  exec "$child" "''${args[@]}"
                  ;;
              esac
              positional=true
            fi
            shift
            ;;
        esac
      done

      zellij=(${lib.getExe pkgs.zellij} action set-resurrect-command)
      pane=(--pane-id "$ZELLIJ_PANE_ID")
      dir="$HOME/.gemini/antigravity-cli/zellij"
      install -d -m 700 -- "$dir"
      marker=$(mktemp "$dir/pane.XXXXXXXXXXXX")
      export AGY_ZELLIJ_MARKER="''${marker##*/}"
      if ! "''${zellij[@]}" "''${pane[@]}" --cwd "$PWD" -- agy-zellij-resume "$marker" "$selector" "$launcher" "''${outer[@]}" "''${options[@]}" >/dev/null; then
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
  hook = {
    SessionStart = [
      {
        type = "command";
        command = lib.getExe record;
        timeout = 5;
      }
    ];
  };
}
