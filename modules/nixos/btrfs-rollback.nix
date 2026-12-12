{
  config,
  lib,
  utils,
  ...
}:
let
  cfg = config.custom.btrfsRollback;
  deviceUnit = "${utils.escapeSystemdPath cfg.device}.device";
  subvolName = lib.types.strMatching "[A-Za-z0-9._@-]+";
in
{
  options.custom.btrfsRollback = {
    enable = lib.mkEnableOption "replacing a btrfs subvolume with a fresh snapshot of a blank one on every boot, in the systemd initrd";
    device = lib.mkOption {
      type = lib.types.str;
      example = "/dev/mapper/cryptroot";
      description = "Block device of the btrfs filesystem.";
    };
    subvolume = lib.mkOption {
      type = subvolName;
      example = "root";
      description = "Subvolume to replace, relative to the top level.";
    };
    blankSnapshot = lib.mkOption {
      type = subvolName;
      example = "root-blank";
      description = "Subvolume the replacement is snapshotted from, relative to the top level.";
    };
  };

  config = lib.mkIf cfg.enable {
    boot.initrd.systemd.services.rollback = {
      description = "Rollback root to blank snapshot";
      wantedBy = [ "initrd.target" ];
      requires = [ deviceUnit ];
      # resuming a hibernation image needs the untouched root, so roll back only after
      after = [
        deviceUnit
        "systemd-hibernate-resume.service"
      ];
      before = [ "sysroot.mount" ];
      unitConfig.DefaultDependencies = "no";
      serviceConfig.Type = "oneshot";
      script = ''
        set -euo pipefail
        mnt=$(mktemp -d)
        mount -t btrfs -o subvol=/ ${lib.escapeShellArg cfg.device} "$mnt"
        trap 'umount "$mnt"; rmdir "$mnt"' EXIT

        for leftover in ${cfg.subvolume}-new ${cfg.subvolume}-old; do
          if [ -e "$mnt/$leftover" ]; then
            btrfs subvolume delete --recursive "$mnt/$leftover"
          fi
        done

        btrfs subvolume snapshot "$mnt/${cfg.blankSnapshot}" "$mnt/${cfg.subvolume}-new"
        if [ -e "$mnt/${cfg.subvolume}" ]; then
          mv "$mnt/${cfg.subvolume}" "$mnt/${cfg.subvolume}-old"
        fi
        mv "$mnt/${cfg.subvolume}-new" "$mnt/${cfg.subvolume}"

        if [ -e "$mnt/${cfg.subvolume}-old" ]; then
          btrfs subvolume delete --recursive "$mnt/${cfg.subvolume}-old"
        fi
      '';
    };
  };
}
