{
  config,
  lib,
  ...
}: let
  # agents.preToolUse tool classes -> Claude Code tool names.
  toolNames = {
    shell = ["Bash"];
    edit = ["Edit" "Write" "NotebookEdit"];
  };
in {
  programs.claude-code = {
    settings = {
      alwaysThinkingEnabled = false;
      outputStyle = "Concise";
      includeCoAuthoredBy = false;

      inherit (config.agents) permissions;

      hooks.PreToolUse =
        map (h: {
          matcher = lib.concatStringsSep "|" (lib.concatMap (t: toolNames.${t}) h.tools);
          hooks = [
            {
              type = "command";
              inherit (h) command;
            }
          ];
        })
        config.agents.preToolUse;
    };
  };
}
