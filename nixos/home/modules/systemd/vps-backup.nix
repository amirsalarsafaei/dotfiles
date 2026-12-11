{
  config,
  lib,
  pkgs,
  ...
}:
let
  backupScript = pkgs.writeShellApplication {
    name = "backup-vps";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gzip
      pkgs.openssh
    ];
    text = ''
      backup_dir="${config.home.homeDirectory}/backups"
      mkdir -p "$backup_dir"
      out="$backup_dir/vps-dbbackup-$(date '+%Y-%m-%d_%H-%M-%S').sql.gz"
      tmp="$(mktemp "$backup_dir/.vps-dbbackup.XXXXXX")"
      trap 'rm -f "$tmp"' EXIT
      ssh finRoot "pg_dump -U amirsalarsafaeicom amirsalarsafaeicom" | gzip > "$tmp"
      mv -f "$tmp" "$out"
      trap - EXIT
    '';
  };
in
{
  options.custom.vpsBackup.enable = lib.mkEnableOption "daily VPS PostgreSQL database backup timer";

  config = lib.mkIf config.custom.vpsBackup.enable {
    systemd.user.services."vps-dbbackup" = {
      Unit.Description = "Backup the VPS Postgres Database to local system";
      Service = {
        Type = "oneshot";
        ExecStart = lib.getExe backupScript;
      };
    };

    systemd.user.timers."vps-dbbackup" = {
      Unit.Description = "Periodic daily backup of VPS DB";
      Install.WantedBy = [ "timers.target" ];
      Timer.OnCalendar = "daily";
      Timer.Persistent = true;
    };
  };
}
