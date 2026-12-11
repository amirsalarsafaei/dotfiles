{
  config,
  lib,
  pkgs,
  secrets,
  ...
}:
let
  cfg = config.custom.claudeCode;
  codexEnabled = cfg.enable && cfg.enableCodex;

  launch = import ../claude-launch.nix { inherit lib; };
  cliproxy = import ./cliproxy.nix { inherit lib pkgs; };
  hooks = import ./hooks.nix { inherit config lib pkgs; };
  usage = import ./usage.nix {
    inherit
      config
      lib
      pkgs
      secrets
      ;
    inherit (hooks) claudeStatusLine;
  };
  mcp = import ./mcp.nix {
    inherit
      config
      lib
      pkgs
      launch
      ;
  };

  workClaudeSharedDir = "${config.home.homeDirectory}/.config/work-claude-shared";
  personalClaudeSharedDir = "${config.home.homeDirectory}/.config/personal-claude-shared";
  obsidianContextPath = pkgs.writeText "claude-context-obsidian.md" cfg.context.obsidian;

  sandbox = import ./sandbox.nix {
    inherit config lib pkgs;
    extraDenyPaths =
      lib.optional codexEnabled "${config.xdg.stateHome}/codex-claude-proxy"
      ++ lib.optional (
        cfg.enable && cfg.enableGeminiClaude
      ) "${config.xdg.stateHome}/gemini-claude-proxy";
  };

  claudeBin =
    if cfg.sandbox.enable then
      lib.getExe sandbox.claudeSandbox
    else
      lib.getExe' pkgs.claude-code "claude";

  variants = import ./variants.nix {
    inherit
      config
      lib
      pkgs
      launch
      hooks
      usage
      mcp
      cliproxy
      claudeBin
      obsidianContextPath
      workClaudeSharedDir
      personalClaudeSharedDir
      ;
    inherit (sandbox) sandboxSecretDenyPaths;
  };

  workOnlyOptions = [
    "enableWork"
    "enableCodex"
    "enableGlm"
    "enableDeepseek"
    "enableKimi"
    "enableOrca"
  ];

  workShareVariants = lib.filter (v: v.shareGroup == "work") variants.enabledVariants;
  personalShareVariants = lib.filter (v: v.shareGroup == "personal") variants.enabledVariants;
  anyVariantEnabled = variants.enabledVariants != [ ];

  variantsList = map (v: {
    inherit (v) tag name desc;
    command = lib.getExe' v.bin v.name;
    configDir = variants.variantConfigDir v.name;
  }) variants.enabledVariants;
in
{
  imports = [ ../../../systemd/dbus-proxy.nix ];

  options.custom.claudeCode = import ./options.nix {
    inherit
      config
      lib
      secrets
      workClaudeSharedDir
      personalClaudeSharedDir
      variantsList
      ;
    inherit (sandbox) sandboxSecretDenyPaths;
    inherit (variants) cavemanLevels commonFlagsZshArgs;
  };

  config = lib.mkMerge [
    {
      programs.zellij.settings = lib.mkIf config.programs.zellij.enable {
        post_command_discovery_hook = lib.getExe variants.claudeZellijResurrect;
      };

      assertions =
        map (name: {
          assertion = cfg.${name} -> config.custom.work.enable;
          message = "custom.claudeCode.${name} is work-only and requires custom.work.enable.";
        }) workOnlyOptions
        ++ [
          {
            assertion = cfg.localPlugin.enable -> config.custom.work.enable;
            message = "custom.claudeCode.localPlugin.enable is work-only and requires custom.work.enable.";
          }
        ];
    }

    (lib.mkIf cfg.sandbox.enable {
      custom.sessionBusProxy.claude = sandbox.portalBusProxyPolicy;
    })

    (lib.mkIf cfg.agentStatus.enable {
      systemd.user.tmpfiles.rules = [
        "d %t/${cfg.agentStatus.dir} 0700 - - -"
        "f %t/${cfg.agentStatus.dir}/state.json 0600 - - - {}"
      ];
    })

    (lib.mkIf anyVariantEnabled {
      home = {
        packages = [
          variants.claudePicker
        ]
        ++ lib.optional cfg.sandbox.enable sandbox.claudeSandbox
        ++ map (v: v.bin) variants.enabledVariants
        ++ lib.unique (lib.concatMap (v: v.extraPackages) variants.enabledVariants);

        file = lib.mkMerge (
          map variants.mkVariantFiles variants.enabledVariants
          ++ [
            {
              ${mcp.nixosMcpConfigRel}.text = builtins.toJSON mcp.nixosMcpServers;
              ${mcp.githubMcpConfigRel}.text = builtins.toJSON mcp.githubMcpServers;
            }
            (builtins.listToAttrs (
              map (
                browser:
                lib.nameValuePair (mcp.browserMcpFile browser) {
                  text = builtins.toJSON { mcpServers.${browser.name} = browser.server; };
                }
              ) mcp.browserMcps
            ))
          ]
        );

        activation.claudeSettingsClobberGuard = lib.hm.dag.entryBefore [ "checkLinkTargets" ] (
          lib.concatMapStringsSep "\n" (v: ''
            s="${config.home.homeDirectory}/.config/${v.name}/settings.json"
            if [ -e "$s" ] && [ ! -L "$s" ]; then
              run rm -f $VERBOSE_ARG "$s"
            fi
            run rm -f $VERBOSE_ARG "$s.backup"
          '') variants.enabledVariants
        );
      };

      custom.agentSkills.targets = builtins.listToAttrs (
        map (
          v:
          lib.nameValuePair v.name {
            enable = true;
            dest = "${config.home.homeDirectory}/.config/${v.name}/skills";
            structure = "symlink-tree";
          }
        ) variants.enabledVariants
      );

      programs.zsh.siteFunctions = lib.mkIf config.programs.zsh.enable (
        lib.optionalAttrs (variants.commonCompVariants != [ ]) {
          "_claude-common" = ''
            #compdef ${lib.concatStringsSep " " variants.commonCompVariants}

            _arguments \
              ${variants.commonFlagsZshArgs} \
              '*:: :_default'
          '';
        }
        // lib.optionalAttrs (cfg.enable && cfg.enableGeminiClaude) {
          "_gemini-claude" = ''
            #compdef gemini-claude

            _arguments \
              ${variants.commonFlagsZshArgs} \
              '--login[sign in with the Google account that has AI Pro]' \
              '--usage[show Antigravity quota and reset times]' \
              '--models[list models advertised by the Antigravity gateway]' \
              '--balanced[Gemini Neon main, Hydrogen helpers/subagents (default)]' \
              '--deep[Gemini Carbon main, Neon helpers/subagents]' \
              '--fast[Gemini Hydrogen for everything]' \
              '--opus[Opus main, Gemini Neon subagents and helpers]' \
              '--sonnet[Sonnet main, Gemini Neon subagents and helpers]' \
              '--mix[alias for --opus]' \
              '*:: :_default'
          '';
        }
        // {
          "_claude-mcp" = ''
            #compdef ${lib.concatStringsSep " " variants.mcpCompVariants}

            _arguments \
              ${variants.commonFlagsZshArgs} \
              '--agentic-mcps[attach agentic-development-mcps for this launch]' \
              '--gitlab-mcp[allow the gitlab_* tool family on agentic-development-mcps]' \
              '--search[attach the DeepSeek Search & Fetch MCP server (deepseek variants only)]' \
              '*:: :_default'
          '';
        }
      );

      xdg.mimeApps = {
        associations.added."x-scheme-handler/chrome-extension" = "google-chrome.desktop";
        defaultApplications."x-scheme-handler/chrome-extension" = "google-chrome.desktop";
      };
    })

    (lib.mkIf codexEnabled {
      systemd.user = {
        inherit (variants.codexClaude) services paths;
      };
    })

    (lib.mkIf (cfg.enable && cfg.enableGeminiClaude) {
      systemd.user = {
        inherit (variants.geminiClaudeUnits) services paths;
      };
    })

    (lib.mkIf (cfg.workMcpUrl != "" && cfg.enable && cfg.enablePersonal) {
      home.file.${mcp.workMcpConfigRel}.text = builtins.toJSON mcp.workMcpServers;
    })

    (lib.mkIf (workShareVariants != [ ]) {
      home.file = lib.mkMerge (
        map (v: variants.mkConversationShareFiles workClaudeSharedDir ".config/${v.name}") workShareVariants
      );
      home.activation.claudeWorkConversationMigration = lib.hm.dag.entryBefore [ "checkLinkTargets" ] (
        variants.mkConversationShareMigration workClaudeSharedDir (
          map (v: variants.variantConfigDir v.name) workShareVariants
        )
      );
    })

    (lib.mkIf (personalShareVariants != [ ]) {
      home.file = lib.mkMerge (
        map (
          v: variants.mkConversationShareFiles personalClaudeSharedDir ".config/${v.name}"
        ) personalShareVariants
      );
      home.activation.claudePersonalConversationMigration =
        lib.hm.dag.entryBefore [ "checkLinkTargets" ]
          (
            variants.mkConversationShareMigration personalClaudeSharedDir (
              map (v: variants.variantConfigDir v.name) personalShareVariants
            )
          );
    })

    (lib.mkIf (cfg.enable && (cfg.enableDeepseek || cfg.enablePersonalDeepseek)) {
      home.file.${mcp.deepseekSearchMcpConfigRel}.text = builtins.toJSON mcp.deepseekSearchMcpServers;
    })

    (lib.mkIf (cfg.enable && cfg.enableLocal) {
      home.file.${mcp.localMcpConfigRel}.text = builtins.toJSON mcp.localMcpServers;
    })
  ];
}
