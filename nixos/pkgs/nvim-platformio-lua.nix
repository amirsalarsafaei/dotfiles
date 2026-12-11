{
  vimUtils,
  fetchFromGitHub,
}:
vimUtils.buildVimPlugin {
  pname = "nvim-platformio-lua";
  version = "e65fd65";
  src = fetchFromGitHub {
    owner = "anurag3301";
    repo = "nvim-platformio.lua";
    rev = "e65fd65565da5c1d98c568bd0cdcad16627cdb14";
    hash = "sha256-vIO+Un5BAzVU6JmHueSSRGujaTZcjfVBvh+sq/7CLgk=";
  };
}
