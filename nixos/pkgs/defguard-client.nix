{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  dpkg,
  wrapGAppsHook3,
  dbus,
  desktop-file-utils,
  glib-networking,
  gtk3,
  libayatana-appindicator,
  lsb-release,
  openssl,
  procps,
  systemd,
  webkitgtk_4_1,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "defguard-client";
  version = "2.2.2";

  src = fetchurl {
    url = "https://github.com/DefGuard/client/releases/download/v${finalAttrs.version}/defguard-client_${finalAttrs.version}_amd64.deb";
    hash = "sha256-Lwr+eVcYvhnLx2jp6Sbbr2kqzp1oi2JL34YwtsgxBn4=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    dpkg
    wrapGAppsHook3
  ];
  buildInputs = [
    dbus
    glib-networking
    gtk3
    openssl
    stdenv.cc.cc.lib
    systemd
    webkitgtk_4_1
  ];

  dontUnpack = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall
    dpkg-deb -x "$src" .
    mv usr "$out"
    substituteInPlace "$out/lib/systemd/system/defguard-service.service" \
      --replace-fail /usr/sbin/defguard-service "$out/sbin/defguard-service" \
      --replace-fail /bin/kill "${lib.getExe' procps "kill"}"
    runHook postInstall
  '';

  preFixup = ''
    wrapGApp "$out/bin/defguard-client" \
      --prefix PATH : "${
        lib.makeBinPath [
          desktop-file-utils
          lsb-release
        ]
      }" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath [ libayatana-appindicator ]}"
  '';

  meta = {
    description = "Defguard desktop VPN client for WireGuard connections with MFA";
    homepage = "https://github.com/DefGuard/client";
    license = [
      lib.licenses.agpl3Only
      lib.licenses.unfree
    ];
    mainProgram = "defguard-client";
    platforms = [ "x86_64-linux" ];
  };
})
