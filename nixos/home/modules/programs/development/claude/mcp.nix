{
  config,
  lib,
  pkgs,
  launch,
}:
let
  cfg = config.custom.claudeCode;
  inherit (launch) mkBoolFlagParser;

  workMcpConfigRel = ".config/work-claude/mcp-servers.json";
  workMcpConfigPath = "${config.home.homeDirectory}/${workMcpConfigRel}";
  workMcpServerName = "agentic-development-mcps";
  workMcpServers = {
    mcpServers = lib.optionalAttrs (cfg.workMcpUrl != "") {
      "${workMcpServerName}" = {
        type = "http";
        url = cfg.workMcpUrl;
      };
    };
  };

  browserMcps = import ../browser-mcp.nix {
    inherit pkgs lib;
    inherit (config.home) homeDirectory;
  };
  browserMcpFile = browser: ".config/claude-browser-mcp/${browser.name}.json";

  nixosMcpConfigRel = ".config/claude-nixos-mcp/nixos.json";
  nixosMcpConfigPath = "${config.home.homeDirectory}/${nixosMcpConfigRel}";
  nixosMcpServers = {
    mcpServers.nixos = {
      command = lib.getExe' pkgs.mcp-nixos "mcp-nixos";
    };
  };

  githubMcpConfigRel = ".config/claude-github-mcp/github.json";
  githubMcpConfigPath = "${config.home.homeDirectory}/${githubMcpConfigRel}";
  githubMcpServers = {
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

  deepseekSearchMcp = pkgs.writeShellApplication {
    name = "deepseek-search-mcp";
    runtimeInputs = [
      pkgs.python3
      pkgs.cacert
    ];
    runtimeEnv.SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
    text = ''
      exec ${lib.getExe' pkgs.python3 "python3"} -I ${../deepseek-search-mcp.py} "$@"
    '';
  };

  deepseekSearchMcpConfigRel = ".config/claude-deepseek-search/deepseek.json";
  deepseekSearchMcpConfigPath = "${config.home.homeDirectory}/${deepseekSearchMcpConfigRel}";
  deepseekSearchMcpServers = {
    mcpServers.deepseek = {
      command = lib.getExe deepseekSearchMcp;
    };
  };

  localMcpConfigRel = ".config/local-claude/mcp-servers.json";
  localMcpConfigPath = "${config.home.homeDirectory}/${localMcpConfigRel}";
  localMcpServers = {
    mcpServers = {
      exa = {
        type = "http";
        url = "https://mcp.exa.ai/mcp";
      };
      godot = {
        command = lib.getExe pkgs.nodejs;
        args = [ "${config.home.homeDirectory}/personal/godot-mcp/build/index.js" ];
      };
    };
  };

  browserMcpParserText =
    "_claude_browser_args=(--no-chrome)\n"
    + lib.concatMapStrings (
      browser:
      mkBoolFlagParser {
        inherit (browser) flag;
        resultVar = "_claude_browser_enabled";
      }
      + ''
        if [ "$_claude_browser_enabled" -eq 1 ]; then
          _claude_browser_args+=(--mcp-config ${lib.escapeShellArg "${config.home.homeDirectory}/${browserMcpFile browser}"})
        fi
      ''
    ) browserMcps;

  browserMcpArgText = ''
    _claude_extra_args+=("''${_claude_browser_args[@]}")
    unset _claude_browser_args _claude_browser_enabled
  '';

  nixosMcpParserText = mkBoolFlagParser {
    flag = "--nixos";
    resultVar = "_claude_nixos";
  };

  nixosMcpArgText = ''
    if [ "$_claude_nixos" -eq 1 ]; then
      _claude_extra_args+=(--mcp-config "${nixosMcpConfigPath}")
    fi
    unset _claude_nixos
  '';

  githubMcpParserText = mkBoolFlagParser {
    flag = "--github-mcp";
    resultVar = "_claude_github_mcp";
  };

  githubMcpArgText = ''
    if [ "$_claude_github_mcp" -eq 1 ]; then
      if ! GITHUB_PERSONAL_ACCESS_TOKEN="$(${lib.getExe pkgs.gh} auth token)"; then
        printf '%s: --github-mcp needs a logged-in gh (run gh auth login)\n' "$CLAUDE_VARIANT_NAME" >&2
        exit 1
      fi
      export GITHUB_PERSONAL_ACCESS_TOKEN
      _claude_extra_args+=(--mcp-config "${githubMcpConfigPath}")
    fi
    unset _claude_github_mcp
  '';

  deepseekSearchParserText = mkBoolFlagParser {
    flag = "--search";
    resultVar = "_claude_deepseek_search";
  };

  deepseekSearchArgText = ''
    if [ "$_claude_deepseek_search" -eq 1 ]; then
      _claude_extra_args+=(--mcp-config "${deepseekSearchMcpConfigPath}")
    fi
    unset _claude_deepseek_search
  '';

  agenticMcpParserText = mkBoolFlagParser {
    flag = "--agentic-mcps";
    resultVar = "_claude_agentic_mcps";
  };

  gitlabMcpParserText = mkBoolFlagParser {
    flag = "--gitlab-mcp";
    resultVar = "_claude_gitlab_mcp";
  };
in
{
  inherit
    workMcpConfigRel
    workMcpConfigPath
    workMcpServerName
    workMcpServers
    browserMcps
    browserMcpFile
    nixosMcpConfigRel
    nixosMcpConfigPath
    nixosMcpServers
    githubMcpConfigRel
    githubMcpConfigPath
    githubMcpServers
    deepseekSearchMcpConfigRel
    deepseekSearchMcpConfigPath
    deepseekSearchMcpServers
    localMcpConfigRel
    localMcpConfigPath
    localMcpServers
    browserMcpParserText
    browserMcpArgText
    nixosMcpParserText
    nixosMcpArgText
    githubMcpParserText
    githubMcpArgText
    deepseekSearchParserText
    deepseekSearchArgText
    agenticMcpParserText
    gitlabMcpParserText
    ;
}
