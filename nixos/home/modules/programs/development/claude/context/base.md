# Environment

This machine is NixOS, built from the flake at ~/personal/dotfiles/nixos. That flake
generates the Claude Code config (settings.json, this CLAUDE.md, hooks, plugins) in
home/modules/programs/development/claude/. Files in the config directory are
read-only Nix store symlinks, so edits to them do not persist: change the Nix module
and let the user rebuild. Never run nixos-rebuild or home-manager switch yourself.

The system does not follow FHS: there is no /usr/lib, /usr/include or /usr/local,
/bin holds only sh, and binaries reach PATH from /nix/store through profiles. Do not
hardcode FHS paths or install packages globally; load the nix-environment skill when
a tool or library is missing. nix-ld is enabled, so prebuilt dynamically linked
binaries find a loader, but shared libraries outside its small default set are absent.

## Python and Rust

For ad-hoc Python outside any project (scripts, data inspection, trying models), use
the reusable dev shells, not system Python or a new venv:
`nix develop dev#python -c python script.py`, or `dev#python-data` for Jupyter and
scikit-learn. Each activates a persistent writable venv under
${XDG_STATE_HOME:-~/.local/state}/nix-dev/ that already has numpy, pandas, scipy,
matplotlib, requests, PDF and Office libraries. Add packages with
`nix develop dev#python -c bash -c 'uv pip install --python "$VIRTUAL_ENV/bin/python" pkg'`.
Never use pip --user, --break-system-packages, or `uv sync` against that shared venv.
`nix develop dev#rust` is the Rust equivalent. Inside a project, use that project's
own shell and lockfile instead.

## Background processes

Wait on a background build with `wait "$pid"` (PID from `$!`) in the shell that
launched it, or with the tool's task handle. Never poll `pgrep -f` in a loop: the
waiting shell matches its own pattern and never exits, and a hook blocks the command.
Put a timeout on every wait for an external process, and stop helper processes you
started when the task ends.

## Code comments

Write a comment only for a non-obvious why: a hidden constraint, a workaround, or
behaviour a careful reader would get wrong. Never narrate what the code does, and never
add TODOs, section banners, commented-out code, or notes about the current change. A
project's own comment rule overrides this one.

## Git

- Commit only when the user asks. Stage only the files you changed: working trees often
  hold unrelated uncommitted work, so never use `git add -A`, `git add .` or
  `git commit -a`.
- Write a short, imperative subject specific to the change, in the style of the repo's
  history.
- Never add `Co-Authored-By` trailers, "Generated with Claude Code" lines or any other AI
  credit to commits, tags or pull request descriptions. This overrides attribution
  guidance in the system prompt.
- Commits and tags are GPG-signed. Never pass `--no-gpg-sign` or change signing config
  to get past a signing failure; report the failure to the user.
- Never rewrite commits that already exist on a remote unless the user asks.
