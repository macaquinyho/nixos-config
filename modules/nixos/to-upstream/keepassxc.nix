{
  config,
  pkgs,
  lib,
  ...
}:

let
  cfg = config.services.keepassxc;
in
{
  options.services.keepassxc = {
    enable = lib.mkEnableOption "KeePassXC as a user service, which also provides the Secret Service when enabled in its settings";
    package = lib.mkPackageOption pkgs "keepassxc" { };
    database = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "%h/.local/share/keepassxc/Passwords.kdbx";
      description = "Database opened at startup. systemd specifiers such as `%h` are expanded.";
    };
    systemd.target = lib.mkOption {
      type = lib.types.str;
      description = ''
        The systemd target that will automatically start the KeePassXC service.
      '';
      default = "graphical-session.target";
    };
  };
  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ cfg.package ];

    systemd.user.services.keepassxc = {
      unitConfig = {
        Description = "KeePassXC password manager";
        Documentation = "man:keepassxc(1)";
        ConditionEnvironment = "WAYLAND_DISPLAY";
        PartOf = cfg.systemd.target;
        Requisite = cfg.systemd.target;
        After = cfg.systemd.target;
      };

      serviceConfig = {
        Type = "simple";
        ExecStart =
          "${lib.getExe cfg.package}" + lib.optionalString (cfg.database != null) " ${cfg.database}";
        Restart = "on-failure";
      };

      wantedBy = [ cfg.systemd.target ];
    };
  };
}
