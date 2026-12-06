{
  pkgs,
  lib,
  homeDirectory,
}:
let
  playwright = lib.getExe' pkgs.playwright-mcp "playwright-mcp";
  hostChrome = pkgs.writeShellApplication {
    name = "claude-host-chrome";
    text = ''
      exec ${lib.getExe' pkgs.glib "gdbus"} call --session \
        --dest org.freedesktop.portal.Desktop \
        --object-path /org/freedesktop/portal/desktop \
        --method org.freedesktop.portal.OpenURI.OpenURI \
        --timeout 5 "" "''${!#}" "{}"
    '';
  };
  displayEnv = [
    "DBUS_SESSION_BUS_ADDRESS"
    "DISPLAY"
    "WAYLAND_DISPLAY"
    "XAUTHORITY"
    "XDG_RUNTIME_DIR"
  ];
in
[
  {
    name = "chrome";
    flag = "--chrome";
    desc = "attach Playwright Extension to your logged-in Chrome";
    envVars = [
      "DBUS_SESSION_BUS_ADDRESS"
      "PLAYWRIGHT_MCP_EXTENSION_TOKEN"
    ];
    server = {
      command = playwright;
      args = [
        "--extension"
        "--browser"
        "chrome"
        "--executable-path"
        (lib.getExe hostChrome)
      ];
      env.PLAYWRIGHT_MCP_USER_DATA_DIR = "${homeDirectory}/.config/google-chrome";
    };
  }
  {
    name = "chrome-devtools";
    flag = "--sec-chrome";
    desc = "attach Chrome DevTools inspection and network capture";
    envVars = displayEnv;
    server = {
      command = lib.getExe (pkgs.callPackage ../../../../pkgs/chrome-devtools-mcp.nix { });
      args = [
        "--executablePath"
        (lib.getExe' pkgs.google-chrome "google-chrome-stable")
        "--no-category-performance"
        "--no-usage-statistics"
      ];
    };
  }
  {
    name = "playwright";
    flag = "--playwright";
    desc = "attach playwright-mcp";
    envVars = displayEnv;
    server = {
      command = playwright;
      args = [ "--caps=network,storage" ];
      env.PLAYWRIGHT_MCP_USER_DATA_DIR = "${homeDirectory}/.cache/playwright-mcp/chrome-profile";
    };
  }
]
