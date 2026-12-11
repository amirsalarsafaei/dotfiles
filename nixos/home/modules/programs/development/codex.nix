{
  config,
  lib,
  pkgs,
  ...
}:
let
  zellijCodex = import ./codex-zellij.nix { inherit pkgs lib; };
  personalCodex = pkgs.symlinkJoin {
    name = pkgs.codex.name;
    paths = [ pkgs.codex ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm "$out/bin/codex"
      makeWrapper ${lib.getExe zellijCodex.run} "$out/bin/codex" \
        --add-flags "codex -- ${lib.getExe pkgs.codex}"
    '';
  };
in
{
  config = lib.mkIf (!config.custom.work.enable) {
    home = {
      packages = [
        personalCodex
        zellijCodex.resume
      ];
      file.".codex/hooks.json".text = builtins.toJSON { inherit (zellijCodex) hooks; };
    };
  };
}
