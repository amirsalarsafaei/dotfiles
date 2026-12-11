{
  config,
  lib,
  secrets,
  sandboxSecretDenyPaths,
  workClaudeSharedDir,
  personalClaudeSharedDir,
  cavemanLevels,
  commonFlagsZshArgs,
  variantsList,
}:
let
  homeDir = config.home.homeDirectory;

  usagePriceModel = lib.types.submodule {
    options = {
      input = lib.mkOption {
        type = lib.types.float;
        description = "USD per 1M non-cache input tokens (peak/standard rate).";
      };
      output = lib.mkOption {
        type = lib.types.float;
        description = "USD per 1M output tokens (peak/standard rate).";
      };
      cacheRead = lib.mkOption {
        type = lib.types.float;
        description = "USD per 1M cache-read input tokens (peak/standard rate).";
      };
      cacheCreate = lib.mkOption {
        type = lib.types.float;
        description = "USD per 1M cache-creation input tokens (peak/standard rate).";
      };
      inputOffpeak = lib.mkOption {
        type = lib.types.nullOr lib.types.float;
        default = null;
        description = "USD per 1M non-cache input tokens during off-peak hours.";
      };
      outputOffpeak = lib.mkOption {
        type = lib.types.nullOr lib.types.float;
        default = null;
        description = "USD per 1M output tokens during off-peak hours.";
      };
      cacheReadOffpeak = lib.mkOption {
        type = lib.types.nullOr lib.types.float;
        default = null;
        description = "USD per 1M cache-read input tokens during off-peak hours.";
      };
      cacheCreateOffpeak = lib.mkOption {
        type = lib.types.nullOr lib.types.float;
        default = null;
        description = "USD per 1M cache-creation input tokens during off-peak hours.";
      };
    };
  };

  defaultPlugins = {
    "gopls-lsp@claude-plugins-official" = true;
    "pyright-lsp@claude-plugins-official" = true;
    "typescript-lsp@claude-plugins-official" = true;
    "lua-lsp@claude-plugins-official" = true;
    "rust-analyzer-lsp@claude-plugins-official" = true;
    "clangd-lsp@claude-plugins-official" = true;
  };

  pluginType = lib.types.attrsOf lib.types.bool;

  skillVisibilityModes = [
    "on"
    "user-invocable-only"
    "name-only"
    "off"
  ];

  mkMode =
    name: default:
    lib.mkOption {
      type = lib.types.nullOr (lib.types.enum cavemanLevels);
      inherit default;
      example = "lite";
      description = "Caveman level ${name} starts in.";
    };
in
{
  enable = lib.mkEnableOption "Install claude-code and the gap-claude wrapper";

  alternateScreen = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Enable Claude Code's alternate-screen UI for interactive sessions.";
  };

  workEnvironment = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
    description = "Environment variables exported by all work Claude launchers.";
  };

  workMcpUrl = lib.mkOption {
    type = lib.types.str;
    default = "";
    description = "HTTP MCP endpoint URL for work agentic MCPs.";
  };

  workExtraAllowPermissions = lib.mkOption {
    type = lib.types.listOf lib.types.str;
    default = [ ];
    description = "Additional allow permission rules for work variants.";
  };

  pathGuard = {
    pattern = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Glob pattern triggering a confirmation prompt when launching personal agents inside guarded paths.";
    };
    exclude = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Glob pattern exempted from pathGuard.pattern.";
    };
  };

  localPlugin = {
    enable = lib.mkEnableOption "directory-backed local plugin marketplace for work variants";
    marketplaceName = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Marketplace key registered in extraKnownMarketplaces.";
    };
    pluginId = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Plugin identifier enabled in enabledPlugins.";
    };
    disableFlag = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Optional CLI flag that disables the local plugin for one launch.";
    };
    disableDesc = lib.mkOption {
      type = lib.types.str;
      default = "disable the local plugin for this launch";
      description = "Completion description for disableFlag.";
    };
    dir = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Local directory for the plugin marketplace checkout.";
    };
    launcher = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Absolute path to the plugin launcher binary used for skill usage recording.";
    };
    cacheDir = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Cache directory readable by the local plugin.";
    };
    allowPermissions = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional allow permission rules granted when localPlugin is enabled.";
    };
    securityFlag = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Optional CLI flag that unblocks securityDenyTools for one launch.";
    };
    securityDesc = lib.mkOption {
      type = lib.types.str;
      default = "";
      description = "Completion description for securityFlag.";
    };
    securityDenyTools = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Tools denied by default unless securityFlag is passed.";
    };
  };

  pluginEnvironmentFlags = lib.mkOption {
    type = lib.types.listOf (
      lib.types.submodule {
        options = {
          flag = lib.mkOption { type = lib.types.str; };
          desc = lib.mkOption { type = lib.types.str; };
          env = lib.mkOption { type = lib.types.attrsOf lib.types.str; };
        };
      }
    );
    default = [ ];
    description = "Launcher flags that set plugin environment variables for one Claude session.";
  };

  enableGlm = lib.mkEnableOption "Route claude through GLM";
  enableDeepseek = lib.mkEnableOption "deepseek-claude using keyring";
  enableKimi = lib.mkEnableOption "kimi-claude using keyring";
  enableOrca = lib.mkEnableOption "orca-claude using keyring";
  orcaBaseUrl = lib.mkOption {
    type = lib.types.str;
    default = "";
    description = "Anthropic-compatible gateway URL for orca-claude.";
  };
  orcaModel = lib.mkOption {
    type = lib.types.str;
    default = "";
    description = "Model identifier used by orca-claude.";
  };
  enablePersonalDeepseek = lib.mkEnableOption "personal-deepseek-claude without work plugins";
  enableWork = lib.mkEnableOption "work-claude variant";
  enableCodex = lib.mkEnableOption "Use Claude Code with a Codex subscription";
  enableGeminiClaude = lib.mkEnableOption "gemini-claude variant via local CLIProxyAPI";
  enableLocal = lib.mkEnableOption "local-claude variant via LiteLLM -> llama-swap";
  enablePersonal = lib.mkEnableOption "personal-claude variant with fail-closed Iran IP guard";
  enableCaveman = lib.mkEnableOption "caveman output-compression plugin";

  cavemanMode = {
    personal = mkMode "personal-claude" "full";
    work = mkMode "work-claude" "full";
    codex = mkMode "codex-claude" null;
    gemini = mkMode "gemini-claude" null;
    glm = mkMode "glm-claude" null;
    deepseek = mkMode "deepseek-claude" null;
    kimi = mkMode "kimi-claude" null;
    personalDeepseek = mkMode "personal-deepseek-claude" null;
    orca = mkMode "orca-claude" null;
    gap = mkMode "gap-claude" null;
    local = mkMode "local-claude" null;
  };

  agentStatus = {
    enable = lib.mkEnableOption "live session status for desktop wallpaper";
    dir = lib.mkOption {
      type = lib.types.str;
      default = "claude-agents";
      description = "Directory name under $XDG_RUNTIME_DIR that holds state.json.";
    };
  };

  planner = {
    enable = lib.mkEnableOption "the --planner launch flag for Obsidian and calendar MCPs";
    mcpConfigs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "MCP config files attached on --planner launches.";
    };
    connectors = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "Trello" ];
      description = "claude.ai connector names belonging to the planner.";
    };
  };

  context = {
    base = lib.mkOption {
      type = lib.types.lines;
      default = builtins.readFile ./context/base.md;
      description = "First section of every variant's CLAUDE.md.";
    };
    obsidian = lib.mkOption {
      type = lib.types.lines;
      default = builtins.readFile ./context/obsidian.md;
      description = "System-prompt section for Obsidian daily notes.";
    };
    workSplit = lib.mkOption {
      type = lib.types.lines;
      default = "";
      description = "CLAUDE.md section for non-personal variants on work machines.";
    };
    noPush = lib.mkOption {
      type = lib.types.lines;
      default = builtins.readFile ./context/no-push.md;
      description = "CLAUDE.md section for variants whose settings deny git push.";
    };
    local = lib.mkOption {
      type = lib.types.lines;
      default = builtins.readFile ./context/local.md;
      description = "CLAUDE.md section for the local variant only.";
    };
    delegation = lib.mkOption {
      type = lib.types.lines;
      default = builtins.readFile ./context/delegation.md;
      description = "CLAUDE.md section for variants whose subagents use a cheaper model.";
    };
    sandbox = lib.mkOption {
      type = lib.types.lines;
      default = builtins.readFile ./context/sandbox.md;
      description = "Appended to CLAUDE.md for sandboxed launches.";
    };
    sandboxNet = lib.mkOption {
      type = lib.types.lines;
      default = builtins.readFile ./context/sandbox-net.md;
      description = "Appended after sandbox for --sandbox-net launches.";
    };
    sandboxFs = lib.mkOption {
      type = lib.types.lines;
      default = builtins.readFile ./context/sandbox-fs.md;
      description = "Appended after sandbox for --sandbox-fs launches.";
    };
  };

  sandbox = {
    enable = lib.mkEnableOption "bubblewrap mount-namespace sandbox for Claude variants";
    denyPaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = sandboxSecretDenyPaths;
      description = "Absolute paths masked inside the sandbox.";
    };
    allowPaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "${homeDir}/.cache"
        "${homeDir}/.gitconfig"
        "${homeDir}/.config/git"
        "${homeDir}/.local/share"
        workClaudeSharedDir
        personalClaudeSharedDir
      ];
      description = "Extra paths bound into the sandbox under --sandbox-fs.";
    };
    envFiles = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "${homeDir}/zshsecret" ];
      description = "Shell files scanned at launch for export NAME lines to unset.";
    };
    envPassthrough = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = secrets.claudeSandbox.envPassthrough or [ ];
      description = "Variable names exported by envFiles that stay visible inside the sandbox.";
    };
  };

  glmPrices = lib.mkOption {
    type = lib.types.attrsOf usagePriceModel;
    default = {
      "glm-5.4" = {
        input = 1.40;
        output = 4.40;
        cacheRead = 0.26;
        cacheCreate = 1.40;
      };
      "glm-5.3" = {
        input = 1.40;
        output = 4.40;
        cacheRead = 0.26;
        cacheCreate = 1.40;
      };
      "glm-5.3-flash" = {
        input = 0.15;
        output = 0.50;
        cacheRead = 0.03;
        cacheCreate = 0.15;
      };
    };
    description = "Per-model USD prices for z.ai GLM.";
  };

  glmBillingDay = lib.mkOption {
    type = lib.types.ints.between 1 31;
    default = 5;
    description = "Day of month the GLM billing cycle resets.";
  };

  deepseekPrices = lib.mkOption {
    type = lib.types.attrsOf usagePriceModel;
    default = {
      "deepseek-v4-pro" = {
        input = 1.32;
        output = 3.96;
        cacheRead = 0.044;
        cacheCreate = 1.32;
        inputOffpeak = 0.66;
        outputOffpeak = 1.98;
        cacheReadOffpeak = 0.022;
        cacheCreateOffpeak = 0.66;
      };
      "deepseek-chat" = {
        input = 0.30;
        output = 1.20;
        cacheRead = 0.006;
        cacheCreate = 0.30;
        inputOffpeak = 0.15;
        outputOffpeak = 0.60;
        cacheReadOffpeak = 0.003;
        cacheCreateOffpeak = 0.15;
      };
    };
    description = "Per-model USD prices for DeepSeek.";
  };

  deepseekPeakUtcHours = lib.mkOption {
    type = lib.types.str;
    default = "1-4,6-10";
    description = "Comma-separated UTC hour ranges for DeepSeek peak pricing.";
  };

  deepseekPeakWeekdays = lib.mkOption {
    type = lib.types.str;
    default = "0-4";
    description = "Comma-separated weekday range for DeepSeek peak pricing.";
  };

  deepseekBillingDay = lib.mkOption {
    type = lib.types.ints.between 1 31;
    default = 1;
    description = "Day of month the DeepSeek display window resets.";
  };

  deepseekBalanceUrl = lib.mkOption {
    type = lib.types.str;
    default = "https://api.deepseek.com/user/balance";
    description = "DeepSeek account balance endpoint.";
  };

  kimiPrices = lib.mkOption {
    type = lib.types.attrsOf usagePriceModel;
    default = {
      "kimi-k3.1-pro" = {
        input = 2.00;
        output = 10.00;
        cacheRead = 0.20;
        cacheCreate = 2.00;
      };
      "kimi-k3.1-pro-highspeed" = {
        input = 4.00;
        output = 20.00;
        cacheRead = 0.20;
        cacheCreate = 4.00;
      };
      "kimi-k2.7-code" = {
        input = 0.95;
        output = 4.00;
        cacheRead = 0.19;
        cacheCreate = 0.95;
      };
    };
    description = "Per-model USD prices for Kimi.";
  };

  kimiBillingDay = lib.mkOption {
    type = lib.types.ints.between 1 31;
    default = 1;
    description = "Day of month the Kimi display window resets.";
  };

  plugins = {
    default = lib.mkOption {
      type = pluginType;
      default = defaultPlugins;
      description = "Claude Code plugins enabled for every variant.";
    };
    gap = lib.mkOption {
      type = pluginType;
      default = { };
      description = "Per-plugin overrides for gap-claude.";
    };
    work = lib.mkOption {
      type = pluginType;
      default = { };
      description = "Per-plugin overrides for work-claude.";
    };
    local = lib.mkOption {
      type = pluginType;
      default = { };
      description = "Per-plugin overrides for local-claude.";
    };
    personal = lib.mkOption {
      type = pluginType;
      default = { };
      description = "Per-plugin overrides for personal-claude.";
    };
    personalDeepseek = lib.mkOption {
      type = pluginType;
      default = { };
      description = "Per-plugin overrides for personal-deepseek-claude.";
    };
    orca = lib.mkOption {
      type = pluginType;
      default = { };
      description = "Per-plugin overrides for orca-claude.";
    };
  };

  defaultSkillMode = lib.mkOption {
    type = lib.types.nullOr (lib.types.enum skillVisibilityModes);
    default = "user-invocable-only";
    description = "Default visibility applied to skills installed via custom.agentSkills.";
  };

  skillOverrides = lib.mkOption {
    type = lib.types.attrsOf (lib.types.enum skillVisibilityModes);
    default = { };
    description = "Per-skill visibility overrides written to settings.json.";
  };

  skillListingBudgetFraction = lib.mkOption {
    type = lib.types.nullOr (lib.types.numbers.between 0 1);
    default = 0.1;
    description = "Fraction of the context window reserved for the skill listing.";
  };

  commonFlagsZshArgs = lib.mkOption {
    type = lib.types.str;
    internal = true;
    readOnly = true;
    default = commonFlagsZshArgs;
    description = "Generated zsh completion arguments for shared launch flags.";
  };

  variants = lib.mkOption {
    type = lib.types.listOf (lib.types.attrsOf lib.types.str);
    internal = true;
    readOnly = true;
    default = variantsList;
    description = "Enabled Claude launchers with executable and profile directory.";
  };
}
