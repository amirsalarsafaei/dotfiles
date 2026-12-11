{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.neovim;
  helpers = import ./lib.nix { inherit lib config; };
  inherit (helpers) normalKeymap;
  jsDebugPath = "${pkgs.vscode-js-debug}/lib/node_modules/js-debug";
in
{
  config = lib.mkIf (cfg.enable && cfg.features.debug) {
    programs.nixvim = {
      extraPackages = [
        pkgs.delve
        pkgs.vscode-js-debug
      ];

      extraPlugins = with pkgs.vimPlugins; [
        nvim-dap-go
        nvim-dap-vscode-js
      ];

      plugins = {
        dap.enable = true;
        dap-ui = {
          enable = true;
          settings.render.max_type_length = 0;
        };
        dap-virtual-text.enable = true;
        dap-python.enable = true;
        dap-lldb = {
          enable = true;
          settings.codelldb_path = lib.getExe' pkgs.vscode-extensions.vadimcn.vscode-lldb.adapter "codelldb";
        };

        neotest = {
          enable = true;
          adapters = {
            go.enable = true;
            python.enable = true;
            jest.enable = true;
            vitest.enable = true;
          };
        };
      };

      keymaps = [
        (normalKeymap "<leader>rp" {
          __raw = ''function() require("dap").toggle_breakpoint() end'';
        } { desc = "Toggle breakpoint"; })
        (normalKeymap "<leader>rbc" {
          __raw = ''function() require("dap").set_breakpoint(vim.fn.input("Breakpoint condition: ")) end'';
        } { desc = "Conditional breakpoint"; })
        (normalKeymap "<leader>rbl" {
          __raw = ''function() require("dap").set_breakpoint(nil, nil, vim.fn.input("Log point message: ")) end'';
        } { desc = "Log point"; })
        (normalKeymap "<leader>rc" { __raw = ''function() require("dap").continue() end''; } {
          desc = "Continue debugging";
        })
        (normalKeymap "<leader>rs" { __raw = ''function() require("dap").close() end''; } {
          desc = "Close the debugger";
        })
        (normalKeymap "<leader>rl" { __raw = ''function() require("dap").run_last() end''; } {
          desc = "Run the last debug profile";
        })
        (normalKeymap "<leader>rj" { __raw = ''function() require("dap").down() end''; } {
          desc = "Down the stack trace";
        })
        (normalKeymap "<leader>rk" { __raw = ''function() require("dap").up() end''; } {
          desc = "Up the stack trace";
        })
        (normalKeymap "<leader>rq" { __raw = ''function() require("dapui").close() end''; } {
          desc = "Close the debugger UI";
        })
        (normalKeymap "<leader>ri" { __raw = ''function() require("dap").step_into() end''; } {
          desc = "Step into";
        })
        (normalKeymap "<leader>r0" { __raw = ''function() require("dap").step_out() end''; } {
          desc = "Step out";
        })
        (normalKeymap "<leader>ro" { __raw = ''function() require("dap").step_over() end''; } {
          desc = "Step over";
        })
        (normalKeymap "<leader>rf" {
          __raw = ''function() require("dapui").float_element("scopes", { enter = true }) end'';
        } { desc = "Float the scopes window"; })

        (normalKeymap "<leader>rn" { __raw = ''function() require("neotest").run.run() end''; } {
          desc = "Run the nearest test";
        })
        (normalKeymap "<leader>rF" {
          __raw = ''function() require("neotest").run.run(vim.fn.expand("%")) end'';
        } { desc = "Run the test file"; })
        (normalKeymap "<leader>ra" {
          __raw = ''function() require("neotest").run.run(vim.fn.getcwd()) end'';
        } { desc = "Run all tests"; })
        (normalKeymap "<leader>rd" {
          __raw = ''function() require("neotest").run.run({ strategy = "dap" }) end'';
        } { desc = "Debug the nearest test"; })
        (normalKeymap "<leader>rS" { __raw = ''function() require("neotest").run.stop() end''; } {
          desc = "Stop the test run";
        })
        (normalKeymap "<leader>ru" {
          __raw = ''function() require("neotest").summary.toggle() end'';
        } { desc = "Toggle the test summary"; })
        (normalKeymap "<leader>rw" {
          __raw = ''function() require("neotest").output_panel.toggle() end'';
        } { desc = "Toggle the test output panel"; })
      ];

      extraConfigLua = ''
        do
          local dap = require("dap")
          local dap_go = require("dap-go")
          local dap_js = require("dap-vscode-js")

          dap_go.setup({
            delve = {
              initialize_timeout_sec = 30,
            },
          })

          dap_js.setup({
            debugger_path = "${jsDebugPath}",
            adapters = { "pwa-node", "pwa-chrome", "node", "chrome" },
          })

          local js_based_languages = { "typescript", "javascript", "typescriptreact", "javascriptreact" }
          for _, language in ipairs(js_based_languages) do
            dap.configurations[language] = {
              {
                type = "pwa-node",
                request = "launch",
                name = "Launch file",
                program = "''${file}",
                cwd = "''${workspaceFolder}",
                sourceMaps = true,
              },
              {
                type = "pwa-node",
                request = "attach",
                name = "Attach",
                processId = require("dap.utils").pick_process,
                cwd = "''${workspaceFolder}",
              },
              {
                type = "pwa-chrome",
                request = "launch",
                name = 'Start Chrome with "localhost"',
                url = function()
                  local co = coroutine.running()
                  return coroutine.create(function()
                    vim.ui.input({
                      prompt = "Enter URL: ",
                      default = "http://localhost:5173",
                    }, function(url)
                      if url == nil or url == "" then
                        return
                      else
                        coroutine.resume(co, url)
                      end
                    end)
                  end)
                end,
                webRoot = "''${workspaceFolder}",
                userDataDir = "''${workspaceFolder}/.vscode/vscode-chrome-debug-userdatadir",
              },
            }
          end

          local dapui = require("dapui")
          dap.listeners.before.attach.dapui_config = function()
            dapui.open()
          end
          dap.listeners.before.launch.dapui_config = function()
            dapui.open()
          end
          dap.listeners.before.event_terminated.dapui_config = function()
            dapui.close()
          end
          dap.listeners.before.event_exited.dapui_config = function()
            dapui.close()
          end
        end
      '';
    };
  };
}
