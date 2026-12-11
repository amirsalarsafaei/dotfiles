{ pkgs }:
{
  inherit (pkgs.local)
    chrome-devtools-mcp
    airpods-tui
    clip-image
    defguard-client
    nvim-base64
    nvim-platformio-lua
    ;
  zellij-tabula = pkgs.local.zellij-plugins.tabula;
  tmux-battery = pkgs.local.tmux-plugins.battery;
  obsidian-git-mainjs = pkgs.local.obsidian-git-assets.mainJs;
  obsidian-git-manifest = pkgs.local.obsidian-git-assets.manifestJson;
  obsidian-git-styles = pkgs.local.obsidian-git-assets.stylesCss;
  obsidian-homepage-mainjs = pkgs.local.obsidian-homepage-assets.mainJs;
  obsidian-homepage-manifest = pkgs.local.obsidian-homepage-assets.manifestJson;
  obsidian-homepage-styles = pkgs.local.obsidian-homepage-assets.stylesCss;
  iran-geoip = pkgs.local.geo-data.geoip;
  iran-geosite = pkgs.local.geo-data.geosite;
}
