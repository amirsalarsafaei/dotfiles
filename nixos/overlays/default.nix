{ nixpkgs-stable, nixpkgsConfig }:
[
  (import ./stable-packages.nix { inherit nixpkgs-stable nixpkgsConfig; })
  (import ./ghostty.nix)
  (import ./local-packages.nix)
]
