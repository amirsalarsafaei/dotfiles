# franksalar

Exit node for the Iran relay `irVpsPowRoot`. NixOS; IPv4 `89.117.152.123`, SSH as root
on port 2222 (`franksalarRoot`). Extra IPv6 on `ens3`: `2a09:e683:7:32::a/b/c/d`.

## Host

`hosts/franksalar/configuration.nix` holds host settings; `private/hosts/franksalar/`
holds xray, nginx vhosts/TLS, ACME, and the relay edge origins. xray runs as a NixOS
service (26.11.9); the relay reaches the edge/XHTTP paths through Cloudflare and also
directly over `::b/::c/::d`.

Docker is enabled and `services.amirsalarsafaei-com` is disabled: the site runs in
containers.

## Site

The stack lives in `/etc/amirsalarsafaei-com/compose.prod.yaml`:

- images `ghcr.io/amirsalarsafaei/amirsalarsafaei-com/{backend,frontend,tuissh}`
- `.env` (root-only) holds the DB/auth/Spotify values
- Postgres 17 volume; uploads bind-mounted from `/var/lib/amirsalarsafaei-com/uploads`;
  the tuissh SSH host key from `/var/lib/amirsalarsafaei-com-ssh`
- ports: backend `127.0.0.1:8000/3001`, frontend `127.0.0.1:3000`, tuissh
  `0.0.0.0:22` and `127.0.0.1:2223`; the nginx vhosts in `private/hosts/franksalar/`
  proxy to them.

Update: merge the site repo PR, wait for the GHCR images, update the image tags in the
compose file, then `docker-compose pull && docker-compose up -d` in that directory. The
site's NixOS module is only evaluated for its options now; no site packages are built on
the host.

## Building the host

Build on the target; never on the laptop. Rsync `~/personal/dotfiles/nixos/` to
`franksalarRoot:/etc/dotfiles/nixos/` (exclude `.git`, `node_modules`, `.claude`,
`.agents`, `.codex`, `.mypy_cache`, `result*`), then on the target:

```sh
cd /etc/dotfiles/nixos
nixos-rebuild switch --flake path:/etc/dotfiles/nixos#franksalar --accept-flake-config --keep-going
```

Use `path:`; the target tree is a plain copy. For a site revision not in the lock, add
`--override-input amirsalarsafaei-com path:/etc/dotfiles/site-<rev>`.

Cachix `amirsalarsafaei-com` is public and scoped to franksalar through `nix.settings`
in the host config; the site CI pushes to it.

## Relay direct outbounds

The relay config has `x-direct-b/c/d` to the exit's `::b/::c/::d`, included in the
balancer and observatory. Revert with
`bash /root/xray-reliability-2026-12-03/rollback-4-direct.sh`; the binary revert is
`rollback-2-binary.sh`.

## Rollback

- Host: `nixos-rebuild switch --rollback` (the previous generation restores the native
  site; stop the containers first with
  `docker-compose -f /etc/amirsalarsafaei-com/compose.prod.yaml down`).
- Site data: `/root/site-migration-backup-2026-12-03` (DB dumps, uploads, SSH key),
  `final.dump`, and the compose `pgdata` volume.
- Relay config/binary: `/root/xray-reliability-2026-12-03`.

## Notes

- The `huntedhouse` decoy lives in `/etc/huntedhouse` (manual, not flake-managed); its
  `node_modules/ws` is installed there.
- Rotate the Spotify credentials exposed during the migration, update `.env`, and
  restart the backend.
- The old native frontend build directory and Postgres data remain for rollback.
