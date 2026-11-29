{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.custom.vm;
  podman = config.virtualisation.podman;
in
{
  options.custom.vm = {
    podman.enable = lib.mkEnableOption "podman";
    docker.enable = lib.mkEnableOption "Docker";
    libvirtd.enable = lib.mkEnableOption "libvirtd";
  };

  config = {
    environment.systemPackages =
      lib.optional (cfg.podman.enable || cfg.docker.enable) pkgs.docker-compose
      ++ lib.optional cfg.libvirtd.enable pkgs.virtio-win;
    environment.variables.DOCKER_HOST = lib.mkIf (
      cfg.podman.enable && !cfg.docker.enable
    ) "unix://\${XDG_RUNTIME_DIR:-/run}/podman/podman.sock";

    virtualisation = {
      podman = {
        enable = cfg.podman.enable;
        autoPrune.enable = lib.mkDefault true;
        dockerCompat = false;
        defaultNetwork.settings.dns_enabled = true;
      };
      containers.containersConf.settings.engine = lib.mkIf cfg.podman.enable {
        compose_providers = [ (lib.getExe pkgs.docker-compose) ];
        compose_warning_logs = false;
      };
      docker.enable = cfg.docker.enable;
    };

    systemd.user = lib.mkIf (podman.enable && podman.autoPrune.enable) {
      services.podman-prune = {
        description = "Prune rootless podman resources";
        serviceConfig.Type = "oneshot";
        script = "${lib.getExe podman.package} system prune -f ${lib.escapeShellArgs podman.autoPrune.flags}";
        startAt = podman.autoPrune.dates;
      };
      timers.podman-prune.timerConfig = {
        Persistent = true;
        RandomizedDelaySec = 1800;
      };
    };

    virtualisation = {
      libvirtd = {
        enable = cfg.libvirtd.enable;
        qemu = {
          swtpm.enable = true;
          vhostUserPackages = [ pkgs.virtiofsd ];
        };
      };
    };
  };

}
