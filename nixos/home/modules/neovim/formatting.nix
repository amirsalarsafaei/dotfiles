{
  config,
  lib,
  pkgs,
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
      extraPackages = [ pkgs.shfmt ];
      extraPlugins = [ pkgs.local.nvim-base64 ];

      plugins = {
        conform-nvim = {
          enable = true;
          settings = {
            format_on_save = ''
              function(bufnr)
                if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
                  return
                end
                if _G.nvim_is_helm_template(bufnr) then
                  return
                end
                return { timeout_ms = 3000, lsp_format = "fallback" }
              end
            '';
            formatters_by_ft = {
              nix = [ "nixfmt" ];
              lua = [ "stylua" ];
              c = [ "clang-format" ];
              cpp = [ "clang-format" ];
              go = [
                "gofmt"
                "goimports-reviser"
              ];
              python = [
                "ruff_organize_imports"
                "ruff_format"
              ];
              rust = [ "rustfmt" ];
              sh = [ "shfmt" ];
              bash = [ "shfmt" ];
              markdown = [ "prettier" ];
              "markdown.mdx" = [ "prettier" ];
              json = [ "prettier" ];
              jsonc = [ "prettier" ];
              yaml = [ "prettier" ];
              helm = [ ];
              sql = [ "sqlfluff" ];
              proto = [ "buf" ];
            };
            formatters = {
              "clang-format".prepend_args = [
                "--fallback-style={BasedOnStyle: LLVM, IndentWidth: 4, UseTab: Never}"
              ];
              shfmt.prepend_args = [
                "-i"
                "2"
                "-ci"
              ];
              sqlfluff = {
                require_cwd = false;
                args = [
                  "format"
                  "--dialect"
                  "postgres"
                  "-"
                ];
              };
            };
          };
        };

        lint = {
          enable = true;
          autoCmd.event = "BufWritePost";
          lintersByFt = {
            yaml = [ "yamllint" ];
            dockerfile = [ "hadolint" ];
            nix = [ "statix" ];
            sh = [ "shellcheck" ];
            bash = [ "shellcheck" ];
            python = [ "mypy" ];
          };
        };

        vim-suda.enable = true;
        venv-selector.enable = true;
        cmake-tools.enable = true;
      };

      keymaps = [
        (normalKeymap "<leader>W" "<cmd>SudaWrite<CR>" { desc = "Write file with sudo"; })
        (normalKeymap ",v" "<cmd>VenvSelect<CR>" { desc = "Select Python venv"; })
        (mkKeymap [ "n" "v" ] "<leader>cf" {
          __raw = ''
            function()
              local bufnr = vim.api.nvim_get_current_buf()
              if _G.nvim_is_helm_template(bufnr) then
                vim.notify("Skipping format for Helm template", vim.log.levels.WARN)
                return
              end

              require("conform").format({ timeout_ms = 3000, lsp_format = "fallback" })
            end
          '';
        } { desc = "Format buffer/selection"; })
        (normalKeymap "<leader>uf" "<cmd>FormatToggle!<CR>" { desc = "Toggle global autoformat"; })
        (normalKeymap "<leader>uF" "<cmd>FormatToggle<CR>" { desc = "Toggle buffer autoformat"; })
        (mkKeymap "x" "<leader>b" "<Plug>(FromBase64)" { desc = "Decode base64"; })
        (mkKeymap "x" "<leader>B" "<Plug>(ToBase64)" { desc = "Encode base64"; })
      ];

      extraConfigLua = ''
        do
          local ok, base64 = pcall(require, "nvim-base64")
          if ok then
            base64.setup()
          end
        end
      '';
    };
  };
}
