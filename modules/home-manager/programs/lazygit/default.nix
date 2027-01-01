{ pkgs, ... }:

{
  programs.lazygit = {
    enable = true;

    settings = {
      gui.nerdFontsVersion = "3";

      git = {
        diffRenderers = [
          { command = "delta --features 'default decorations' --paging=never"; }
          {
            type = "extDiff";
            command = "difft --color=always --context={{diffContext}}";
          }
        ];
        branchLogs = [
          { customLogCommand = "git log --color=always {{branchName}} --"; }
          { }
        ];
        commit.signOff = true;
        parseEmoji = true;
        allBranchesLogs = [
          { customLogCommand = "git log --all --color=always"; }
          { }
        ];
      };

      os = {
        open = if pkgs.stdenv.hostPlatform.isDarwin then "open {{filename}}" else "xdg-open {{filename}}";
        editPreset = "hx";
      };
    };
  };
}
