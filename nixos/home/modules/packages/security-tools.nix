{
  config,
  lib,
  pkgs,
  ...
}:
let
  javaUiScale = config.custom.desktop.javaUiScale;
  burpsuite =
    if javaUiScale != null then
      pkgs.symlinkJoin {
        name = "burpsuite-wrapped";
        paths = [ pkgs.burpsuite ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          rm "$out/bin/burpsuite"
          makeWrapper "${lib.getExe pkgs.burpsuite}" "$out/bin/burpsuite" \
            --set _JAVA_OPTIONS "-Dsun.java2d.uiScale=${javaUiScale}"
        '';
      }
    else
      pkgs.burpsuite;
in
{
  options.custom.desktop.javaUiScale = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = "Java UI scale factor applied to Java desktop tools like Burp Suite.";
  };

  config.home.packages = [
    pkgs.yubikey-manager
    pkgs.yubioath-flutter
    pkgs.totp-cli
    (pkgs.pass.withExtensions (exts: [ exts.pass-otp ]))
    burpsuite
    pkgs.age
  ];
}
