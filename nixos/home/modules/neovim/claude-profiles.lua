local claude = require("claudecode")
local terminal = require("claudecode.terminal")
local active
local picking = false

local function pick_profile(callback)
  if picking then
    return
  end
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_get_current_buf()
  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local visual = vim.fn.mode():match("^[vVsS\22\19]") ~= nil
  picking = true
  local ok, err = pcall(vim.ui.select, vim.g.claude_variants, {
    prompt = "Claude Code profile",
    format_item = function(profile)
      local current = active and active.command == profile.command and " [current]" or ""
      return ("%s%s — %s"):format(profile.name, current, profile.desc)
    end,
  }, function(choice)
    picking = false
    if not choice then
      return
    end
    if
      win ~= vim.api.nvim_get_current_win()
      or buf ~= vim.api.nvim_get_current_buf()
      or (visual and tick ~= vim.api.nvim_buf_get_changedtick(buf))
    then
      vim.notify("Editor context changed. Run the Claude Code command again.", vim.log.levels.WARN)
      return
    end
    if visual and vim.fn.mode() == "n" then
      vim.cmd.normal({ "gv", bang = true })
    end
    callback(choice)
  end)
  if not ok then
    picking = false
    vim.notify(tostring(err), vim.log.levels.ERROR)
  end
end

local function activate(profile)
  if vim.fn.executable(profile.command) ~= 1 then
    vim.notify("Launcher unavailable: " .. profile.command, vim.log.levels.ERROR)
    return false
  end
  if active and active.command == profile.command then
    return true
  end
  if active then
    if terminal.get_active_terminal_bufnr() or claude.is_claude_connected() then
      local prompt = ("Disconnect %s and switch to %s?"):format(active.name, profile.name)
      if vim.fn.confirm(prompt, "&Keep current\n&Switch", 1) ~= 2 then
        return false
      end
    end
    if claude.state.server and not claude.stop() then
      return false
    end
    terminal.close()
  end

  local config = claude.state.config
  config.terminal_cmd = profile.command
  config.terminal.provider = "auto"
  require("claudecode.lockfile").lock_dir = vim.fs.joinpath(profile.configDir, "ide")
  terminal.setup(config.terminal, profile.command, config.env)
  active = profile
  return true
end

local function run(action)
  local function start(profile)
    if activate(profile) and (claude.state.server or claude.start(false)) then
      action()
    end
  end
  if active then
    start(active)
  else
    pick_profile(start)
  end
end

local launch_commands = {
  "ClaudeCode",
  "ClaudeCodeOpen",
  "ClaudeCodeFocus",
  "ClaudeCodeAdd",
  "ClaudeCodeSend",
  "ClaudeCodeTreeAdd",
  "ClaudeCodeSelectModel",
}
local commands = vim.api.nvim_get_commands({})
for name, original in pairs(commands) do
  if vim.list_contains(launch_commands, name) then
    vim.api.nvim_create_user_command(name, function(args)
      run(function()
        original.callback(args)
      end)
    end, {
      desc = original.definition,
      nargs = tonumber(original.nargs) or original.nargs,
      complete = original.complete,
      range = original.range == ".",
      bang = original.bang,
    })
  end
end

vim.api.nvim_create_user_command("ClaudeCodeStart", function()
  run(vim.cmd.ClaudeCodeStatus)
end, {
  desc = "Start the IDE connection for the selected Claude Code profile",
})

vim.api.nvim_create_user_command("ClaudeCodeProfile", function()
  pick_profile(function(profile)
    if activate(profile) then
      vim.cmd.ClaudeCodeOpen()
    end
  end)
end, { desc = "Choose a Claude Code profile" })
