{
  lib,
  config,
  ...
}:
let
  syncPolicy = builtins.toJSON { SyncTypesListDisabled = [ "extensions" ]; };
  primaryUser = config.custom.user.name;
in
{
  imports = [
    ../private/work/system.nix
  ];

  config = lib.mkIf config.custom.host.isWork {
    nix.settings.trusted-users = lib.mkForce [ "root" ];

    assertions = [
      {
        assertion = config.nix.settings.trusted-users == [ "root" ];
        message = "The work laptop must trust only root in the Nix daemon.";
      }
    ];

    services.netbird = {
      enable = true;
      clients.default.ui.enable = false;
    };

    systemd.services.netbird = {
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
    };

    environment.etc = {
      "opt/chrome/policies/managed/work-sync.json".text = syncPolicy;
      "chromium/policies/managed/work-sync.json".text = syncPolicy;
    };

    home-manager.users.${primaryUser} = {
      imports = [
        ../private/work/home.nix
        ../private/work/codex.nix
        ../private/work/editor.nix
        ../private/work/network.nix
      ];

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
      };
    };
  };
}
