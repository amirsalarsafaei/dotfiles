{
  config,
  lib,
  pkgs,
  ...
}:
let
  zellijCodex = import ../programs/development/codex-zellij.nix { inherit pkgs lib; };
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
  luaPackages = pkgs.lua.withPackages (ps: [
    ps.luafilesystem
    ps.luasocket
    ps.penlight
    ps.busted
    ps.cjson
    ps.luarocks
    ps.basexx
    ps.dkjson
  ]);

  vitejs = pkgs.vitejs.override {
    fetchPnpmDeps = args: pkgs.fetchPnpmDeps (args // { pnpm = pkgs.pnpm_10; });
  };
in
{
  home.packages = [
    pkgs.go
    pkgs.rustc
    pkgs.nodejs_22
    pkgs.gcc
    pkgs.libgcc
    pkgs.python3
    pkgs.uv
    luaPackages

    pkgs.cmake
    pkgs.pkg-config
    pkgs.openssl
    pkgs.gnumake
    pkgs.just
    pkgs.devenv
    pkgs.gh
    pkgs.git-crypt
    pkgs.sops
    pkgs.unzip
    pkgs.gore
    pkgs.devbox
    pkgs.bazelisk
    pkgs.opencode
    pkgs.pnpm
    vitejs
    pkgs.lazygit
    pkgs.step-cli
    pkgs.bun
    pkgs.luaPackages.tree-sitter-cli
    pkgs.buildah
    pkgs.podman
    pkgs.ast-grep
    pkgs.jfrog-cli
  ]
  ++ lib.optionals (!config.custom.work.enable) [
    personalCodex
    zellijCodex.resume
  ];

  home.file.".codex/hooks.json" = lib.mkIf (!config.custom.work.enable) {
    text = builtins.toJSON { inherit (zellijCodex) hooks; };
  };
}
