{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  # A graphical session picker rather than autologin, so both the Hyprland
  # and niri sessions are selectable. regreet drives greetd's default session
  # (via sway), lists every wayland session it finds in XDG data dirs, and
  # remembers the last user and session on its own.
  #
  # Stylix's ReGreet target expects the default cage command. Apply the same
  # palette and GTK settings directly so the greeter can run under sway.
  stylix.targets.regreet.enable = false;
  services.displayManager.regreet =
    let
      inherit (config.stylix) cursor fonts icons;
      dark = config.stylix.polarity == "dark";
    in
    {
      enable = true;
      theme = {
        package = pkgs.adw-gtk3;
        name = "adw-gtk3";
      };
      font = { inherit (fonts.sansSerif) name package; };
      cursorTheme = { inherit (cursor) name package; };
      iconTheme = {
        inherit (icons) package;
        name = if dark then icons.dark else icons.light;
      };
      settings.GTK.application_prefer_dark_theme = dark;
      settings.background.fit = "Cover";
      extraCss =
        (config.lib.stylix.colors {
          template = builtins.readFile "${inputs.stylix}/modules/regreet/gtk.css.mustache";
          extension = ".css";
        }).outPath;
    };

  # cage renders regreet unreadably small on a 4K panel and has no scale
  # option — it always hands the client a scale-1 output. GDK_SCALE does not
  # rescue it: regreet is GTK4, and GTK4's wayland backend ignores that
  # variable (a GTK4 client under cage renders byte-identically with and
  # without it). Only the compositor can set the scale, so run the greeter
  # under sway, which can. This restates the regreet module's own (mkDefault)
  # command with sway in cage's place.
  services.greetd.settings.default_session.command =
    let
      greeterSway = pkgs.writeText "greetd-sway.conf" ''
        output * scale 2

        # No Xwayland client can reach the greeter, so skip the server.
        xwayland disable

        # regreet is the whole session: when it exits, tear sway down so greetd
        # moves on to the session the user picked.
        exec "${lib.getExe config.services.displayManager.regreet.package}; ${pkgs.sway}/bin/swaymsg exit"
      '';
    in
    lib.concatStringsSep " " [
      "${pkgs.dbus}/bin/dbus-run-session"
      (lib.getExe pkgs.sway)
      "--config"
      "${greeterSway}"
    ];

  # The hyprland package ships hyprland-uwsm.desktop alongside its regular
  # session entry; with uwsm not installed that entry is dead on arrival, and
  # greeters list it anyway (TryExec= is widely ignored). Session lists are
  # aggregated from sessionPackages, so offer a one-file wrapper instead of
  # the full package — hyprland itself stays pristine and binary-cached.
  # mkForce replaces the whole list, so niri's entry is restated here.
  services.displayManager.sessionPackages =
    let
      hyprlandSessionOnly =
        pkgs.runCommand "hyprland-session-entry" { passthru.providedSessions = [ "hyprland" ]; }
          ''
            mkdir -p $out/share/wayland-sessions
            ln -s ${config.programs.hyprland.package}/share/wayland-sessions/hyprland.desktop \
              $out/share/wayland-sessions/hyprland.desktop
          '';
    in
    lib.mkForce [
      hyprlandSessionOnly
      config.programs.niri.package
    ];

  # Enable CPU Power profiles support
  services.power-profiles-daemon.enable = true;

  # A short power-key press suspends instead of powering off — a press aimed
  # at waking a black screen must not be able to shut the machine down.
  # Holding it long still powers off.
  services.logind.settings.Login.HandlePowerKey = "suspend";

  # GTK4 defaults to its wayland IM context, which forwards key events to the
  # compositor over text-input-v3. No input method is connected there, so dead
  # keys are swallowed whole: on us-intl, ' and " emit dead_acute and
  # dead_diaeresis, compose with nothing, and neither the accented letter nor
  # the bare character ever arrives — verified by synthesising the keystrokes
  # and reading back " a " where "'á\"" was typed. The simple IM context
  # composes in-process, which restores both.
  environment.sessionVariables.GTK_IM_MODULE = "gtk-im-context-simple";

  # gnome-keyring's login keyring is encrypted with the password in force
  # when it was created; without this, `passwd` changes the login password but
  # not the keyring's, and auto-unlock silently breaks from then on.
  security.pam.services.passwd.enableGnomeKeyring = true;

  # Enable security services
  services.gnome.gnome-keyring.enable = true;
  security.polkit.enable = true;

  # Portal (screen sharing, file dialogs)
  xdg.portal = {
    enable = true;
    extraPortals = [ pkgs.xdg-desktop-portal-gnome ];
  };

  # Cross-device file drops, AirDrop-style.
  programs.localsend = {
    enable = true;
    openFirewall = true;
  };

  # Common packages for Wayland compositors
  environment.systemPackages = with pkgs; [
    # GNOME apps
    file-roller # archive manager
    gnome-calculator
    gnome-text-editor
    evince # PDF viewer
    imv # image viewer
    nautilus # file manager
    sushi # nautilus spacebar preview
    ffmpegthumbnailer # video thumbnails in nautilus
    gnome-disk-utility
    seahorse # keyring manager
    mpv # video player

    # Wayland utilities
    gpu-screen-recorder
    grim
    libnotify
    pamixer
    pavucontrol
    slurp
    wl-clipboard
  ];
}
