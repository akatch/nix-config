# Agent-neutral configuration. Each agent module (../claude, ../codex)
# imports this and translates `agents.*` into its own `programs.<agent>`
# options. MCP servers use Home Manager's shared `programs.mcp.servers`.
{
  lib,
  pkgs,
  ...
}: let
  inherit (lib) mkOption types;
in {
  imports = [
    ./commands.nix
    ./context.nix
    ./hooks.nix
    ./permissions.nix
    ./skills.nix
  ];

  options.agents = {
    context = mkOption {
      type = types.lines;
      default = "";
      description = "Global instructions shared by all agents (CLAUDE.md / AGENTS.md).";
    };

    commands = mkOption {
      type = types.attrsOf types.lines;
      default = {};
      description = "Slash commands as markdown with `description` frontmatter; `$1`..`$9` are positional args.";
    };

    skills = mkOption {
      type = types.attrsOf types.lines;
      default = {};
      description = "SKILL.md bodies keyed by skill name.";
    };

    permissions = lib.genAttrs ["allow" "ask" "deny"] (_:
      mkOption {
        type = types.listOf types.str;
        default = [];
        description = ''
          Claude Code permission rules (canonical syntax). Agents without an
          equivalent translate what they can, e.g. Codex `prefix_rule`s.
        '';
      });

    preToolUse = mkOption {
      type = types.listOf (types.submodule {
        options = {
          tools = mkOption {
            type = types.listOf (types.enum ["shell" "edit"]);
            description = "Tool classes the hook applies to, mapped to each agent's tool names.";
          };
          command = mkOption {
            type = types.str;
            description = "Hook command. Must accept both Claude and Codex PreToolUse payloads.";
          };
        };
      });
      default = [];
    };
  };

  config = {
    programs.mcp.enable = true;

    home.packages = with pkgs; [
      herdr
      pre-commit
      uv
    ];
  };
}
