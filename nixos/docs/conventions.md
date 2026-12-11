# Project Layout, Option, and Code Conventions

All new NixOS, Home Manager, package, and devShell changes in this repository must follow these standards.

## 1. Project Layout and Ownership

| Directory / File | Owns | Must Not Contain |
| --- | --- | --- |
| `flake.nix` | Flake input pins, `nixConfig`, delegation to `flake/` | Module logic, package definitions |
| `flake/` | Pure Nix builder functions (`default.nix`, `packages.nix`, `*-shell.nix`) | NixOS or Home Manager modules |
| `hosts/default.nix` | Host inventory (system, users, profile names, SOPS flags, extra modules) | Feature configuration |
| `hosts/<host>/` | Hardware config, host-specific services, user overrides | Reusable features shared across hosts |
| `hosts/profiles/` | Thin NixOS role composition (`base`, `desktop`, `server`) | Feature implementation, work/personal conditionals |
| `modules/` | Reusable NixOS feature modules | Host-specific values, private work details |
| `home/profiles/` | Thin Home Manager role composition (`base`, `shell`, `editor`, `dev`, `theme`, `desktop`, `server`, `full`) | Feature implementation, large lists, conditional wiring |
| `home/modules/` | Reusable Home Manager feature modules, themes, services, and flat package lists | Private work details, `personal`/`work` coupling |
| `lib/` | Pure helper libraries (e.g. systemd hardening, theme helpers, power-profile types) | Stateful config or side effects |
| `pkgs/` | Standalone derivations and fetched assets (`callPackage`-compatible) | Home Manager or NixOS `config` dependencies |
| `overlays/` | Intentional package-set overrides (`final` / `prev`) | Unrelated module configuration |
| `private/work/` | Git-crypt-encrypted work modules, scripts, endpoints, tool names, and overrides | Public reusable abstractions |
| `secrets/` | SOPS-encrypted secret files | Plaintext credentials |

## 2. Profile vs. Module Boundaries

- **Profiles stay thin**: A profile (`hosts/profiles/*.nix`, `home/profiles/*.nix`) should only declare `imports` and simple `lib.mkDefault` role toggles (for example `custom.neovim.enable = lib.mkDefault true;`).
- **Modules own their defaults and data**: Default catalogs, package lists, and feature-internal wiring belong in the feature module, not in the importing profile.
- **Explicit imports**: Never auto-import every `.nix` file in a directory. List imports explicitly so evaluation and ownership remain traceable.
- **Preserve host boundaries**: Desktop hosts (`g14`, `t14`) compose NixOS `base` + `desktop` and Home Manager `full`; `franksalar` composes `base` + `server`; `orangepi` composes Home Manager `base` + `shell` + `editor`.

## 3. Option Design Standards

### General options only
- Feature modules must expose **general, capability-oriented options** under `options.custom.<feature>.*` (for example `custom.antigravity.enable`, `custom.codex.enable`, `custom.ciscoJabber.enable`, `custom.vpsBackup.enable`, `custom.atuin.autoSync`, `custom.git.defaultUser.enable`, `custom.packages.media.enable`).
- **Never couple general feature modules to `personal` or `work` flags**. Do not check `config.custom.personal.enable`, `config.custom.work.enable`, or `config.custom.host.isWork` inside general feature modules, package lists, or shared profiles.
- Role-specific overlays (`modules/work.nix`, `modules/personal.nix`, `hosts/<host>/configuration.nix`) select general options explicitly rather than pushing role checks down into feature implementations.

### Option structure and typing
- Always declare typed options with `lib.mkOption` or `lib.mkEnableOption` and a clear `description`.
- Use `lib.mkEnableOption` for opt-in features (defaults to `false`). Use `lib.mkOption { type = lib.types.bool; default = true; ... }` only when a module imported by a profile should be on by default and individually disableable.
- Mark cross-module computed outputs `internal = true; readOnly = true;`.
- Use `assertions` in the owning module to enforce invariants (for example requiring `virtualisation.docker.enable` or `custom.work.enable` when an incompatible combination is selected).
- Avoid dead or speculative options (such as unused `extraPackages` escape hatches in flat package files). Add an option only when at least one consumer needs independent selection.

### Priority and merging
- Module defaults use option `default = ...`.
- Profiles set role policy with `lib.mkDefault`.
- Hosts, users, and role overlays (`modules/work.nix`, `hosts/<host>/configuration.nix`) use normal priority to override profile defaults.
- Reserve `lib.mkForce` for genuine conflicts (such as overriding NixOS defaults in specialisations or enforcing `nix.settings.trusted-users` on work machines).
- Use `lib.mkIf` and `lib.mkMerge` for conditional module definitions; never use `//` to merge module `config` blocks.

## 4. Private Files and Obscurity Standards

- **Zero private identifiers in public files**: Public files under `flake/`, `hosts/`, `modules/`, `home/`, `pkgs/`, `lib/`, and `docs/` must never contain company names, internal domains, internal tool or plugin names, internal model IDs, internal MCP URLs, or work-specific paths.
- **Generic hooks in public, concrete values in `private/work/`**: When a public module needs to support a work-specific integration (path guard, local plugin marketplace, extra allow permissions, extra MCP endpoint, context snippet, or custom model), expose a **generic, neutrally named option** in the public module (defaulting to empty/disabled) and populate all concrete values exclusively in `private/work/`.
- **Work-only packages and services live in `private/work/`**: Do not gate work-only packages inside public package lists (`home/modules/packages/*.nix`). Install them from `private/work/home.nix` or `private/work/system.nix`.
- **Verify encryption before staging**: Confirm every new file under `private/work/` is matched by `.gitattributes` (`git check-attr filter diff -- private/work/<file>`) and encrypted (`git-crypt status`). Use neutral filenames because `git-crypt` does not encrypt filenames.
- **Secrets stay out of the Nix store**: Never embed credentials or tokens in Nix strings, `writeText`, or generated store configs. Load them at runtime from SOPS-managed paths or the host keyring.

## 5. DevShells and Packages

- **Parameterize by data, not role booleans**: Shell builders in `flake/*-shell.nix` and environment helpers in `pkgs/` should accept explicit parameters (`name`, `extraPackages`) rather than bespoke boolean flags (`dataScience ? false`) that hardcode variant names and package lists inside the builder.
- **Standalone derivations in `pkgs/`**: Every fetched asset or custom derivation with a pinned hash lives in its own file under `pkgs/`, accepts explicit dependencies via `callPackage`, has one hash per exposed output, and is exported in `flake/packages.nix` for `nix-update`.

## 6. Code Conventions and Verification

- **No comments**: Never add comments of any kind in any file. Leave existing comments untouched unless explicitly asked to change them.
- **Formatting**: Two-space indentation, formatted with `nixfmt`.
- **Store paths and quoting**: Resolve executables with `lib.getExe` / `lib.getExe'`. Escape shell arguments with `lib.escapeShellArg`. Prefer `pkgs.writeShellApplication` over raw `writeShellScriptBin` so `runtimeInputs` and ShellCheck are enforced.
- **Prefer declarative modules**: Use upstream `programs.*` and `services.*` options instead of handwritten config files or activation scripts whenever available.
- **Never bump state versions**: Do not change `system.stateVersion` or `home.stateVersion` during refactors or upgrades.
- **Local verification**: Before finishing any change, run on all modified files:
  ```sh
  nixfmt --check <changed-files>
  nix-instantiate --parse <file> > /dev/null
  statix check <changed-dirs>
  git diff --check
  ```
