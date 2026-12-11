{
  config,
  lib,
  pkgs,
  secrets,
  claudeStatusLine,
}:
let
  cfg = config.custom.claudeCode;

  usagePriceModelToJson =
    m:
    {
      inherit (m) input output;
      cache_read = m.cacheRead;
      cache_create = m.cacheCreate;
    }
    // lib.optionalAttrs (m.inputOffpeak != null) { input_offpeak = m.inputOffpeak; }
    // lib.optionalAttrs (m.outputOffpeak != null) { output_offpeak = m.outputOffpeak; }
    // lib.optionalAttrs (m.cacheReadOffpeak != null) { cache_read_offpeak = m.cacheReadOffpeak; }
    // lib.optionalAttrs (m.cacheCreateOffpeak != null) {
      cache_create_offpeak = m.cacheCreateOffpeak;
    };

  glmPricesJson = builtins.toJSON (lib.mapAttrs (_: usagePriceModelToJson) cfg.glmPrices);
  deepseekPricesJson = builtins.toJSON (lib.mapAttrs (_: usagePriceModelToJson) cfg.deepseekPrices);
  kimiPricesJson = builtins.toJSON (lib.mapAttrs (_: usagePriceModelToJson) cfg.kimiPrices);

  glmUsage = pkgs.writeShellApplication {
    name = "glm-usage";
    runtimeInputs = [ pkgs.python3 ];
    text = ''
      if [ -z "''${GLM_PRICES:-}" ]; then
        export GLM_PRICES=${lib.escapeShellArg glmPricesJson}
      fi
      export GLM_BILLING_DAY="''${GLM_BILLING_DAY-${toString cfg.glmBillingDay}}"
      exec ${lib.getExe' pkgs.python3 "python3"} ${../usage-tracker.py} GLM "$@"
    '';
  };

  glmQuota = pkgs.writeShellApplication {
    name = "glm-quota";
    runtimeInputs = [
      pkgs.python3
      pkgs.cacert
    ];
    runtimeEnv = {
      SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
      GLM_TEAM_ORGANIZATION = secrets.glm.teamOrganization or "";
      GLM_TEAM_PROJECT = secrets.glm.teamProject or "";
    };
    text = ''
      exec ${lib.getExe' pkgs.python3 "python3"} ${../glm-quota.py} "$@"
    '';
  };

  deepseekUsage = pkgs.writeShellApplication {
    name = "deepseek-usage";
    runtimeInputs = [
      pkgs.python3
      pkgs.cacert
    ];
    runtimeEnv.SSL_CERT_FILE = "${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt";
    text = ''
      if [ -z "''${DEEPSEEK_PRICES:-}" ]; then
        export DEEPSEEK_PRICES=${lib.escapeShellArg deepseekPricesJson}
      fi
      if [ -z "''${DEEPSEEK_BALANCE_URL:-}" ]; then
        export DEEPSEEK_BALANCE_URL=${lib.escapeShellArg cfg.deepseekBalanceUrl}
      fi
      export DEEPSEEK_BALANCE_KEY_ENV="''${DEEPSEEK_BALANCE_KEY_ENV:-ANTHROPIC_API_KEY}"
      if [ -z "''${DEEPSEEK_PEAK_UTC_HOURS:-}" ]; then
        export DEEPSEEK_PEAK_UTC_HOURS=${lib.escapeShellArg cfg.deepseekPeakUtcHours}
      fi
      if [ -z "''${DEEPSEEK_PEAK_WEEKDAYS:-}" ]; then
        export DEEPSEEK_PEAK_WEEKDAYS=${lib.escapeShellArg cfg.deepseekPeakWeekdays}
      fi
      export DEEPSEEK_BILLING_DAY="''${DEEPSEEK_BILLING_DAY-${toString cfg.deepseekBillingDay}}"
      exec ${lib.getExe' pkgs.python3 "python3"} ${../usage-tracker.py} DEEPSEEK "$@"
    '';
  };

  kimiUsage = pkgs.writeShellApplication {
    name = "kimi-usage";
    runtimeInputs = [ pkgs.python3 ];
    text = ''
      if [ -z "''${KIMI_PRICES:-}" ]; then
        export KIMI_PRICES=${lib.escapeShellArg kimiPricesJson}
      fi
      export KIMI_BILLING_DAY="''${KIMI_BILLING_DAY-${toString cfg.kimiBillingDay}}"
      exec ${lib.getExe' pkgs.python3 "python3"} ${../usage-tracker.py} KIMI "$@"
    '';
  };

  mkUsageStatusLine =
    {
      name,
      usageBin,
      label,
      hideClaudeCost ? false,
      usageArgs ? [
        "statusline"
        "--stdin-json"
      ],
    }:
    let
      noCcCost = if hideClaudeCost then "1" else "0";
    in
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = [ pkgs.coreutils ];
      text = ''
        input=$(cat)
        base=$(CLAUDE_STATUSLINE_NO_CC_COST=${noCcCost} ${lib.getExe claudeStatusLine} <<<"$input" 2>/dev/null || true)
        seg=$(printf '%s' "$input" | ${lib.getExe usageBin} ${lib.escapeShellArgs usageArgs} 2>/dev/null || true)
        if [ -n "$seg" ] && [ -n "$base" ]; then
          printf '%s | %s\n' "$base" "$seg"
        elif [ -n "$base" ]; then
          printf '%s\n' "$base"
        else
          printf '${label}\n'
        fi
      '';
    };

  glmStatusLine = mkUsageStatusLine {
    name = "glm-claude-statusline";
    usageBin = glmQuota;
    usageArgs = [ ];
    label = "glm";
    hideClaudeCost = true;
  };

  deepseekStatusLine = mkUsageStatusLine {
    name = "deepseek-claude-statusline";
    usageBin = deepseekUsage;
    label = "deepseek";
    hideClaudeCost = true;
  };

  kimiStatusLine = mkUsageStatusLine {
    name = "kimi-claude-statusline";
    usageBin = kimiUsage;
    label = "kimi";
    hideClaudeCost = true;
  };
in
{
  inherit
    glmUsage
    glmQuota
    deepseekUsage
    kimiUsage
    glmStatusLine
    deepseekStatusLine
    kimiStatusLine
    ;
}
