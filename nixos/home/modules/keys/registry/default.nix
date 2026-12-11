{
  lib,
  keysLib,
  cmd,
}:
{
  hyprland = import ./hyprland.nix { inherit lib keysLib cmd; };
  tmux = import ./tmux.nix { inherit lib keysLib cmd; };
  zellij = import ./zellij.nix { inherit lib keysLib; };
  ghostty = import ./ghostty.nix { inherit keysLib; };
  zsh = import ./zsh.nix { inherit keysLib; };
}
