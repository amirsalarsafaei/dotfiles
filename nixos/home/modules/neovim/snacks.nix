{
  config,
  lib,
  ...
}:
let
  cfg = config.custom.neovim;
  helpers = import ./lib.nix { inherit lib config; };
  inherit (helpers) mkKeymap normalKeymap;
in
{
  config = lib.mkIf cfg.enable {
    programs.nixvim = {
      keymaps = [
        (normalKeymap "<leader>un" {
          __raw = ''function() require("snacks").notifier.hide() end'';
        } { desc = "Dismiss notifications"; })
        (normalKeymap "<leader>gg" {
          __raw = ''function() require("snacks").lazygit() end'';
        } { desc = "Lazygit"; })
        (normalKeymap "<leader>gb" {
          __raw = ''function() require("snacks").git.blame_line() end'';
        } { desc = "Git blame line"; })
        (normalKeymap "<leader>gB" {
          __raw = ''function() require("snacks").gitbrowse() end'';
        } { desc = "Git browse"; })
        (normalKeymap "<leader>gf" {
          __raw = ''function() require("snacks").lazygit.log_file() end'';
        } { desc = "Lazygit file log"; })
        (normalKeymap "<leader>gl" {
          __raw = ''function() require("snacks").lazygit.log() end'';
        } { desc = "Lazygit log"; })
        (mkKeymap [ "n" "t" ] "]r" {
          __raw = ''function() require("snacks").words.jump(1, true) end'';
        } { desc = "Next reference"; })
        (mkKeymap [ "n" "t" ] "[r" {
          __raw = ''function() require("snacks").words.jump(-1, true) end'';
        } { desc = "Prev reference"; })
        (normalKeymap "<leader>N" {
          __raw = ''
            function()
              require("snacks").win({
                file = vim.api.nvim_get_runtime_file("doc/news.txt", false)[1],
                width = 0.6,
                height = 0.6,
                wo = { spell = false, wrap = false, signcolumn = "yes", statuscolumn = " ", conceallevel = 3 },
              })
            end
          '';
        } { desc = "Neovim News"; })

        (normalKeymap "<leader>us" {
          __raw = ''function() require("snacks").toggle.option("spell", { name = "Spelling" }):toggle() end'';
        } { desc = "Toggle spelling"; })
        (normalKeymap "<leader>uw" {
          __raw = ''function() require("snacks").toggle.option("wrap", { name = "Wrap" }):toggle() end'';
        } { desc = "Toggle wrap"; })
        (normalKeymap "<leader>uL" {
          __raw = ''function() require("snacks").toggle.option("relativenumber", { name = "Relative Number" }):toggle() end'';
        } { desc = "Toggle relative number"; })
        (normalKeymap "<leader>ud" {
          __raw = ''function() require("snacks").toggle.diagnostics():toggle() end'';
        } { desc = "Toggle diagnostics"; })
        (normalKeymap "<leader>ul" {
          __raw = ''function() require("snacks").toggle.line_number():toggle() end'';
        } { desc = "Toggle line numbers"; })
        (normalKeymap "<leader>uc" {
          __raw = ''
            function()
              require("snacks").toggle
                .option("conceallevel", { off = 0, on = vim.o.conceallevel > 0 and vim.o.conceallevel or 2 })
                :toggle()
            end
          '';
        } { desc = "Toggle conceal level"; })
        (normalKeymap "<leader>uT" {
          __raw = ''function() require("snacks").toggle.treesitter():toggle() end'';
        } { desc = "Toggle treesitter"; })
      ];

      plugins.snacks = {
        enable = true;
        settings = {
          bigfile = {
            enabled = true;
            size = 10 * 1024 * 1024;
            line_length.__raw = "math.huge";
            setup.__raw = ''
              function()
                if vim.fn.exists(":NoMatchParen") ~= 0 then
                  vim.cmd("NoMatchParen")
                end
                Snacks.util.wo(0, { foldmethod = "manual", statuscolumn = "", conceallevel = 0 })
                vim.b.completion = false
              end
            '';
          };
          indent.enabled = true;
          input.enabled = true;
          notifier = {
            enabled = true;
            timeout = 3000;
          };
          quickfile.enabled = true;
          scope.enabled = true;
          statuscolumn.enabled = true;
          words.enabled = true;
        };
      };

      extraConfigLua = ''
        _G.dd = function(...) require("snacks").debug.inspect(...) end
        _G.bt = function() require("snacks").debug.backtrace() end
        vim.print = _G.dd
      '';
    };
  };
}
