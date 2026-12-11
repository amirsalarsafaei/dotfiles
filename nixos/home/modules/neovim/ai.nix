{
  config,
  lib,
  ...
}:
let
  cfg = config.custom.neovim;
  variants = config.custom.claudeCode.variants or [ ];
  claudeEnabled = cfg.features.ai && (config.custom.claudeCode.enable or false) && variants != [ ];
  helpers = import ./lib.nix { inherit lib config; };
  inherit (helpers) mkKeymap normalKeymap;
in
{
  config = lib.mkIf (cfg.enable && claudeEnabled) {
    programs.nixvim = {
      plugins.claudecode = {
        enable = true;
        settings = {
          auto_start = false;
          terminal_cmd = (builtins.head variants).command;
          terminal.provider = "none";
          connection_timeout = 60000;
          queue_timeout = 60000;
          diff_opts.auto_close_on_accept = true;
        };
      };

      dependencies.claude-code.enable = false;
      globals.claude_variants = variants;
      extraConfigLuaPost = builtins.readFile ./claude-profiles.lua;

      keymaps = [
        (normalKeymap "<leader>ac" "<cmd>ClaudeCode<CR>" { desc = "Claude Code: toggle"; })
        (normalKeymap "<leader>af" "<cmd>ClaudeCodeFocus<CR>" { desc = "Claude Code: focus"; })
        (mkKeymap [ "n" "v" ] "<leader>as" "<cmd>ClaudeCodeSend<CR>" {
          desc = "Claude Code: send selection";
        })
        (normalKeymap "<leader>aa" "<cmd>ClaudeCodeDiffAccept<CR>" { desc = "Claude Code: accept diff"; })
        (normalKeymap "<leader>ad" "<cmd>ClaudeCodeDiffDeny<CR>" { desc = "Claude Code: reject diff"; })
        (normalKeymap "<leader>ab" "<cmd>ClaudeCodeAdd %:p<CR>" { desc = "Claude Code: add current file"; })
        (normalKeymap "<leader>av" "<cmd>ClaudeCodeProfile<CR>" { desc = "Claude Code: pick variant"; })
      ];
    };
  };
}
