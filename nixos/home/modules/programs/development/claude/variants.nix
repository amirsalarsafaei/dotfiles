{
  config,
  lib,
  pkgs,
  launch,
  hooks,
  usage,
  mcp,
  cliproxy,
  claudeBin,
  obsidianContextPath,
  sandboxSecretDenyPaths,
  workClaudeSharedDir,
  personalClaudeSharedDir,
}:
let
  cfg = config.custom.claudeCode;
  codexEnabled = cfg.enable && cfg.enableCodex;
  hardening = import ../../../../../lib/systemd.nix { inherit lib; };
  inherit (launch) mkBoolFlagParser mkValueFlagParser;

  variantConfigDir = name: "${config.home.homeDirectory}/.config/${name}";
  workRuntimeEnv = cfg.workEnvironment // {
    CLAUDE_VARIANT_REALM = "work";
  };

  workEffortLevel = "xhigh";
  orcaModel = cfg.orcaModel;
  localAnthropicBaseUrl = "http://127.0.0.1:18081";
  localProxyKey = "sk-local";
  localModel = "qwen4-35b-a3b";
  localModelFast = "qwen4-35b-a3b-nothink";

  cavemanLevels = [
    "off"
    "lite"
    "full"
    "ultra"
    "wenyan-lite"
    "wenyan"
    "wenyan-full"
    "wenyan-ultra"
  ];

  mkGithubMarketplace = repo: {
    source = {
      source = "github";
      inherit repo;
    };
  };

  cavemanMarketplace = {
    caveman = mkGithubMarketplace "JuliusBrussee/caveman";
  };
  cavemanPlugin = {
    "caveman@caveman" = true;
  };
  astGrepMarketplace = {
    "ast-grep-marketplace" = mkGithubMarketplace "ast-grep/agent-skill";
  };
  astGrepPlugin = {
    "ast-grep@ast-grep-marketplace" = true;
  };
  obsidianMarketplace = {
    "agricidaniel-claude-obsidian" = mkGithubMarketplace "AgriciDaniel/claude-obsidian";
  };
  obsidianVaultPath = "${config.home.homeDirectory}/${
    config.custom.obsidian.vaultRel or "Documents/amirsalar-vault"
  }";

  localPluginActive =
    cfg.localPlugin.enable
    && cfg.localPlugin.marketplaceName != ""
    && cfg.localPlugin.pluginId != ""
    && cfg.localPlugin.dir != "";

  localPluginMarketplace = lib.optionalAttrs localPluginActive {
    ${cfg.localPlugin.marketplaceName} = {
      source = {
        source = "directory";
        path = cfg.localPlugin.dir;
      };
    };
  };

  localPluginEnabled = lib.optionalAttrs localPluginActive {
    ${cfg.localPlugin.pluginId} = true;
  };

  localPluginPermissions = lib.optionalAttrs localPluginActive {
    allow =
      cfg.localPlugin.allowPermissions
      ++ lib.optional (cfg.localPlugin.dir != "") "Read(/${cfg.localPlugin.dir}/skills/**)"
      ++ lib.optional (cfg.localPlugin.cacheDir != "") "Read(/${cfg.localPlugin.cacheDir}/**)";
  };

  localPluginHasSecurityGate =
    localPluginActive && cfg.localPlugin.securityFlag != "" && cfg.localPlugin.securityDenyTools != [ ];

  localPluginSecurityFlag = {
    flag = cfg.localPlugin.securityFlag;
    desc = cfg.localPlugin.securityDesc;
  };

  flagPlugins =
    lib.optional (localPluginActive && cfg.localPlugin.disableFlag != "") {
      flag = cfg.localPlugin.disableFlag;
      plugin = cfg.localPlugin.pluginId;
      enable = false;
      desc = cfg.localPlugin.disableDesc;
    }
    ++ cfg.pluginEnvironmentFlags
    ++ lib.optional (cfg.enable && cfg.enableCaveman) {
      flag = "--caveman";
      plugin = "caveman@caveman";
      enable = true;
      desc = "enable caveman for this launch (--caveman=LEVEL also sets its level)";
      marketplace = cavemanMarketplace;
      env = {
        CLAUDE_CAVEMAN = "1";
      };
      levelEnv = "CAVEMAN_DEFAULT_MODE";
      levels = cavemanLevels;
    }
    ++ lib.optional cfg.planner.enable {
      flag = "--planner";
      plugin = "claude-obsidian@agricidaniel-claude-obsidian";
      enable = true;
      desc = "enable the Obsidian vault plugin, own-calendar MCP and planner connectors for this launch";
      marketplace = obsidianMarketplace;
      env = {
        CLAUDE_OBSIDIAN_VAULT = obsidianVaultPath;
      };
      inherit (cfg.planner) mcpConfigs;
      gatedTools = map (
        n: "mcp__claude_ai_${lib.replaceStrings [ " " ] [ "_" ] n}"
      ) cfg.planner.connectors;
    };

  gatedFlagPlugins = lib.filter (p: (p.gatedTools or [ ]) != [ ]) flagPlugins;

  commonFlagsZshArgs = launch.mkCompletion (
    [
      {
        flag = "--no-tui";
        desc = "disable the alternate-screen UI for this launch";
      }
      {
        flag = "--effort";
        desc = "effort level for this session";
        values = [
          "low"
          "medium"
          "high"
          "xhigh"
          "max"
        ];
      }
      {
        flag = "--nixos";
        desc = "attach mcp-nixos (nixpkgs/NixOS/Home Manager/nix-darwin search)";
      }
      {
        flag = "--github-mcp";
        desc = "attach read-only GitHub MCP via gh auth token";
      }
    ]
    ++ map (browser: { inherit (browser) flag desc; }) mcp.browserMcps
    ++ lib.optionals cfg.sandbox.enable [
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
        desc = "restrict the sandbox home to the working directory and config dir";
      }
    ]
    ++ flagPlugins
    ++ lib.optional (cfg.enable && localPluginHasSecurityGate) localPluginSecurityFlag
  );

  sandboxParserText = lib.optionalString cfg.sandbox.enable (
    mkBoolFlagParser {
      flag = "--no-sandbox";
      resultVar = "_claude_sandbox_off";
    }
    + mkBoolFlagParser {
      flag = "--sandbox-net";
      resultVar = "_claude_sandbox_net";
    }
    + mkBoolFlagParser {
      flag = "--sandbox-fs";
      resultVar = "_claude_sandbox_fs";
    }
    + ''
      if [ "$_claude_sandbox_off" -eq 1 ]; then
        export CLAUDE_SANDBOX_OFF=1
      fi
      if [ "$_claude_sandbox_net" -eq 1 ]; then
        export CLAUDE_SANDBOX_NET=1
      fi
      if [ "$_claude_sandbox_fs" -eq 1 ]; then
        export CLAUDE_SANDBOX_FS=1
      fi
      unset _claude_sandbox_off _claude_sandbox_net _claude_sandbox_fs
    ''
  );

  effortParserText = ''
    _claude_effort="''${CLAUDE_CODE_EFFORT_DEFAULT:-}"
    ${mkValueFlagParser {
      flag = "--effort";
      resultVar = "_claude_effort";
    }}
    if [ -n "$_claude_effort" ]; then
      case "''${CLAUDE_VARIANT_NAME:-}" in
        glm-claude | gemini-claude)
          unset CLAUDE_CODE_EFFORT_LEVEL
          set -- --effort "$_claude_effort" "$@"
          ;;
        *)
          export CLAUDE_CODE_EFFORT_LEVEL="$_claude_effort"
          ;;
      esac
    fi
    unset _claude_effort
  '';

  sessionMarkerText = ''
    _claude_zellij_marker=""
    _claude_session_args=()
    while [ "$#" -gt 0 ]; do
      case "$1" in
        --zellij-marker)
          if [ "$#" -ge 2 ]; then
            _claude_zellij_marker="$2"
            shift 2
          else
            shift
          fi
          ;;
        *)
          _claude_session_args+=("$1")
          shift
          ;;
      esac
    done
    set -- "''${_claude_session_args[@]}"
    unset _claude_session_args

    _claude_session_manage=0
    if [ -n "''${ZELLIJ:-}" ]; then
      _claude_session_manage=1
      _claude_session_first=""
      for _claude_session_arg in "$@"; do
        case "$_claude_session_arg" in
          -p | --print | -c | --continue | -r | --resume | --session-id | --session-id=* | --fork-session | -h | --help | -v | --version)
            _claude_session_manage=0
            ;;
          -*) ;;
          *)
            [ -n "$_claude_session_first" ] || _claude_session_first="$_claude_session_arg"
            ;;
        esac
      done
      case "$_claude_session_first" in
        auth | mcp | mcp-server | doctor | update | upgrade | setup-token | install | agents | plugin | plugins)
          _claude_session_manage=0
          ;;
      esac
      unset _claude_session_first
    fi
    unset _claude_session_arg

    if [ "$_claude_session_manage" -eq 1 ] && [ -z "$_claude_zellij_marker" ]; then
      exec "$0" --zellij-marker "$(${lib.getExe' pkgs.util-linux "uuidgen"})" "$@"
    fi
  '';

  sessionLaunchText = ''
    _claude_session_run() {
      if [ -z "''${ZELLIJ:-}" ]; then
        exec "$@"
      fi
      if [ "''${_claude_session_manage:-0}" -ne 1 ] || [ -z "''${_claude_zellij_marker:-}" ]; then
        local unmanaged_status=0
        "$@" || unmanaged_status=$?
        exit "$unmanaged_status"
      fi

      local bin="$1"
      shift
      local marker_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/claude-zellij/markers"
      local config_dir="''${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
      local marker_file=""
      local session_id=""
      local session_found=0
      local session_file=""
      local status=0
      local flags=()

      ${lib.getExe' pkgs.findutils "find"} "$marker_dir" -type f -mtime +45 -delete 2>/dev/null || true
      marker_file="$marker_dir/$_claude_zellij_marker"
      export CLAUDE_ZELLIJ_MARKER="$_claude_zellij_marker"
      if [ -s "$marker_file" ]; then
        session_id=$(cat "$marker_file" 2>/dev/null || true)
      fi
      if [ -n "$session_id" ]; then
        for session_file in "$config_dir"/projects/*/"$session_id.jsonl"; do
          if [ -f "$session_file" ]; then
            session_found=1
            break
          fi
        done
      fi
      if [ "$session_found" -eq 1 ]; then
        flags=(--resume "$session_id")
      else
        flags=()
      fi

      "$bin" "''${flags[@]}" "$@" || status=$?
      exit "$status"
    }
  '';

  commonParserText = launch.tuiParserText + effortParserText + sandboxParserText + sessionLaunchText;

  pluginFlagsParserText =
    let
      armBody = p: ''
        ${lib.optionalString (p ? plugin) ''
          _claude_plugin_flags+=("${p.plugin}=${if p.enable then "true" else "false"}")
        ''}
        ${lib.optionalString (
          p ? marketplace
        ) "_claude_plugin_marketplaces+=('${builtins.toJSON p.marketplace}')"}
        ${lib.concatMapStringsSep "\n" (
          k: "_claude_plugin_env+=(${lib.escapeShellArg "${k}=${p.env.${k}}"})"
        ) (lib.attrNames (p.env or { }))}
        ${lib.concatMapStringsSep "\n" (c: "_claude_plugin_mcp+=(${lib.escapeShellArg c})") (
          p.mcpConfigs or [ ]
        )}
        ${lib.optionalString (p ? gatedTools) "_claude_plugin_ungated+=(${lib.escapeShellArg p.flag})"}
      '';
      levelArm = p: ''
        ${p.flag}=*)
          case "''${1#*=}" in
            ${lib.concatStringsSep " | " p.levels}) ;;
            *)
              printf '%s: unknown level "%s" for ${p.flag} (expected one of: %s)\n' \
                "''${0##*/}" "''${1#*=}" ${lib.escapeShellArg (lib.concatStringsSep " " p.levels)} >&2
              exit 2
              ;;
          esac
          ${armBody p}
          _claude_plugin_env+=("${p.levelEnv}=''${1#*=}")
          shift
          ;;
      '';
      caseArms = lib.concatMapStringsSep "\n" (
        p:
        ''
          ${p.flag})
            ${armBody p}
            shift
            ;;
        ''
        + lib.optionalString (p ? levelEnv) (levelArm p)
      ) flagPlugins;
    in
    lib.optionalString localPluginHasSecurityGate (mkBoolFlagParser {
      inherit (localPluginSecurityFlag) flag;
      resultVar = "_claude_local_plugin_security";
    })
    + ''
      _claude_plugin_flags=()
      _claude_plugin_marketplaces=()
      _claude_plugin_env=()
      _claude_plugin_mcp=()
      _claude_plugin_ungated=()
      _claude_flag_rest=()
      while [ "$#" -gt 0 ]; do
        case "$1" in
          --)
            _claude_flag_rest+=("$@")
            break
            ;;
      ${caseArms}
          *)
            _claude_flag_rest+=("$1")
            shift
            ;;
        esac
      done
      set -- "''${_claude_flag_rest[@]}"
      unset _claude_flag_rest
    '';

  pluginSettingsArgText = ''
    _claude_extra_args=()
    if [ "$_claude_no_tui" -eq 1 ]; then
      _claude_plugin_env+=("CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN=1" "CLAUDE_CODE_NO_FLICKER=0")
    fi
    unset _claude_no_tui
    if [ "''${#_claude_plugin_flags[@]}" -gt 0 ] || [ "''${#_claude_plugin_env[@]}" -gt 0 ]; then
      _claude_settings_file="''${CLAUDE_CONFIG_DIR:-$HOME/.claude}/settings.json"
      if [ ! -s "$_claude_settings_file" ]; then
        _claude_settings_file=/dev/null
      fi
      _claude_settings_overlay=$(${lib.getExe pkgs.jq} -cn \
        --slurpfile base "$_claude_settings_file" \
        --argjson pluginCount "''${#_claude_plugin_flags[@]}" \
        --argjson marketplaceCount "''${#_claude_plugin_marketplaces[@]}" \
        -f ${../claude-settings-overlay.jq} --args \
        "''${_claude_plugin_flags[@]}" \
        "''${_claude_plugin_marketplaces[@]}" \
        "''${_claude_plugin_env[@]}")
      _claude_extra_args+=(--settings "$_claude_settings_overlay")
      unset _claude_settings_overlay _claude_settings_file
    fi
    for _claude_pc in "''${_claude_plugin_mcp[@]}"; do
      _claude_extra_args+=(--mcp-config "$_claude_pc")
    done
    ${lib.concatMapStrings (p: ''
      if [[ " ''${_claude_plugin_ungated[*]} " != *" ${p.flag} "* ]]; then
        _claude_extra_args+=(${lib.escapeShellArg "--disallowedTools=${lib.concatStringsSep "," p.gatedTools}"})
      fi
    '') gatedFlagPlugins}
    unset _claude_plugin_flags _claude_plugin_marketplaces _claude_plugin_env _claude_plugin_mcp _claude_pc
    unset _claude_plugin_ungated
  ''
  + lib.optionalString localPluginHasSecurityGate ''
    if [ "$_claude_local_plugin_security" -eq 0 ]; then
      _claude_extra_args+=(${lib.escapeShellArg "--disallowedTools=${lib.concatStringsSep "," cfg.localPlugin.securityDenyTools}"})
      _claude_extra_args+=(--append-system-prompt "$(< ${obsidianContextPath})")
    fi
    unset _claude_local_plugin_security
  ''
  + lib.optionalString (!localPluginHasSecurityGate) ''
    _claude_extra_args+=(--append-system-prompt "$(< ${obsidianContextPath})")
  '';

  mkKeyAuth =
    {
      name,
      authVar,
      keyFile ? "",
    }:
    ''
      unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN
      key="$(${lib.getExe' pkgs.libsecret "secret-tool"} lookup type api-key id ${name} 2>/dev/null || true)"
      if [ -z "$key" ]; then
        key="$(${lib.getExe' pkgs.libsecret "secret-tool"} lookup service claude variant ${name} 2>/dev/null || true)"
      fi
      ${lib.optionalString (keyFile != "") ''
        key_file="$HOME/${keyFile}"
        if [ -z "$key" ] && [ -f "$key_file" ]; then
          key="$(cat "$key_file")"
        fi
        unset key_file
      ''}
      if [ -z "$key" ]; then
        printf '${name}: keyring item unavailable; unlock the keyring or run secret set api-key ${name}\n' >&2
        exit 1
      fi

      export ${authVar}="$key"
      unset key
    '';

  customProviderAutoModeText =
    model:
    ''
      export CLAUDE_CODE_AUTO_MODE_SERVER="0"
    ''
    + lib.optionalString (model != null) ''
      export CLAUDE_CODE_AUTO_MODE_MODEL="${model}"
    '';

  mkTail =
    {
      nixos ? true,
      github ? true,
      search ? false,
      workMcp ? false,
      fixedMcp ? null,
    }:
    ''
      ${commonParserText}
      ${lib.optionalString workMcp (mcp.agenticMcpParserText + mcp.gitlabMcpParserText)}
      ${pluginFlagsParserText}
      ${mcp.browserMcpParserText}
      ${lib.optionalString nixos mcp.nixosMcpParserText}
      ${lib.optionalString github mcp.githubMcpParserText}
      ${lib.optionalString search mcp.deepseekSearchParserText}
      ${lib.getExe hooks.healClaudeState} || true
      ${pluginSettingsArgText}
      ${mcp.browserMcpArgText}
      ${lib.optionalString nixos mcp.nixosMcpArgText}
      ${lib.optionalString github mcp.githubMcpArgText}
      ${lib.optionalString search mcp.deepseekSearchArgText}
      ${lib.optionalString (fixedMcp != null) ''
        _claude_extra_args+=(--mcp-config ${lib.escapeShellArg fixedMcp})
      ''}
      ${
        if workMcp then
          ''
            if [ "$_claude_agentic_mcps" -eq 1 ]; then
              if [ "$_claude_gitlab_mcp" -eq 1 ]; then
                _claude_session_run ${claudeBin} --mcp-config ${lib.escapeShellArg mcp.workMcpConfigPath} "''${_claude_extra_args[@]}" "$@"
              else
                _claude_session_run ${claudeBin} --mcp-config ${lib.escapeShellArg mcp.workMcpConfigPath} \
                  --disallowedTools "mcp__${mcp.workMcpServerName}__gitlab_*" "''${_claude_extra_args[@]}" "$@"
              fi
            else
              _claude_session_run ${claudeBin} "''${_claude_extra_args[@]}" "$@"
            fi
          ''
        else
          ''
            _claude_session_run ${claudeBin} "''${_claude_extra_args[@]}" "$@"
          ''
      }
    '';

  workWrapperTail = mkTail { };

  workPathGuardText = lib.optionalString (cfg.pathGuard.pattern != "") ''
    case "$PWD" in
      ${cfg.pathGuard.pattern})
        ${
          if cfg.pathGuard.exclude != "" then
            ''
              case "$PWD" in
                ${cfg.pathGuard.exclude}) ;;
                *)
                  printf 'personal-claude: cwd looks like a guarded path (%s). Launch anyway? [y/N] ' "$PWD" >&2
                  read -r _claude_work_confirm </dev/tty || _claude_work_confirm=""
                  case "$_claude_work_confirm" in
                    y | Y | yes | YES) ;;
                    *)
                      printf 'personal-claude: aborted.\n' >&2
                      exit 1
                      ;;
                  esac
                  unset _claude_work_confirm
                  ;;
              esac
            ''
          else
            ''
              printf 'personal-claude: cwd looks like a guarded path (%s). Launch anyway? [y/N] ' "$PWD" >&2
              read -r _claude_work_confirm </dev/tty || _claude_work_confirm=""
              case "$_claude_work_confirm" in
                y | Y | yes | YES) ;;
                *)
                  printf 'personal-claude: aborted.\n' >&2
                  exit 1
                  ;;
              esac
              unset _claude_work_confirm
            ''
        }
        ;;
    esac
  '';

  codexClaude = import ../../../../../private/work/assistant.nix {
    inherit
      pkgs
      lib
      config
      sessionMarkerText
      workWrapperTail
      workRuntimeEnv
      cliproxy
      ;
    inherit (hooks) claudeStatusLine claudeIpGuard;
  };

  geminiGateway = cliproxy.mkGateway {
    name = "gemini-claude";
    description = "Claude Code local Antigravity gateway";
    port = 18318;
    stateDirName = "gemini-claude-proxy";
    stateHome = config.xdg.stateHome;
    ipGuard = hooks.claudeIpGuard;
    enableManagement = true;
    extraServiceConfig = {
      RuntimeDirectory = "gemini-claude-usage";
      RuntimeDirectoryMode = "0700";
      RuntimeDirectoryPreserve = "yes";
    };
    settings = {
      config-version = 8;
      server = {
        host = "127.0.0.1";
        port = 18318;
        commercial-mode = true;
      };
      oauth = {
        auth-dir = "${config.xdg.stateHome}/gemini-claude-proxy/auth";
        providers.antigravity = {
          sensitive-words-replace = {
            "Claude Code" = "the assistant";
            "Anthropic" = "the vendor";
            "Claude Agent SDK" = "the agent SDK";
          };
          sensitive-patterns-replace = [
            {
              pattern = "(?m)^x-anthropic-billing-header:[^\\n]*\\n?";
              replacement = "";
            }
            {
              pattern = "(?m)^IMPORTANT: Assist with authorized security testing[^\\n]*\\n?";
              replacement = "";
            }
            {
              pattern = "(?m)^\\s*-\\s+Text inside <pasted_content> tags[^\\n]*\\n?";
              replacement = "";
            }
          ];
        };
      };
      management = {
        allow-remote = false;
        disable-control-panel = true;
      };
      multimedia.disable-image-generation = "passthrough";
    };
  };

  geminiQuota = pkgs.writeShellApplication {
    name = "gemini-claude-refresh-usage";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.jq
    ];
    text = ''
      umask 077
      cd "$XDG_RUNTIME_DIR/gemini-claude-usage"
      rm -f request
      tmp_line=$(mktemp .usage.XXXXXXXX)
      tmp_detail=$(mktemp .detail.XXXXXXXX)
      tmp_raw=$(mktemp .raw.XXXXXXXX)
      trap 'rm -f "$tmp_line" "$tmp_detail" "$tmp_raw"' EXIT

      fetch_raw() {
        [[ -s ${lib.escapeShellArg geminiGateway.managementKeyPath} ]] || return 1
        local mgmt_key auth_files auth_index payload
        mgmt_key=$(< ${lib.escapeShellArg geminiGateway.managementKeyPath})
        auth_files=$(printf 'Authorization: Bearer %s\n' "$mgmt_key" |
          curl -qfsS --noproxy '*' --max-time 5 --header @- \
            ${lib.escapeShellArg "${geminiGateway.url}/v0/management/auth-files"}) || return 1
        auth_index=$(jq -er '
          (if type == "array" then . else (.files // .credentials // []) end)
          | map(select((.disabled // false) != true))
          | (map(select((.provider // .type // "") | test("antigravity"; "i"))) + .)
          | .[0]
          | (.auth_index // .authIndex // .id // empty)
          | select(type == "string" and length > 0)
        ' <<< "$auth_files") || return 1
        payload=$(jq -cn --arg idx "$auth_index" '{ auth_index: $idx }')
        printf 'Authorization: Bearer %s\n' "$mgmt_key" |
          curl -qfsS --noproxy '*' --max-time 10 --header @- \
            -H 'Content-Type: application/json' -d "$payload" \
            ${lib.escapeShellArg "${geminiGateway.url}/v0/management/quota/fetch"}
      }

      if raw=$(fetch_raw); then
        printf '%s\n' "$raw" > "$tmp_raw"
        mv -fT "$tmp_raw" raw.json
        tmp_raw=$(mktemp .raw.XXXXXXXX)

        if ! jq -er '
          def short_group:
            if test("gemini.*pro|gemini.*neon|gemini.*carbon"; "i") then "GemPro"
            elif test("gemini.*flash|gemini.*hydrogen"; "i") then "GemFlash"
            elif test("gemini"; "i") then "Gem"
            elif test("claude"; "i") then "Claude"
            else . end;
          def short_win:
            if test("5h|five"; "i") then "5h"
            elif test("7d|week"; "i") then "7d"
            elif test("day|24h|daily"; "i") then "1d"
            else . end;
          def fmt_reset:
            if type == "number" then strflocaltime("%a %H:%M")
            elif type == "string" and length > 0 then
              (sub("\\.[0-9]+Z$"; "Z") | try (fromdateiso8601 | strflocaltime("%a %H:%M")) catch .)
            else "" end;
          def used_pct:
            if (.used_percent // .usedPercent) | type == "number" then ((.used_percent // .usedPercent) | round)
            elif (.remaining_fraction // .remainingFraction) | type == "number" then (((1 - (.remaining_fraction // .remainingFraction)) * 100) | round)
            elif (.remaining_percent // .remainingPercent) | type == "number" then ((100 - (.remaining_percent // .remainingPercent)) | round)
            elif ((.reset_time // .resetTime // "") | tostring | length) > 0 then 100
            else null end;
          (.quota // .data // .) as $root
          | ($root.groups // []) as $groups
          | if ($groups | length) > 0 then
              [ $groups[]
                | ((.display_name // .displayName // .label // .name // "") | short_group) as $g
                | [ (.buckets // [])[]
                    | used_pct as $u
                    | select($u != null)
                    | ((.window // .display_name // .displayName // .label // "") | short_win) as $w
                    | ((.reset_time // .resetTime // "") | fmt_reset) as $r
                    | (if ($w | length) > 0 then "\($w) " else "" end)
                      + "\($u)%"
                      + (if ($r | length) > 0 and ($w == "5h" or $w == "") then " (\($r))" else "" end)
                  ]
                | select(length > 0)
                | (if ($g | length) > 0 then "\($g): " else "" end) + join(" ")
              ] | select(length > 0) | join(" | ")
            elif (($root.summary // []) | length) > 0 then
              [ $root.summary[]
                | select((.label // .name // "") != "" and (.value // "") != "")
                | "\(.label // .name) \(.value)"
              ] | select(length > 0) | join(" | ")
            else empty end
        ' <<< "$raw" > "$tmp_line"; then
          printf '%s\n' 'Antigravity quota unavailable' > "$tmp_line"
        fi

        if ! jq -er '
          def fmt_reset:
            if type == "number" then strflocaltime("%a %H:%M")
            elif type == "string" and length > 0 then
              (sub("\\.[0-9]+Z$"; "Z") | try (fromdateiso8601 | strflocaltime("%a %H:%M")) catch .)
            else "" end;
          def used_pct:
            if (.used_percent // .usedPercent) | type == "number" then ((.used_percent // .usedPercent) | round)
            elif (.remaining_fraction // .remainingFraction) | type == "number" then (((1 - (.remaining_fraction // .remainingFraction)) * 100) | round)
            elif (.remaining_percent // .remainingPercent) | type == "number" then ((100 - (.remaining_percent // .remainingPercent)) | round)
            elif ((.reset_time // .resetTime // "") | tostring | length) > 0 then 100
            else null end;
          (.quota // .data // .) as $root
          | [
              (if ($root.subscription | type) == "object" then
                ($root.subscription.tier // $root.subscription.plan // $root.subscription.displayName // $root.subscription.display_name // empty)
                | select(length > 0) | "Plan: \(.)"
               else empty end),
              (($root.groups // [])[]
                | (.display_name // .displayName // .label // .name // "Quota") as $g
                | (.buckets // []) as $b
                | select(($b | length) > 0)
                | "\($g):",
                  ($b[]
                    | used_pct as $u
                    | select($u != null)
                    | (.window // .display_name // .displayName // .label // "window") as $w
                    | ((.reset_time // .resetTime // "") | fmt_reset) as $r
                    | "  \($w): \($u)% used (\(100 - $u)% left)" + (if ($r | length) > 0 then "  resets \($r)" else "" end)
                  )),
              (if (($root.groups // []) | length) == 0 then
                (($root.summary // [])[]
                  | select((.label // .name // "") != "" and (.value // "") != "")
                  | "\(.label // .name): \(.value)")
               else empty end)
            ] | select(length > 0) | join("\n")
        ' <<< "$raw" > "$tmp_detail"; then
          cp "$tmp_line" "$tmp_detail"
        fi
      else
        printf '%s\n' 'Antigravity quota unavailable' > "$tmp_line"
        printf '%s\n' 'Antigravity quota unavailable. Check journalctl --user -u gemini-claude-proxy.service -n 20.' > "$tmp_detail"
      fi

      mv -fT "$tmp_line" usage
      mv -fT "$tmp_detail" usage-detail
    '';
  };

  geminiStatusLine = pkgs.writeShellApplication {
    name = "gemini-claude-statusline";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
    ];
    text = ''
      input=$(cat)
      base=$(jq 'del(.rate_limits) | .model.display_name = (.model.id // .model.display_name)' <<< "$input" |
        CLAUDE_STATUSLINE_NO_CC_COST=1 ${lib.getExe hooks.claudeStatusLine})
      tokens=$(jq -r '
        .context_window.current_usage | objects
        | (.cache_read_input_tokens // 0) as $cached
        | ((.input_tokens // 0) + (.cache_creation_input_tokens // 0) + $cached) as $total
        | select($total > 0)
        | "cached \($cached)/\($total) (\(100 * $cached / $total | floor)%) | out \(.output_tokens // 0)"
      ' <<< "$input")
      quota_dir="$XDG_RUNTIME_DIR/gemini-claude-usage"
      stamp=$(stat -c %Y "$quota_dir/usage" 2>/dev/null || echo 0)
      if (( $(date +%s) - stamp >= 120 )); then
        touch "$quota_dir/request" 2>/dev/null || true
      fi
      if [[ -s "$quota_dir/usage" ]]; then
        quota_text=$(cat "$quota_dir/usage" 2>/dev/null || echo 'Antigravity quota unavailable')
      else
        quota_text="Antigravity quota updating"
      fi
      printf '%s%s | %s\n' "$base" "''${tokens:+ | $tokens}" "$quota_text"
    '';
  };

  geminiClaudeUnits = {
    services = {
      gemini-claude-proxy = lib.recursiveUpdate geminiGateway.service {
        Unit.Wants = [ "gemini-claude-usage.path" ];
      };
      gemini-claude-usage = {
        Unit.Description = "Read Antigravity subscription usage";
        Service = lib.mkMerge [
          hardening.user
          {
            Type = "oneshot";
            ExecStart = lib.getExe geminiQuota;
            RuntimeDirectory = "gemini-claude-usage";
            RuntimeDirectoryMode = "0700";
            RuntimeDirectoryPreserve = "yes";
            BindReadOnlyPaths = [ "-${geminiGateway.managementKeyPath}" ];
            RestrictAddressFamilies = [
              "AF_INET"
              "AF_INET6"
            ];
          }
        ];
      };
    };
    paths.gemini-claude-usage = {
      Unit = {
        Description = "Refresh Antigravity quota on demand";
        PartOf = [ "gemini-claude-proxy.service" ];
      };
      Path.PathExists = "%t/gemini-claude-usage/request";
    };
  };

  geminiClaude = pkgs.writeShellApplication {
    name = "gemini-claude";
    runtimeEnv.CLAUDE_VARIANT_REALM = "personal";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.curl
    ];
    text = ''
      export CLAUDE_CONFIG_DIR=${lib.escapeShellArg (variantConfigDir "gemini-claude")}
      case "''${1:-}" in
        --help|-h)
          printf '%s\n' 'gemini-claude --login [--no-browser]   Sign in with the Google account that has AI Pro' \
                         'gemini-claude --usage [--raw]          Show Antigravity quota and reset times' \
                         'gemini-claude --models                 List models advertised by the Antigravity gateway' \
                         '--balanced   Gemini Neon main, Hydrogen helpers/subagents (default)' \
                         '--deep       Gemini Carbon main, Neon helpers/subagents' \
                         '--fast       Gemini Hydrogen for everything' \
                         '--opus       Opus main, Gemini Neon subagents and helpers (low quota)' \
                         '--sonnet     Sonnet main, Gemini Neon subagents and helpers (low quota)' \
                         '--mix        Alias for --opus' \
                         '--effort LEVEL   Initial effort level (low, medium, high, xhigh, max; default: high)' \
                         'GEMINI_CLAUDE_MODEL   Pin an exact model advertised by the account' \
                         'GEMINI_CLAUDE_CONTEXT_WINDOW   Context window override in tokens (default: minimum advertised)' \
                         'Per-role overrides: GEMINI_CLAUDE_SONNET_MODEL, GEMINI_CLAUDE_SMALL_MODEL, GEMINI_CLAUDE_SUBAGENT_MODEL'
          exec ${lib.getExe' pkgs.claude-code "claude"} --help ;;
        --version|-v) exec ${lib.getExe' pkgs.claude-code "claude"} --version ;;
      esac
      case "''${1:-}" in
        --login)
          shift
          ${lib.getExe hooks.claudeIpGuard}
          ${lib.getExe geminiGateway.prepare}
          cd ${lib.escapeShellArg geminiGateway.stateDir}
          exec ${geminiGateway.proxyBin} -config ${lib.escapeShellArg geminiGateway.configPath} --antigravity-login "$@" ;;
        --usage)
          shift
          ${lib.getExe hooks.claudeIpGuard}
          ${config.systemd.user.systemctlPath} --user start gemini-claude-proxy.service
          ${config.systemd.user.systemctlPath} --user start gemini-claude-usage.service
          if [[ "''${1:-}" == --raw || "''${1:-}" == --json ]]; then
            cat "$XDG_RUNTIME_DIR/gemini-claude-usage/raw.json"
          elif [[ -s "$XDG_RUNTIME_DIR/gemini-claude-usage/usage-detail" ]]; then
            cat "$XDG_RUNTIME_DIR/gemini-claude-usage/usage-detail"
          else
            cat "$XDG_RUNTIME_DIR/gemini-claude-usage/usage"
          fi
          exit ;;
        --models)
          ${lib.getExe hooks.claudeIpGuard}
          if [[ ! -s ${lib.escapeShellArg "${geminiGateway.stateDir}/client-key"} ]]; then
            ${lib.getExe geminiGateway.prepare}
          fi
          ${config.systemd.user.systemctlPath} --user start gemini-claude-proxy.service
          key=$(< ${lib.escapeShellArg "${geminiGateway.stateDir}/client-key"})
          printf 'Authorization: Bearer %s\n' "$key" |
            curl -qfsS --noproxy '*' --header @- --retry-connrefused --retry 5 --retry-delay 1 \
              --max-time 2 --retry-max-time 8 "${geminiGateway.url}/v1/models?client_version=${pkgs.claude-code.version}" |
            jq -r '.models[] | "\(.slug)\tctx=\(.max_context_window // .context_window // "?")"'
          exit ;;
      esac
      ${sessionMarkerText}
      ${lib.getExe hooks.claudeIpGuard}
      _gemini_select=""
      _gemini_rest=()
      while [ "$#" -gt 0 ]; do
        case "$1" in
          --)
            _gemini_rest+=("$@")
            break
            ;;
          --balanced | --deep | --fast | --opus | --sonnet | --mix)
            _gemini_select="''${1#--}"
            shift
            ;;
          *)
            _gemini_rest+=("$1")
            shift
            ;;
        esac
      done
      set -- "''${_gemini_rest[@]}"
      unset _gemini_rest
      shopt -s nullglob
      credentials=(${lib.escapeShellArg geminiGateway.authDir}/antigravity*.json)
      if [[ ''${#credentials[@]} == 0 ]]; then
        echo 'Sign in first with gemini-claude --login.' >&2
        exit 1
      fi
      if [[ ! -s ${lib.escapeShellArg "${geminiGateway.stateDir}/client-key"} || ! -s ${lib.escapeShellArg geminiGateway.managementKeyPath} ]]; then
        ${lib.getExe geminiGateway.prepare}
      fi
      ${config.systemd.user.systemctlPath} --user start gemini-claude-proxy.service
      touch "$XDG_RUNTIME_DIR/gemini-claude-usage/request" 2>/dev/null || true
      unset ANTHROPIC_API_KEY CLAUDE_CODE_OAUTH_TOKEN
      export ANTHROPIC_BASE_URL=${lib.escapeShellArg geminiGateway.url}
      ANTHROPIC_AUTH_TOKEN=$(< ${lib.escapeShellArg "${geminiGateway.stateDir}/client-key"})
      export ANTHROPIC_AUTH_TOKEN
      if ! models=$(printf 'Authorization: Bearer %s\n' "$ANTHROPIC_AUTH_TOKEN" |
        curl -qfs --noproxy '*' --header @- --retry-connrefused --retry 5 --retry-delay 1 \
          --max-time 2 --retry-max-time 8 "$ANTHROPIC_BASE_URL/v1/models?client_version=${pkgs.claude-code.version}"); then
        echo 'Could not load the model list from the Antigravity gateway. Check journalctl --user -u gemini-claude-proxy.service -n 20.' >&2
        exit 1
      fi
      pick() {
        jq -r --arg p "$1" '[.models[].slug | select(test($p; "i"))] | .[0] // empty' <<< "$models"
      }
      claude_opus=$(pick 'claude.*opus')
      claude_sonnet=$(pick 'claude.*sonnet')
      gemini_neon=$(pick 'gemini.*neon')
      gemini_carbon=$(pick 'gemini.*carbon')
      gemini_hydrogen=$(pick 'gemini.*hydrogen')
      gemini_aux="$gemini_neon"
      if [[ -z "$gemini_aux" ]]; then gemini_aux=$gemini_hydrogen; fi

      mode="''${_gemini_select:-balanced}"
      main=""
      aux=""
      opus=""
      sonnet=""
      case "$mode" in
        balanced)
          main=$gemini_neon
          if [[ -z "$main" ]]; then main=$gemini_carbon; fi
          if [[ -z "$main" ]]; then main=$gemini_hydrogen; fi
          opus=$gemini_carbon
          if [[ -z "$opus" ]]; then opus=$main; fi
          sonnet=$main
          aux=$gemini_hydrogen
          if [[ -z "$aux" ]]; then aux=$main; fi
          ;;
        deep)
          main=$gemini_carbon
          opus=$main
          sonnet=$gemini_neon
          aux=$gemini_aux
          ;;
        fast)
          main=$gemini_hydrogen
          opus=$gemini_neon
          sonnet=$main
          aux=$main
          ;;
        opus | mix)
          main=$claude_opus
          if [[ -z "$main" ]]; then main=$claude_sonnet; fi
          opus=$main
          sonnet=$gemini_neon
          aux=$gemini_aux
          ;;
        sonnet)
          main=$claude_sonnet
          opus=$claude_opus
          sonnet=$main
          aux=$gemini_aux
          ;;
      esac
      if [[ -n "''${GEMINI_CLAUDE_MODEL:-}" ]]; then
        main=$(jq -r --arg m "$GEMINI_CLAUDE_MODEL" '[.models[].slug | select(. == $m or test($m; "i"))] | .[0] // empty' <<< "$models")
        if [[ -z "$main" ]]; then
          printf 'gemini-claude: no model matches %s\navailable: %s\n' "$GEMINI_CLAUDE_MODEL" "$(jq -r '[.models[].slug] | join(", ")' <<< "$models")" >&2
          exit 1
        fi
        opus=$main
        sonnet=$main
        aux=$main
      fi
      if [[ -z "$main" ]]; then
        printf 'gemini-claude: %s is not available for this account\n' "$mode" >&2
        printf 'available: %s\n' "$(jq -r '[.models[].slug] | join(", ")' <<< "$models")" >&2
        exit 1
      fi
      if [[ -z "$opus" ]]; then opus=$main; fi
      if [[ -z "$sonnet" ]]; then sonnet=$main; fi
      if [[ -z "$aux" ]]; then aux=$main; fi
      if [[ -n "''${GEMINI_CLAUDE_SONNET_MODEL:-}" ]]; then sonnet=$GEMINI_CLAUDE_SONNET_MODEL; fi
      small="''${GEMINI_CLAUDE_SMALL_MODEL:-$aux}"
      subagent="''${GEMINI_CLAUDE_SUBAGENT_MODEL:-$aux}"

      full_caps='effort,xhigh_effort,max_effort,thinking,adaptive_thinking,interleaved_thinking'
      context="''${GEMINI_CLAUDE_CONTEXT_WINDOW:-}"
      if [[ -z "$context" ]]; then
        context=$(jq -er --arg main "$main" --arg aux "$aux" --arg small "$small" --arg subagent "$subagent" --arg opus "$opus" --arg sonnet "$sonnet" '
          .models | INDEX(.slug) as $models
          | [$main, $aux, $small, $subagent, $opus, $sonnet] | unique | map(
              . as $id | ($models[$id] // error("gemini-claude: gateway does not advertise \($id)"))
              | (.max_context_window // .context_window)
              | if type == "number" and . > 0 then . else error("gemini-claude: missing context window for \($id)") end
            ) | min
        ' <<< "$models")
      fi
      export ANTHROPIC_MODEL="$main"
      export ANTHROPIC_DEFAULT_OPUS_MODEL="$opus"
      export ANTHROPIC_DEFAULT_OPUS_MODEL_SUPPORTED_CAPABILITIES="$full_caps"
      export ANTHROPIC_DEFAULT_SONNET_MODEL="$sonnet"
      export ANTHROPIC_DEFAULT_SONNET_MODEL_SUPPORTED_CAPABILITIES="$full_caps"
      export ANTHROPIC_DEFAULT_FABLE_MODEL="$main"
      export ANTHROPIC_DEFAULT_FABLE_MODEL_SUPPORTED_CAPABILITIES="$full_caps"
      export ANTHROPIC_DEFAULT_HAIKU_MODEL="$small"
      export ANTHROPIC_DEFAULT_HAIKU_MODEL_SUPPORTED_CAPABILITIES="$full_caps"
      export ANTHROPIC_CUSTOM_MODEL_OPTION="$main"
      export ANTHROPIC_CUSTOM_MODEL_OPTION_SUPPORTED_CAPABILITIES="$full_caps"
      export ANTHROPIC_SMALL_FAST_MODEL="$small"
      export CLAUDE_CODE_SUBAGENT_MODEL="$subagent"
      export CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1
      export CLAUDE_CODE_WORKFLOW_SUBAGENT_MODEL="$subagent"
      export CLAUDE_CODE_EFFORT_DEFAULT="high"
      export CLAUDE_CODE_SUBAGENT_EFFORT="$CLAUDE_CODE_EFFORT_DEFAULT"
      export CLAUDE_CODE_FORK_SUBAGENT=0
      export CLAUDE_CODE_AUTO_MODE_SERVER=0 CLAUDE_CODE_AUTO_MODE_MODEL="$small"
      export CLAUDE_CODE_MAX_CONTEXT_TOKENS="$context"
      export CLAUDE_CODE_AUTO_COMPACT_WINDOW="$context"
      export CLAUDE_VARIANT_NAME=gemini-claude
      ${mkTail { }}
    '';
  };

  mkSimpleWrapper =
    {
      name,
      runtimeEnv ? { },
      runtimeInputs ? [ ],
      ipGuard ? false,
      keyAuth ? null,
      preLaunch ? "",
      exports ? "",
      tail ? workWrapperTail,
    }:
    pkgs.writeShellApplication {
      inherit name runtimeEnv;
      runtimeInputs = [ pkgs.coreutils ] ++ runtimeInputs;
      text = ''
        ${sessionMarkerText}
        ${lib.optionalString ipGuard (lib.getExe hooks.claudeIpGuard)}
        ${lib.optionalString (keyAuth != null) (mkKeyAuth keyAuth)}
        ${preLaunch}
        export CLAUDE_VARIANT_NAME=${lib.escapeShellArg name}
        export CLAUDE_CONFIG_DIR=${lib.escapeShellArg (variantConfigDir name)}
        ${exports}
        ${tail}
      '';
    };

  glmClaude = mkSimpleWrapper {
    name = "glm-claude";
    runtimeEnv = workRuntimeEnv;
    keyAuth = {
      name = "glm-claude";
      authVar = "ANTHROPIC_AUTH_TOKEN";
    };
    exports = ''
      export ANTHROPIC_BASE_URL="https://api.z.ai/api/anthropic"
      export ANTHROPIC_MODEL="glm-5.4[1m]"
      export ANTHROPIC_DEFAULT_OPUS_MODEL="glm-5.4[1m]"
      export ANTHROPIC_DEFAULT_SONNET_MODEL="glm-5.4[1m]"
      export ANTHROPIC_DEFAULT_OPUS_MODEL_SUPPORTED_CAPABILITIES="effort,xhigh_effort,max_effort,thinking,adaptive_thinking,interleaved_thinking"
      export ANTHROPIC_DEFAULT_SONNET_MODEL_SUPPORTED_CAPABILITIES="$ANTHROPIC_DEFAULT_OPUS_MODEL_SUPPORTED_CAPABILITIES"
      export ANTHROPIC_DEFAULT_HAIKU_MODEL="glm-5.3-flash[1m]"
      export CLAUDE_CODE_SUBAGENT_MODEL="glm-5.3-flash[1m]"
      export CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1
      ${customProviderAutoModeText "glm-5.3-flash[1m]"}
      export CLAUDE_CODE_EFFORT_DEFAULT="high"
      export CLAUDE_CODE_AUTO_COMPACT_WINDOW="1000000"
      export CLAUDE_CODE_MAX_CONTEXT_TOKENS="1000000"
    '';
  };

  deepseekClaude = mkSimpleWrapper {
    name = "deepseek-claude";
    runtimeEnv = workRuntimeEnv;
    keyAuth = {
      name = "deepseek-claude";
      authVar = "ANTHROPIC_API_KEY";
    };
    exports = ''
      export ANTHROPIC_BASE_URL="https://api.deepseek.com/anthropic"
      export ANTHROPIC_MODEL="deepseek-chat"
      export ANTHROPIC_DEFAULT_OPUS_MODEL="deepseek-chat"
      export ANTHROPIC_DEFAULT_SONNET_MODEL="deepseek-chat"
      export ANTHROPIC_DEFAULT_HAIKU_MODEL="deepseek-chat"
      export ANTHROPIC_SMALL_FAST_MODEL="deepseek-chat"
      export CLAUDE_CODE_SUBAGENT_MODEL="deepseek-chat"
      ${customProviderAutoModeText "deepseek-chat"}
      export CLAUDE_CODE_AUTO_COMPACT_WINDOW="1000000"
      export CLAUDE_CODE_MAX_CONTEXT_TOKENS="1048576"
    '';
    tail = mkTail { search = true; };
  };

  orcaClaude = mkSimpleWrapper {
    name = "orca-claude";
    runtimeEnv = workRuntimeEnv;
    keyAuth = {
      name = "orca-claude";
      authVar = "ANTHROPIC_AUTH_TOKEN";
    };
    exports = ''
      export ANTHROPIC_BASE_URL=${lib.escapeShellArg cfg.orcaBaseUrl}
      export ANTHROPIC_MODEL="${orcaModel}"
      export ANTHROPIC_DEFAULT_OPUS_MODEL="$ANTHROPIC_MODEL"
      export ANTHROPIC_DEFAULT_SONNET_MODEL="$ANTHROPIC_MODEL"
      export ANTHROPIC_DEFAULT_HAIKU_MODEL="$ANTHROPIC_MODEL"
      export ANTHROPIC_DEFAULT_FABLE_MODEL="$ANTHROPIC_MODEL"
      export ANTHROPIC_SMALL_FAST_MODEL="$ANTHROPIC_MODEL"
      export CLAUDE_CODE_SUBAGENT_MODEL="$ANTHROPIC_MODEL"
      ${customProviderAutoModeText orcaModel}
      export CLAUDE_CODE_AUTO_COMPACT_WINDOW="1000000"
      export CLAUDE_CODE_MAX_CONTEXT_TOKENS="1048576"
    '';
  };

  kimiClaude = mkSimpleWrapper {
    name = "kimi-claude";
    runtimeEnv = workRuntimeEnv;
    keyAuth = {
      name = "kimi-claude";
      authVar = "ANTHROPIC_AUTH_TOKEN";
    };
    exports = ''
      export ANTHROPIC_BASE_URL="https://api.moonshot.ai/anthropic"
      export ANTHROPIC_MODEL="kimi-k3.1-pro"
      export ANTHROPIC_DEFAULT_OPUS_MODEL="kimi-k3.1-pro"
      export ANTHROPIC_DEFAULT_SONNET_MODEL="kimi-k3.1-pro"
      export ANTHROPIC_DEFAULT_HAIKU_MODEL="kimi-k3.1-pro"
      export ANTHROPIC_DEFAULT_FABLE_MODEL="kimi-k3.1-pro-highspeed"
      export ANTHROPIC_SMALL_FAST_MODEL="kimi-k3.1-pro"
      export CLAUDE_CODE_SUBAGENT_MODEL="kimi-k3.1-pro"
      ${customProviderAutoModeText "kimi-k3.1-pro"}
      export CLAUDE_CODE_AUTO_COMPACT_WINDOW="1000000"
      export CLAUDE_CODE_MAX_CONTEXT_TOKENS="1048576"
      export API_TIMEOUT_MS="3000000"
    '';
  };

  personalDeepseekClaude = mkSimpleWrapper {
    name = "personal-deepseek-claude";
    runtimeEnv.CLAUDE_VARIANT_REALM = "personal";
    keyAuth = {
      name = "personal-deepseek-claude";
      keyFile = "personal-deepseek";
      authVar = "ANTHROPIC_API_KEY";
    };
    exports = ''
      export ANTHROPIC_BASE_URL="https://api.deepseek.com/anthropic"
      export ANTHROPIC_MODEL="deepseek-chat"
      export ANTHROPIC_DEFAULT_OPUS_MODEL="deepseek-chat"
      export ANTHROPIC_DEFAULT_SONNET_MODEL="deepseek-chat"
      export ANTHROPIC_DEFAULT_HAIKU_MODEL="deepseek-chat"
      export ANTHROPIC_SMALL_FAST_MODEL="deepseek-chat"
      export CLAUDE_CODE_SUBAGENT_MODEL="deepseek-chat"
      ${customProviderAutoModeText "deepseek-chat"}
      export CLAUDE_CODE_AUTO_COMPACT_WINDOW="1000000"
      export CLAUDE_CODE_MAX_CONTEXT_TOKENS="1048576"
    '';
    tail = mkTail {
      search = true;
    };
  };

  personalClaude = mkSimpleWrapper {
    name = "personal-claude";
    runtimeEnv.CLAUDE_VARIANT_REALM = "personal";
    runtimeInputs = [ pkgs.tzdata ];
    ipGuard = true;
    preLaunch = workPathGuardText;
    exports = ''
      export CLAUDE_CODE_SUBAGENT_MODEL="sonnet"
      export TZ="Europe/Berlin"
      export TZDIR="${pkgs.tzdata}/share/zoneinfo"
    '';
    tail = mkTail {
      workMcp = cfg.workMcpUrl != "";
    };
  };

  gapClaude = mkSimpleWrapper {
    name = "gap-claude";
    keyAuth = {
      name = "gap-claude";
      authVar = "ANTHROPIC_API_KEY";
    };
    exports = ''
      export ANTHROPIC_BASE_URL="https://api.gapgpt.app/"
      ${customProviderAutoModeText null}
    '';
  };

  claudeWork = mkSimpleWrapper {
    name = "work-claude";
    runtimeEnv = workRuntimeEnv;
    runtimeInputs = [ pkgs.tzdata ];
    ipGuard = true;
    exports = ''
      export CLAUDE_CODE_SUBAGENT_MODEL="sonnet"
      export TZ="Europe/London"
      export TZDIR="${pkgs.tzdata}/share/zoneinfo"
      export CLAUDE_CODE_EFFORT_DEFAULT="${workEffortLevel}"
    '';
  };

  localClaude = mkSimpleWrapper {
    name = "local-claude";
    runtimeInputs = [
      pkgs.claude-code
      pkgs.nodejs
    ];
    exports = ''
      export ANTHROPIC_BASE_URL="${localAnthropicBaseUrl}"
      export ANTHROPIC_AUTH_TOKEN="${localProxyKey}"
      export ANTHROPIC_MODEL="${localModel}"
      export ANTHROPIC_SMALL_FAST_MODEL="${localModelFast}"
      ${customProviderAutoModeText localModelFast}
    '';
    tail = mkTail { fixedMcp = mcp.localMcpConfigPath; };
  };

  workSettings = {
    permissions = {
      allow = [
        "Bash(go:*)"
        "Bash(git pull:*)"
        "Bash(git checkout:*)"
        "Bash(jq:*)"
        "Bash(yq:*)"
        "Bash(rg:*)"
        "Bash(grep:*)"
        "Bash(find:*)"
        "Bash(xxd:*)"
        "WebFetch"
      ]
      ++ cfg.workExtraAllowPermissions
      ++ (localPluginPermissions.allow or [ ]);
      deny = [
        "Bash(kubectl:*)"
        "Bash(k *)"
      ];
      defaultMode = "auto";
    };
    extraKnownMarketplaces = localPluginMarketplace // astGrepMarketplace;
    enabledPlugins = { } // localPluginEnabled // astGrepPlugin;
    theme = "dark";
    outputStyle = "concise";
    skipAutoPermissionPrompt = true;
    hooks = hooks.claudeIpGuardHooks // hooks.localPluginSkillUsageHooks;
  };

  mkSettings =
    {
      pluginSlot,
      cavemanKey,
      pushAllowed,
      base,
    }:
    let
      plugins = cfg.plugins.default // cfg.plugins.${pluginSlot};
      cavemanMode = cfg.cavemanMode.${cavemanKey};
      caveman = cfg.enableCaveman && cavemanMode != null;
      marketplaces = lib.optionalAttrs caveman cavemanMarketplace;
      env = {
        CLAUDE_CODE_DISABLE_ALTERNATE_SCREEN = if cfg.alternateScreen then "0" else "1";
        CLAUDE_CODE_SHELL = lib.getExe pkgs.bash;
      }
      // lib.optionalAttrs cfg.alternateScreen {
        CLAUDE_CODE_NO_FLICKER = "1";
      }
      // lib.optionalAttrs caveman {
        CLAUDE_CAVEMAN = "1";
        CAVEMAN_DEFAULT_MODE = cavemanMode;
      };
    in
    {
      statusLine = {
        type = "command";
        command = lib.getExe hooks.claudeStatusLine;
      };
      attribution = false;
    }
    // lib.optionalAttrs (cfg.skillListingBudgetFraction != null) {
      inherit (cfg) skillListingBudgetFraction;
    }
    // base
    // lib.optionalAttrs (cfg.skillOverrides != { }) {
      inherit (cfg) skillOverrides;
    }
    // lib.optionalAttrs (plugins != { } || base ? enabledPlugins || caveman) {
      enabledPlugins = (base.enabledPlugins or { }) // lib.optionalAttrs caveman cavemanPlugin // plugins;
    }
    // lib.optionalAttrs (marketplaces != { }) {
      extraKnownMarketplaces = (base.extraKnownMarketplaces or { }) // marketplaces;
    }
    // lib.optionalAttrs (env != { }) {
      env = (base.env or { }) // env;
    }
    // {
      hooks = lib.zipAttrsWith (_: lib.concatLists) [
        hooks.zellijAttentionHooks
        hooks.zellijMarkerHooks
        hooks.ntfyHooks
        hooks.agentStatusHooks
        hooks.processWaitGuardHooks
        (base.hooks or { })
      ];
      permissions = (base.permissions or { }) // {
        deny = (base.permissions.deny or [ ]) ++ lib.optional (!pushAllowed) "Bash(git push:*)";
      };
      sandbox = {
        denyRead = sandboxSecretDenyPaths;
        denyWrite = sandboxSecretDenyPaths;
      }
      // (base.sandbox or { });
    };

  mkContext =
    {
      isPersonal,
      pushAllowed,
      isLocal ? false,
      delegates ? false,
    }:
    lib.concatStringsSep "\n" (
      [ cfg.context.base ]
      ++ lib.optional (
        config.custom.work.enable && !isPersonal && cfg.context.workSplit != ""
      ) cfg.context.workSplit
      ++ lib.optional (!pushAllowed) cfg.context.noPush
      ++ lib.optional isLocal cfg.context.local
      ++ lib.optional delegates cfg.context.delegation
    );

  allVariantSpecs = [
    {
      tag = "gap";
      name = "gap-claude";
      desc = "gapgpt cloud";
      enabled = cfg.enable;
      inPicker = true;
      bin = gapClaude;
      pluginSlot = "gap";
      cavemanKey = "gap";
      isPersonal = false;
      pushAllowed = false;
      shareGroup = null;
      mcpCompletion = false;
      extraPackages = [ ];
      baseSettings = {
        theme = "dark";
        extraKnownMarketplaces = astGrepMarketplace;
        enabledPlugins = astGrepPlugin;
      };
    }
    {
      tag = "glm";
      name = "glm-claude";
      desc = "GLM via z.ai";
      enabled = cfg.enable && cfg.enableGlm;
      inPicker = true;
      bin = glmClaude;
      pluginSlot = "work";
      cavemanKey = "glm";
      isPersonal = false;
      pushAllowed = false;
      delegates = true;
      shareGroup = "work";
      mcpCompletion = false;
      extraPackages = [ usage.glmUsage ];
      baseSettings = workSettings // {
        env.ENABLE_TOOL_SEARCH = "false";
        hooks = hooks.localPluginSkillUsageHooks;
        statusLine = {
          type = "command";
          command = lib.getExe usage.glmStatusLine;
        };
      };
    }
    {
      tag = "deepseek";
      name = "deepseek-claude";
      desc = "DeepSeek, native Anthropic API";
      enabled = cfg.enable && cfg.enableDeepseek;
      inPicker = true;
      bin = deepseekClaude;
      pluginSlot = "work";
      cavemanKey = "deepseek";
      isPersonal = false;
      pushAllowed = false;
      shareGroup = "work";
      mcpCompletion = true;
      extraPackages = [ usage.deepseekUsage ];
      baseSettings = {
        theme = "dark";
        env.CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
        extraKnownMarketplaces = localPluginMarketplace // astGrepMarketplace;
        enabledPlugins = localPluginEnabled // astGrepPlugin;
        permissions = localPluginPermissions;
        statusLine = {
          type = "command";
          command = lib.getExe usage.deepseekStatusLine;
        };
      };
    }
    {
      tag = "orca";
      name = "orca-claude";
      desc = "Orca Cyber Flash via LiteLLM";
      enabled = cfg.enable && cfg.enableOrca;
      inPicker = true;
      bin = orcaClaude;
      pluginSlot = "orca";
      cavemanKey = "orca";
      isPersonal = false;
      pushAllowed = false;
      shareGroup = "work";
      mcpCompletion = false;
      extraPackages = [ ];
      baseSettings = {
        theme = "dark";
        availableModels = [ orcaModel ];
        env.CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
        extraKnownMarketplaces = localPluginMarketplace // astGrepMarketplace;
        enabledPlugins = localPluginEnabled // astGrepPlugin;
        permissions = localPluginPermissions;
      };
    }
    {
      tag = "kimi";
      name = "kimi-claude";
      desc = "Kimi, native Anthropic API";
      enabled = cfg.enable && cfg.enableKimi;
      inPicker = true;
      bin = kimiClaude;
      pluginSlot = "work";
      cavemanKey = "kimi";
      isPersonal = false;
      pushAllowed = false;
      shareGroup = "work";
      mcpCompletion = false;
      extraPackages = [ usage.kimiUsage ];
      baseSettings = {
        theme = "dark";
        env.CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
        extraKnownMarketplaces = localPluginMarketplace // astGrepMarketplace;
        enabledPlugins = localPluginEnabled // astGrepPlugin;
        permissions = localPluginPermissions;
        statusLine = {
          type = "command";
          command = lib.getExe usage.kimiStatusLine;
        };
      };
    }
    {
      tag = "personal-deepseek";
      name = "personal-deepseek-claude";
      desc = "DeepSeek, personal key";
      enabled = cfg.enable && cfg.enablePersonalDeepseek;
      inPicker = true;
      bin = personalDeepseekClaude;
      pluginSlot = "personalDeepseek";
      cavemanKey = "personalDeepseek";
      isPersonal = true;
      pushAllowed = true;
      shareGroup = "personal";
      mcpCompletion = true;
      extraPackages = [ usage.deepseekUsage ];
      baseSettings = {
        theme = "dark";
        env.CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
        extraKnownMarketplaces = astGrepMarketplace;
        enabledPlugins = astGrepPlugin;
        statusLine = {
          type = "command";
          command = lib.getExe usage.deepseekStatusLine;
        };
      };
    }
    {
      tag = "work";
      name = "work-claude";
      desc = "Work, xhigh";
      enabled = cfg.enable && cfg.enableWork;
      inPicker = true;
      bin = claudeWork;
      pluginSlot = "work";
      cavemanKey = "work";
      isPersonal = false;
      pushAllowed = false;
      shareGroup = "work";
      mcpCompletion = false;
      extraPackages = [ ];
      baseSettings = workSettings;
    }
    {
      tag = "codex";
      name = "codex-claude";
      desc = "Codex subscription";
      enabled = codexEnabled;
      inPicker = true;
      bin = codexClaude.launcher;
      pluginSlot = "work";
      cavemanKey = "codex";
      isPersonal = false;
      pushAllowed = false;
      delegates = true;
      shareGroup = "work";
      mcpCompletion = false;
      extraPackages = [ ];
      baseSettings = workSettings // codexClaude.claudeSettings;
    }
    {
      tag = "gemini";
      name = "gemini-claude";
      desc = "Google AI Pro via Antigravity";
      enabled = cfg.enable && cfg.enableGeminiClaude;
      inPicker = true;
      bin = geminiClaude;
      pluginSlot = "personal";
      cavemanKey = "gemini";
      isPersonal = true;
      pushAllowed = false;
      delegates = true;
      shareGroup = "personal";
      mcpCompletion = false;
      extraPackages = [ ];
      baseSettings = {
        theme = "dark";
        env.CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
        extraKnownMarketplaces = astGrepMarketplace;
        enabledPlugins = astGrepPlugin;
        hooks = hooks.claudeIpGuardHooks;
        statusLine = {
          type = "command";
          command = lib.getExe geminiStatusLine;
        };
      };
    }
    {
      tag = "personal";
      name = "personal-claude";
      desc = "Anthropic direct, IP-guarded";
      enabled = cfg.enable && cfg.enablePersonal;
      inPicker = true;
      bin = personalClaude;
      pluginSlot = "personal";
      cavemanKey = "personal";
      isPersonal = true;
      pushAllowed = true;
      shareGroup = "personal";
      mcpCompletion = cfg.workMcpUrl != "";
      extraPackages = [ ];
      baseSettings = {
        theme = "dark";
        extraKnownMarketplaces = localPluginMarketplace // astGrepMarketplace;
        enabledPlugins = localPluginEnabled // astGrepPlugin;
        permissions = localPluginPermissions;
        hooks = hooks.claudeIpGuardHooks // hooks.localPluginSkillUsageHooks;
      };
    }
    {
      tag = "local";
      name = "local-claude";
      desc = "local LiteLLM proxy";
      enabled = cfg.enable && cfg.enableLocal;
      inPicker = false;
      bin = localClaude;
      pluginSlot = "local";
      cavemanKey = "local";
      isPersonal = false;
      pushAllowed = false;
      isLocal = true;
      shareGroup = null;
      mcpCompletion = false;
      extraPackages = [ ];
      baseSettings = {
        autoCompactEnabled = true;
        env = {
          CLAUDE_CODE_AUTO_COMPACT_WINDOW = "131072";
          CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
        };
        permissions = {
          allow = [
            "Bash(*)"
            "mcp__exa"
          ];
          deny = [
            "WebFetch"
            "WebSearch"
          ];
          defaultMode = "auto";
        };
        extraKnownMarketplaces = astGrepMarketplace;
        enabledPlugins = astGrepPlugin;
        theme = "dark";
      };
    }
  ];

  enabledVariants = lib.filter (v: v.enabled) allVariantSpecs;
  pickerVariants = lib.filter (v: v.inPicker) enabledVariants;
  pickerTags = map (v: v.tag) pickerVariants;

  pickerCases = lib.concatStringsSep "\n" (
    map (
      v:
      "          ${v.tag}) printf 'launching %s (%s)\\n' \"${v.name}\" \"${v.desc}\"; exec ${lib.getExe' v.bin v.name} \"$@\" ;;"
    ) pickerVariants
  );

  claudePicker = pkgs.writeShellApplication {
    name = "claude";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
            _tags=( ${lib.concatStringsSep " " pickerTags} )
            if [ "''${#_tags[@]}" -eq 0 ]; then
              printf 'claude: no variants enabled. Keep custom.claudeCode.enable (gap) or set enableGlm/enableWork.\n' >&2
              exit 1
            fi
            PS3="Which claude? "
            select _pick in "''${_tags[@]}" quit; do
              case "$_pick" in
      ${pickerCases}
                quit)
                  exit 0
                  ;;
                *)
                  printf 'invalid choice: %s\n' "$REPLY" >&2
                  ;;
              esac
            done
    '';
  };

  claudeZellijResurrect = pkgs.writeShellApplication {
    name = "claude-zellij-resurrect";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      _claude_picker=${lib.escapeShellArg (lib.getExe claudePicker)}
      _claude_variant_launcher() {
        case "$1" in
      ${lib.concatStringsSep "\n" (
        map (
          v: "        ${v.name}) printf '%s' ${lib.escapeShellArg (lib.getExe' v.bin v.name)} ;;"
        ) enabledVariants
      )}
        esac
      }
      ${builtins.readFile ../claude-zellij-resurrect.sh}
    '';
  };

  mkVariantFiles =
    v:
    let
      relDir = ".config/${v.name}";
    in
    {
      "${relDir}/settings.json".text = builtins.toJSON (mkSettings {
        inherit (v) pluginSlot cavemanKey pushAllowed;
        base = v.baseSettings;
      });
      "${relDir}/CLAUDE.md".text = mkContext {
        inherit (v) isPersonal pushAllowed;
        isLocal = v.isLocal or false;
        delegates = v.delegates or false;
      };
    };

  conversationShareNames = [
    "projects"
    "history.jsonl"
  ];

  mkConversationShareFiles =
    sharedDir: variantRelDir:
    lib.listToAttrs (
      map (name: {
        name = "${variantRelDir}/${name}";
        value.source = config.lib.file.mkOutOfStoreSymlink "${sharedDir}/${name}";
      }) conversationShareNames
    );

  mkConversationShareMigration =
    sharedDir: variantDirs:
    let
      mkdir = lib.getExe' pkgs.coreutils "mkdir";
      ls = lib.getExe' pkgs.coreutils "ls";
      mv = lib.getExe' pkgs.coreutils "mv";
      cp = lib.getExe' pkgs.coreutils "cp";
      rm = lib.getExe' pkgs.coreutils "rm";
      cat = lib.getExe' pkgs.coreutils "cat";
    in
    ''
      _cc_shared=${lib.escapeShellArg sharedDir}
      ${mkdir} -p "$_cc_shared/projects"
      [ -f "$_cc_shared/history.jsonl" ] || : > "$_cc_shared/history.jsonl"
      for _cc_v in ${lib.escapeShellArgs variantDirs}; do
        [ -d "$_cc_v" ] || continue
        if [ -d "$_cc_v/projects" ] && [ ! -L "$_cc_v/projects" ]; then
          if [ -z "$(${ls} -A "$_cc_shared/projects" 2>/dev/null)" ]; then
            if ${mv} -T -- "$_cc_v/projects" "$_cc_shared/projects"; then
              :
            else
              printf 'claude conversation migration: mv %s/projects failed; leaving it in place\n' "$_cc_v" >&2
            fi
          elif ${cp} -an -- "$_cc_v/projects/." "$_cc_shared/projects/"; then
            ${rm} -rf -- "$_cc_v/projects"
          else
            printf 'claude conversation migration: failed to merge %s/projects; leaving it in place\n' "$_cc_v" >&2
          fi
        fi
        if [ -f "$_cc_v/history.jsonl" ] && [ ! -L "$_cc_v/history.jsonl" ]; then
          if ${cat} -- "$_cc_v/history.jsonl" >> "$_cc_shared/history.jsonl"; then
            ${rm} -f -- "$_cc_v/history.jsonl"
          else
            printf 'claude conversation migration: failed to merge %s/history.jsonl; leaving it in place\n' "$_cc_v" >&2
          fi
        fi
      done
      unset _cc_shared _cc_v
    '';

  commonCompVariants = map (v: v.name) (
    lib.filter (v: !v.mcpCompletion && v.name != "gemini-claude") enabledVariants
  );
  mcpCompVariants = map (v: v.name) (lib.filter (v: v.mcpCompletion) enabledVariants) ++ [ "claude" ];
in
{
  inherit
    cavemanLevels
    commonFlagsZshArgs
    enabledVariants
    codexClaude
    geminiGateway
    geminiClaudeUnits
    claudePicker
    claudeZellijResurrect
    variantConfigDir
    mkVariantFiles
    mkConversationShareFiles
    mkConversationShareMigration
    commonCompVariants
    mcpCompVariants
    ;
}
