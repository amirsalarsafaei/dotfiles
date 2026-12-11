{
  lib,
  ...
}:
{
  imports = [
    ./shell.nix
    ./editor.nix
    ../modules/dev-environment.nix
    ../modules/scripts/user.nix
    ../modules/packages/dev-core.nix
    ../modules/programs/development/nixtools.nix
    ../modules/programs/development/antigravity.nix
    ../modules/programs/development/codex.nix
    ../modules/programs/development/claude
    ../modules/programs/development/opencode.nix
    ../modules/programs/development/agent-skills.nix
    ../modules/programs/development/ntfy.nix
  ];

  custom = {
    agentSkills.enable = lib.mkDefault true;
    antigravity.enable = lib.mkDefault true;
    codex.enable = lib.mkDefault true;
    ntfy.enable = lib.mkDefault true;
    claudeCode = {
      enable = lib.mkDefault true;
      enablePersonal = lib.mkDefault true;
      enablePersonalDeepseek = lib.mkDefault true;
      enableCaveman = lib.mkDefault true;
      planner.enable = lib.mkDefault true;
    };
  };
}
