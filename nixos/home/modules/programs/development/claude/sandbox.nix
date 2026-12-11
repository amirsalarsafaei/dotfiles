{
  config,
  lib,
  pkgs,
  extraDenyPaths ? [ ],
}:
let
  cfg = config.custom.claudeCode;
  homeDir = config.home.homeDirectory;

  portalBusProxyPolicy = {
    talk = [ "org.freedesktop.Notifications" ];
    call = [
      "org.freedesktop.portal.Desktop=org.freedesktop.portal.OpenURI.*@/org/freedesktop/portal/desktop"
      "org.freedesktop.portal.Desktop=org.freedesktop.DBus.Introspectable.Introspect@/org/freedesktop/portal/desktop"
    ];
    broadcast = [
      "org.freedesktop.portal.Desktop=org.freedesktop.portal.Request.Response@/org/freedesktop/portal/desktop/request/*"
    ];
  };

  sandboxSecretDenyPaths = [
    "${homeDir}/.ssh"
    "${homeDir}/.gnupg/private-keys-v1.d"
    "${homeDir}/.gnupg/openpgp-revocs.d"
    "${homeDir}/.gnupg/secring.gpg"
    "${homeDir}/.aws"
    "${homeDir}/.kube"
    "${homeDir}/.docker"
    "${homeDir}/.netrc"
    "${homeDir}/.git-credentials"
    "${homeDir}/.password-store"
    "${homeDir}/.config/gh"
    "${homeDir}/.config/glab-cli"
    "${homeDir}/.config/gcloud"
    "${homeDir}/.config/sops"
    "${homeDir}/.config/age"
    "${homeDir}/.local/share/keyrings"
    "${homeDir}/.local/share/gcalcli"
    "${homeDir}/.cache/agenda-os"
    "${homeDir}/.mozilla"
    "${homeDir}/.pki"
    "${homeDir}/.config/chromium"
    "${homeDir}/.config/google-chrome"
    "${homeDir}/.config/BraveSoftware"
    "${homeDir}/.config/rclone"
    "${homeDir}/.cargo/credentials.toml"
    "${homeDir}/.pypirc"
    "${homeDir}/zshsecret"
    "${homeDir}/personal-deepseek"
  ]
  ++ extraDenyPaths;

  claudeSandbox = pkgs.writeShellApplication {
    name = "claude-sandbox";
    runtimeInputs = [
      pkgs.bubblewrap
      pkgs.coreutils
      pkgs.gnused
    ];
    text = ''
      export SANDBOX_NAME="claude-sandbox"
      export SANDBOX_TARGET="${lib.getExe' pkgs.claude-code "claude"}"
      export SANDBOX_OFF="''${CLAUDE_SANDBOX_OFF:-0}"
      export SANDBOX_NET="''${CLAUDE_SANDBOX_NET:-0}"
      export SANDBOX_FS="''${CLAUDE_SANDBOX_FS:-0}"
      export SANDBOX_DENY=${lib.escapeShellArg (lib.concatStringsSep "\n" cfg.sandbox.denyPaths)}
      export SANDBOX_ALLOW=${lib.escapeShellArg (lib.concatStringsSep "\n" cfg.sandbox.allowPaths)}
      export SANDBOX_ENV_FILES=${lib.escapeShellArg (lib.concatStringsSep "\n" cfg.sandbox.envFiles)}
      export SANDBOX_ENV_KEEP=${lib.escapeShellArg (lib.concatStringsSep "\n" cfg.sandbox.envPassthrough)}
      export SANDBOX_BUS_DIR=${lib.escapeShellArg config.custom.sessionBusProxy.claude.directory}
      export SANDBOX_BUS_UNIT="dbus-proxy-claude.service"
      export SANDBOX_SYSTEMCTL=${lib.escapeShellArg config.systemd.user.systemctlPath}
      export SANDBOX_CONFIG_DIR="''${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
      export SANDBOX_EXTRA_ENV=$'CLAUDE_VARIANT_NAME\nCLAUDE_ZELLIJ_MARKER'
      export SANDBOX_CONTEXT_FILE="''${CLAUDE_CONFIG_DIR:-$HOME/.claude}/CLAUDE.md"
      export SANDBOX_CONTEXT_BASE=${pkgs.writeText "claude-context-sandbox.md" cfg.context.sandbox}
      export SANDBOX_CONTEXT_NET=${pkgs.writeText "claude-context-sandbox-net.md" cfg.context.sandboxNet}
      export SANDBOX_CONTEXT_FS=${pkgs.writeText "claude-context-sandbox-fs.md" cfg.context.sandboxFs}
      ${builtins.readFile ../agent-sandbox.sh}
    '';
  };
in
{
  inherit
    portalBusProxyPolicy
    sandboxSecretDenyPaths
    claudeSandbox
    ;
}
