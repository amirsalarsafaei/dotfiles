final: _: {
  local = {
    airpods-tui = final.callPackage ../pkgs/airpods-tui.nix { };
    chrome-devtools-mcp = final.callPackage ../pkgs/chrome-devtools-mcp.nix { };
    clip-image = final.callPackage ../pkgs/clip-image.nix { };
    defguard-client = final.callPackage ../pkgs/defguard-client.nix { };
    geo-data = final.callPackage ../pkgs/geo-data.nix { };
    nvim-base64 = final.callPackage ../pkgs/nvim-base64.nix { };
    nvim-platformio-lua = final.callPackage ../pkgs/nvim-platformio-lua.nix { };
    obsidian-git-assets = final.callPackage ../pkgs/obsidian-git-assets.nix { };
    obsidian-homepage-assets = final.callPackage ../pkgs/obsidian-homepage-assets.nix { };
    tmux-plugins = final.callPackage ../pkgs/tmux-plugins.nix { };
    zellij-plugins = final.callPackage ../pkgs/zellij-plugins.nix { };
  };
}
