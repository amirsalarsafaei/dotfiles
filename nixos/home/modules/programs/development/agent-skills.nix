{
  config,
  lib,
  inputs,
  ...
}:
let
  cfg = config.custom.agentSkills;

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

  claudeMode = config.custom.claudeCode.defaultSkillMode or null;

  agentLib = import (inputs.agent-skills.outPath + "/lib") {
    inherit lib inputs;
  };

  resolvedSources =
    lib.optionalAttrs (cfg.localPath != null) {
      local = {
        path = cfg.localPath;
        subdir = ".";
        filter.maxDepth = 2;
      };
    }
    // cfg.sources;

  catalog = agentLib.discoverCatalog resolvedSources;

  targetRestrictedSkills = lib.mapAttrs' (
    id: skill:
    lib.nameValuePair id {
      from = skill.source;
      path = skill.relPath;
      agents = cfg.sourceTargets.${skill.source};
    }
  ) (lib.filterAttrs (_: skill: builtins.hasAttr skill.source cfg.sourceTargets) catalog);

  unrestrictedEnableAll =
    if builtins.isBool cfg.enableAll then
      if cfg.enableAll then
        lib.filter (source: !(builtins.hasAttr source cfg.sourceTargets)) (
          builtins.attrNames resolvedSources
        )
      else
        false
    else
      lib.filter (source: !(builtins.hasAttr source cfg.sourceTargets)) cfg.enableAll;

  unrestrictedSkills = lib.filter (id: !(builtins.hasAttr id targetRestrictedSkills)) cfg.skills;

  installedSkillIds =
    let
      allowlist = agentLib.allowlistFor {
        inherit catalog;
        sources = resolvedSources;
        enableAll = unrestrictedEnableAll;
        enable = unrestrictedSkills;
      };
      selection = agentLib.selectSkills {
        inherit catalog allowlist;
        skills = targetRestrictedSkills;
        sources = resolvedSources;
      };
    in
    builtins.attrNames (lib.filterAttrs (_: skill: (skill.agents or null) == null) selection);

  defaultSkillOverrides =
    lib.optionalAttrs (claudeMode != null) (lib.genAttrs installedSkillIds (_: claudeMode))
    // lib.genAttrs (lib.filter (id: lib.elem id installedSkillIds) samberGoSkills) (_: "name-only")
    // lib.optionalAttrs (lib.elem "nix-environment" installedSkillIds) { nix-environment = "on"; }
    // lib.optionalAttrs (lib.elem "golang-how-to" installedSkillIds) { golang-how-to = "on"; };
in
{
  imports = [
    inputs.agent-skills.homeManagerModules.default
  ];

  options.custom.agentSkills = {
    enable = lib.mkEnableOption ''
      Declarative Agent Skills via agent-skills-nix.

      Installs the selected skills under $HOME/.agents/skills so the `skill`
      tool can load them on demand. Nothing is pushed into the agent context
      automatically; only IDs listed in `custom.agentSkills.skills` (or whole
      sources via `enableAll`) are surfaced to the catalog.

      Add skill repositories as flake inputs (e.g. `samber-go-skills`,
      `anthropic-skills`, …), declare them under `custom.agentSkills.sources`,
      then opt them in via `custom.agentSkills.skills` or `enableAll`.
      Personal skills live in `home/skills/` (source name `local`).
    '';

    localPath = lib.mkOption {
      type = with lib.types; nullOr path;
      default = inputs.self + "/skills";
      example = lib.literalExpression "inputs.self + \"/skills\"";
      description = ''
        Path to a directory containing personal SKILL.md directories. When
        non-null, it is registered as the `local` source with
        `idPrefix = "local"` and recursion depth 2.

        Set this from the consumer (typically `inputs.self + "/skills"`)
        so the path is anchored in the flake root rather than via brittle
        relative `../..` traversal from this module's location.
      '';
    };

    sources = lib.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
      default = {
        samber-go = {
          input = "samber-go-skills";
          subdir = "skills";
        };
      };
      example = lib.literalExpression ''
        {
          anthropic = {
            input = "anthropic-skills";
            subdir = "skills";
            idPrefix = "anthropic";
          };
        }
      '';
      description = ''
        Additional skill sources merged on top of the optional `local`
        source (see `localPath`). Each source must set either `input`
        (flake input name) or `path` (Nix path). Use `idPrefix` to
        namespace IDs.
      '';
    };

    skills = lib.mkOption {
      type = with lib.types; listOf str;
      default = [
        "nix-environment"
        "navi-cheats"
      ]
      ++ samberGoSkills;
      example = [
        "local/my-skill"
        "samber-go/golang-stretchr-testify"
      ];
      description = ''
        Explicit allowlist of skill IDs to enable from the discovered
        catalog. Discovery is opt-in per skill unless the source is listed
        in `enableAll`.
      '';
    };

    enableAll = lib.mkOption {
      type = with lib.types; either bool (listOf str);
      default = false;
      example = [ "samber-go" ];
      description = ''
        Enable every skill from all sources (true) or from a specific list
        of source names. Useful for skill packs you want wholesale.
      '';
    };

    sourceTargets = lib.mkOption {
      type = with lib.types; attrsOf (listOf nonEmptyStr);
      default = { };
      example = {
        samber-go = [ "agents" ];
      };
      description = ''
        Restrict every skill from a source to the named agent-skills targets.
        The source is selected wholesale and converted to explicit skills so
        the upstream per-skill agents allowlist can filter target bundles.
      '';
    };

    targets = lib.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
      default = {
        agents = {
          enable = true;
          structure = "symlink-tree";
        };
      };
      description = ''
        Install targets. Defaults to the generic `agents` target
        ($HOME/.agents/skills) which Amp's `skill` tool reads. Override or
        extend to publish skills to specific agent layouts (claude, codex,
        opencode, …).
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    custom.claudeCode.skillOverrides = lib.mapAttrs (_: lib.mkDefault) defaultSkillOverrides;

    programs.agent-skills = {
      enable = true;

      sources = resolvedSources;

      skills = {
        enable = unrestrictedSkills;
        enableAll = unrestrictedEnableAll;
        explicit = targetRestrictedSkills;
      };

      inherit (cfg) targets;
    };
  };
}
