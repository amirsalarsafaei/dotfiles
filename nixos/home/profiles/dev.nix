{
  config,
  inputs,
  lib,
  ...
}:
let
  samberGoSkills = [
    "golang-benchmark"
    "golang-cli"
    "golang-code-style"
    "golang-concurrency"
    "golang-context"
    "golang-continuous-integration"
    "golang-data-structures"
    "golang-database"
    "golang-dependency-injection"
    "golang-dependency-management"
    "golang-design-patterns"
    "golang-documentation"
    "golang-error-handling"
    "golang-gopls"
    "golang-grpc"
    "golang-how-to"
    "golang-lint"
    "golang-modernize"
    "golang-naming"
    "golang-observability"
    "golang-performance"
    "golang-pkg-go-dev"
    "golang-popular-libraries"
    "golang-project-layout"
    "golang-refactoring"
    "golang-safety"
    "golang-samber-slog"
    "golang-security"
    "golang-spf13-cobra"
    "golang-spf13-viper"
    "golang-stay-updated"
    "golang-stretchr-testify"
    "golang-structs-interfaces"
    "golang-testing"
    "golang-troubleshooting"
  ];
in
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
    claudeCode = {
      enable = lib.mkDefault true;
      enablePersonal = lib.mkDefault (config.custom.claudeCode.enable && config.custom.personal.enable);
      enablePersonalDeepseek = lib.mkDefault (
        config.custom.claudeCode.enable && config.custom.personal.enable
      );
      enableCaveman = lib.mkDefault config.custom.claudeCode.enable;
      planner.enable = lib.mkDefault config.custom.claudeCode.enable;
      plugins.personal."clangd-lsp@claude-plugins-official" = true;
      skillOverrides = lib.genAttrs samberGoSkills (_: "name-only") // {
        nix-environment = "on";
        golang-how-to = "on";
      };
    };
    ntfy.enable = lib.mkDefault config.custom.personal.enable;

    agentSkills = {
      enable = lib.mkDefault true;
      localPath = inputs.self + "/skills";
      sources = {
        samber-go = {
          input = "samber-go-skills";
          subdir = "skills";
        };
      };
      skills = [
        "nix-environment"
        "navi-cheats"
      ]
      ++ samberGoSkills;
      targets.agents.enable = true;
    };
  };
}
