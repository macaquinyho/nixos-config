{
  pkgs,
  lib,
  config,
  ...
}:
let
  # MX150
  # deadnix: skip
  gpuIDs = [
    "10de:1d10" # Graphics
  ];
  cfg = config.custom.vfio;

  # B8-rc1 ships an IDD that works on Windows 10 guests, nixpkgs only has B7
  looking-glass-client = pkgs.looking-glass-client.overrideAttrs (old: {
    version = "B8-rc1";
    src = pkgs.fetchFromGitHub {
      owner = "gnif";
      repo = "LookingGlass";
      rev = "B8-rc1";
      hash = "sha256-ropEJC9+Gg85DS9XRuTb2IRGNNmUcA09Sy/cN6DTvZE=";
      fetchSubmodules = true;
    };
    patches = [ ];
    buildInputs = old.buildInputs ++ [
      pkgs.fuse3
      pkgs.libunwind
      pkgs.usbredir
      pkgs.elfutils
      pkgs.libsamplerate
      pkgs.vulkan-headers
      pkgs.vulkan-loader
    ];
    nativeBuildInputs = old.nativeBuildInputs ++ [
      pkgs.glslang
      pkgs.shaderc
    ];
  });
in
{
  options.custom.vfio = {
    enable = with lib; mkEnableOption "Configure the machine for VFIO";
    gpuIDs = lib.mkOption { type = with lib.types; types.listOf types.str; };
    devices = lib.mkOption {
      type = with lib; types.listOf (types.strMatching "[0-9a-f]{4}:[0-9a-f]{4}");
      default = [ ];
      example = [
        "10de:1b80"
        "10de:10f0"
      ];
      description = "PCI IDs of devices to bind to vfio-pci";
    };
  };

  config = lib.mkIf (cfg.enable && pkgs.stdenv.hostPlatform.system == "x86_64-linux") {
    boot = {
      initrd.kernelModules = [
        "vfio_pci"
        "vfio"
        "vfio_iommu_type1"

      ];

      kernelParams =
        [ ]
        ++
          lib.optional cfg.enable
            # isolate the GPU
            ("vfio-pci.ids=" + builtins.concatStringsSep "," cfg.devices);
    };

    # let unused passthrough devices runtime suspend (D3cold on laptops), PCI defaults to "on"
    services.udev.extraRules = lib.concatMapStrings (
      id:
      let
        ids = lib.splitString ":" id;
      in
      ''
        ACTION=="add", SUBSYSTEM=="pci", ATTR{vendor}=="0x${builtins.elemAt ids 0}", ATTR{device}=="0x${builtins.elemAt ids 1}", ATTR{power/control}="auto"
      ''
    ) cfg.devices;

    hardware.graphics.enable = true;
    virtualisation.spiceUSBRedirection.enable = true;
    systemd.tmpfiles.rules = [ "f /dev/shm/looking-glass 0660 arnau libvirtd -" ];

    environment.systemPackages = [ looking-glass-client ];
  };
}
