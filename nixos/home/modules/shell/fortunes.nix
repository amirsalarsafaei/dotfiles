{
  config,
  lib,
  pkgs,
  ...
}:
let
  funFortunes = pkgs.runCommandLocal "fun-fortunes" { nativeBuildInputs = [ pkgs.fortune ]; } ''
    mkdir -p "$out"
    cp ${./zsh/fortunes.txt} "$out/fun"
    strfile "$out/fun" "$out/fun.dat"
  '';
in
{
  _module.args.funFortunes = funFortunes;

  programs.zsh.siteFunctions.gavgo =
    lib.mkIf (config.custom.personal.enable && config.programs.zsh.enable)
      ''
        ${lib.getExe pkgs.fortune} ${funFortunes} | ${lib.getExe pkgs.cowsay} | ${lib.getExe pkgs.lolcat}
      '';
}
