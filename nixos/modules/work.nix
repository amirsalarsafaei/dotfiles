{
  lib,
  config,
  ...
}:
let
  syncPolicy = builtins.toJSON { SyncTypesListDisabled = [ "extensions" ]; };
  netbird = config.services.netbird.clients.default;
in
lib.mkIf config.isWork {
  nix.settings.trusted-users = lib.mkForce [ "root" ];

  assertions = [
    {
      assertion = config.nix.settings.trusted-users == [ "root" ];
      message = "The work laptop must trust only root in the Nix daemon.";
    }
  ];

  services.netbird.enable = true;
  services.netbird.clients.default.ui.enable = false;

  systemd.services.netbird = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
  };

  environment.etc = {
    "chromium/policies/managed/cloaq.json".text = builtins.toJSON {
      ExtensionInstallForcelist = [
        "fcalilbnpkfikdppppppchmkdipibalb"
        "eiadekoaikejlgdbkbdfeijglgfdalml"
      ];
    };
    "opt/chrome/policies/managed/work-sync.json".text = syncPolicy;
    "chromium/policies/managed/work-sync.json".text = syncPolicy;
  };

  home-manager.users.amirsalar =
    {
      config,
      lib,
      ...
    }:
    {
      imports = [
        ../private/work/codex.nix
        ../private/work/editor.nix
        ../private/work/network.nix
      ];

      home = {
        sessionPath = [ "${config.home.homeDirectory}/divar/devar/bin" ];
        sessionVariables.DEVAR_FLAVOR = "lab";
      };

      xdg.autostart = lib.mkIf netbird.ui.enable {
        enable = true;
        entries = [ "${netbird.wrapper}/share/applications/netbird.desktop" ];
      };

      custom = {
        claudeCode = {
          enablePersonalDeepseek = true;
          planner.enable = true;
          sandbox.enable = true;
        };
        personal.enable = false;
        work.enable = true;
        ntfy = {
          enable = true;
          enableClaudeHook = false;
        };

        agentSkills.targets.glm-claude = {
          enable = true;
          dest = "${config.home.homeDirectory}/.config/glm-claude/skills";
          structure = "symlink-tree";
        };
      };
    };
}
