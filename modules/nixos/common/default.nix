{
  inputs,
  outputs,
  lib,
  config,
  userConfig,
  hostname,
  pkgs,
  ...
}:
{
  imports = [
    "${inputs.self}/modules/common"
    "${inputs.self}/modules/nixos/programs/1password"
    "${inputs.self}/modules/nixos/programs/chrome"
    "${inputs.self}/modules/nixos/programs/tailscale"
    "${inputs.self}/modules/nixos/programs/nordvpn"
    inputs.home-manager.nixosModules.home-manager
    inputs.stylix.nixosModules.stylix
  ];

  # Register flake inputs for nix commands
  nix.registry = lib.mapAttrs (_: flake: { inherit flake; }) (
    lib.filterAttrs (_: lib.isType "flake") inputs
  );

  # Add inputs to legacy channels
  nix.nixPath = [ "/etc/nix/path" ];

  # Flakes only: drop nix-channel so a stale root channel can never shadow the
  # pinned nixpkgs above. The switch warns about any leftover channel dirs.
  nix.channel.enable = false;

  # Its database comes from the (now disabled) root channel. nix-index, set up
  # in home-manager, replaces it.
  programs.command-not-found.enable = false;

  # Builds yield to anything interactive, so a rebuild in the background does
  # not stutter the desktop or a game.
  nix.daemonCPUSchedPolicy = "idle";
  nix.daemonIOSchedClass = "idle";

  # Store hardlinking is enabled in modules/common; NixOS defaults it to daily,
  # match nix-darwin's weekly run and the nh cleanup below.
  nix.optimise.dates = [ "weekly" ];
  environment.etc = lib.mapAttrs' (name: value: {
    name = "nix/path/${name}";
    value.source = value.flake;
  }) config.nix.registry;

  # Boot settings
  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
    consoleLogLevel = 0;
    kernelParams = [
      "quiet"
      "splash"
      "rd.udev.log_level=3"
    ];
    loader.efi.canTouchEfiVariables = true;
    loader.systemd-boot.enable = true;
    # The menu editor lets anyone at the keyboard append init=/bin/sh.
    loader.systemd-boot.editor = false;
    # Long enough to survive a slow DP/HDMI handshake — a 5s menu can count
    # down entirely while the monitor is still syncing, which reads as "no
    # menu at all". Any key press pauses the countdown.
    loader.timeout = 15;
    plymouth.enable = true;

    # v4l (virtual camera) module settings
    kernelModules = [ "v4l2loopback" ];
    extraModulePackages = with config.boot.kernelPackages; [ v4l2loopback ];
    extraModprobeConfig = ''
      options v4l2loopback exclusive_caps=1 card_label="Virtual Camera"
    '';
  };

  # Networking
  networking.networkmanager.enable = true;

  # Timezone & locale
  time.timeZone = "America/Sao_Paulo";
  i18n.defaultLocale = "en_US.UTF-8";
  i18n.extraLocaleSettings = {
    LC_ADDRESS = "pt_BR.UTF-8";
    LC_IDENTIFICATION = "pt_BR.UTF-8";
    LC_MEASUREMENT = "pt_BR.UTF-8";
    LC_MONETARY = "pt_BR.UTF-8";
    LC_NAME = "pt_BR.UTF-8";
    LC_NUMERIC = "pt_BR.UTF-8";
    LC_PAPER = "pt_BR.UTF-8";
    LC_TELEPHONE = "pt_BR.UTF-8";
    LC_TIME = "pt_BR.UTF-8";
  };

  # Bluetooth
  hardware.bluetooth = {
    enable = true;
    powerOnBoot = false;
  };

  # PATH configuration
  environment.localBinInPath = true;

  # Disable CUPS printing
  services.printing.enable = false;

  # Firmware updates from LVFS: `fwupdmgr refresh && fwupdmgr update`
  services.fwupd.enable = true;

  # Enable devmon for device management
  services.devmon.enable = true;

  # Enable PipeWire for sound
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
  };

  # User account
  users.users.${userConfig.name} = {
    description = userConfig.fullName;
    extraGroups = [
      "networkmanager"
      "kvm"
      "video"
      "wheel"
    ];
    isNormalUser = true;
    shell = pkgs.fish;

    # Public keys, as published at https://github.com/arthurgeek.keys.
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDxJqH/0NFR9PHgs5BQLfD5t8vcQukblf0DvIzvuf5+Y"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIHCNZvPuY0ibJEJdP/dt2IfL0gkJBnd4I9anjmLNtgap"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJjH9KI15oBOFwb/cz2JLyb1fztt4/YQAgftdCWoqvZq"
    ];

    # Bootstrap password `nixos`, applied only when the account is created, so a
    # later `passwd` is not overwritten. greetd runs a PAM-authenticating
    # greeter, so an account with no password cannot log in at all. Change it on
    # first login: the keys above are the real access path and this hash guards
    # nothing.
    initialHashedPassword = "$y$j9T$ktOy8xBTCaHzPS/Bkl9ZR/$rDUyIrQmhhjMe8Ko0nVGBV/sZ1dYmFuNK2CKLbTm2XC";
  };

  # Passwordless sudo
  security.sudo.wheelNeedsPassword = false;

  # System packages
  environment.systemPackages = with pkgs; [
    gcc # needed for tree-sitter
    gnumake
    killall
    nvme-cli # nvme: SSD model, firmware, health and SMART logs
    pciutils # lspci: what is actually on the PCI bus
    config.services.pipewire.package.jack # pw-jack scopes JACK libraries to the launched app
  ];

  # Keyboard
  services.xserver.xkb = {
    layout = "us";
    variant = "intl";
  };
  console.keyMap = "us-acentos";

  # Fish shell
  programs.zsh.enable = true;

  # Nvidia
  hardware.graphics.enable = true;
  services.xserver.videoDrivers = [ "nvidia" ];
  environment.sessionVariables = {
    # Wayland support in Chromium and Electron based applications
    NIXOS_OZONE_WL = "1";
    XCURSOR_SIZE = "24";
    # Nvidia
    LIBVA_DRIVER_NAME = "nvidia";
    GBM_BACKEND = "nvidia-drm";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
  };

  # Services
  # Keys only. The bootstrap password above is public and sudo needs none, so
  # password auth here would be root for anyone who can reach port 22.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # Let systemd-oomd watch the user session too, so a runaway build or browser
  # is killed under memory pressure before the desktop grinds through swap.
  systemd.oomd.enableUserSlices = true;

  # A loader at the standard FHS path, so prebuilt dynamic binaries (VS Code
  # remote servers, npm/pip wheels, downloaded CLIs) run unpatched.
  programs.nix-ld.enable = true;

  # The default cap is 10% of the filesystem, up to 4 GiB.
  services.journald.settings.Journal.SystemMaxUse = "1G";
  programs.gnupg.agent = {
    enable = true;
    enableSSHSupport = true;
  };

  # Colours and fonts come from modules/common/theme.nix; these only exist on
  # NixOS.
  stylix = {
    cursor = config.theme.apps.cursor // {
      size = 24;
    };
    icons = config.theme.apps.icons // {
      enable = true;
    };
    # Rendered on a scale-2 output, so effectively 22px on the 4K panel.
    fonts.sizes.applications = 11;
  };

  programs.nh = {
    enable = true;
    clean.enable = true;
    clean.dates = "weekly";
    # --keep-one leaves one gcroot per direnv project, so dev shells survive
    # the sweep instead of rebuilding on next entry.
    clean.extraArgs = "--keep-since 14d --keep 3 --keep-one";
    flake = "/home/${userConfig.name}/nix-config";
  };

  # Fonts configuration
  fonts.packages = with pkgs; [
    nerd-fonts.fira-code
    nerd-fonts.jetbrains-mono
  ];
}
