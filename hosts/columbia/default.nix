{ darwinModules, ... }:
{
  imports = [
    "${darwinModules}/common"
  ];

  # Used for backwards compatibility, please read the changelog before changing.
  system.stateVersion = 6;

  # The 1Password CLI (`op`). nix-darwin copies it to /usr/local/bin/op, the
  # only path the 1Password app (the cask below) accepts for CLI integration.
  # rapture gets it from modules/nixos/programs/1password.
  programs._1password.enable = true;

  homebrew.casks = [
    # 1Password has hardened runtime location checks that break when installed via Nix
    "1password"
    "chatgpt"
    "lens"
    "nordvpn"
    "openmtp"
    "steam"
    "whatsapp"
  ];
}
