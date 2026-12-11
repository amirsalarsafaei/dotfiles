{
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.custom.ntfy;
  sopsTokenFile = config.sops.secrets.ntfy_token.path or "";

  ntfy = pkgs.writeShellApplication {
    name = "ntfy";
    runtimeInputs = [
      pkgs.curl
      pkgs.coreutils
    ];
    runtimeEnv = {
      NTFY_DEFAULT_SERVER = cfg.server;
      NTFY_DEFAULT_TOPIC = cfg.defaultTopic;
      NTFY_DEFAULT_TOKEN_FILE = sopsTokenFile;
    };
    text = builtins.readFile ./ntfy.sh;
  };

  claudeNtfyHook = pkgs.writeShellApplication {
    name = "ntfy-claude-hook";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.procps
      pkgs.zellij
      ntfy
    ];
    runtimeEnv.CLAUDE_NOTIFY_TOPIC = cfg.claudeTopic;
    text = builtins.readFile ./claude-notify.sh;
  };
in
{
  options.custom.ntfy = {
    enable = lib.mkEnableOption "the `ntfy` CLI and its Claude Code notification hook";

    server = lib.mkOption {
      type = lib.types.str;
      default = "https://ntfy.amirsalarsafaei.com";
      description = "Default ntfy server the `ntfy` CLI publishes to.";
    };

    defaultTopic = lib.mkOption {
      type = lib.types.str;
      default = "terminal";
      description = "Default topic the `ntfy` CLI publishes to when -t/--topic is omitted.";
    };

    claudeTopic = lib.mkOption {
      type = lib.types.str;
      default = "claude";
      description = "Topic the Claude Code Stop hook publishes to.";
    };

    enableClaudeHook = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Notify `claudeTopic` from every Claude variant when a session finishes, fails, or needs permission or an answer.";
    };

    package = lib.mkOption {
      type = lib.types.package;
      internal = true;
      readOnly = true;
      default = ntfy;
      description = "The built `ntfy` CLI derivation, exposed for other modules to reference.";
    };

    claudeHookPackage = lib.mkOption {
      type = lib.types.package;
      internal = true;
      readOnly = true;
      default = claudeNtfyHook;
      description = "The built Claude notification hook derivation.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ ntfy ];
  };
}
