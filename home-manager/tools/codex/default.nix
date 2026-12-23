# Codex adapter for ../agents.
# https://learn.chatgpt.com/docs/config-file/config-reference
{
  config,
  lib,
  ...
}: let
  cfg = config.agents;

  # agents.preToolUse tool classes -> Codex hook matchers. Edits arrive as
  # apply_patch. https://learn.chatgpt.com/docs/hooks
  toolNames = {
    shell = ["Bash"];
    edit = ["apply_patch"];
  };

  # Translate a Claude `Bash(<cmd>)` rule into prefix_rule tokens. Codex
  # matches literal argv prefixes only, so tokens stop at the first glob, and
  # rules that open with a glob (e.g. `Bash(*--help*)`) have no equivalent.
  # https://learn.chatgpt.com/docs/agent-configuration/rules
  prefixTokens = rule: let
    m = builtins.match "Bash\\((.*)\\)" rule;
    words = lib.filter (w: w != "") (lib.splitString " " (builtins.head m));
    take = acc: ws:
      if ws == []
      then acc
      else let
        w = builtins.head ws;
        stem = lib.removeSuffix "*" w;
      in
        if !lib.hasInfix "*" w
        then take (acc ++ [w]) (builtins.tail ws)
        else if stem != "" && !lib.hasInfix "*" stem
        then acc ++ [stem]
        else acc;
  in
    if m == null
    then []
    else take [] words;

  toRules = decision: rules:
    lib.concatMap (r: let
      tokens = prefixTokens r;
    in
      lib.optional (tokens != [])
      "prefix_rule(pattern = ${builtins.toJSON tokens}, decision = \"${decision}\")")
    rules;

  # Claude deny rules here are Read() paths, which the Codex sandbox handles
  # instead; only Bash rules translate.
  rules = lib.unique (
    toRules "allow" cfg.permissions.allow
    ++ toRules "prompt" cfg.permissions.ask
    ++ toRules "forbidden" cfg.permissions.deny
  );

  # Custom prompts are deprecated in favour of skills but still support $1..$9,
  # which the commands rely on. https://learn.chatgpt.com/docs/custom-prompts
  # Mirrors the Home Manager codex module's CODEX_HOME selection.
  codexHome =
    if config.home.preferXdgDirectories
    then "${lib.removePrefix config.home.homeDirectory config.xdg.configHome}/codex"
    else ".codex";
in {
  imports = [../agents];

  programs.codex = {
    enable = true;
    enableMcpIntegration = true;
    # Codex writes project trust into config.toml; a store symlink is read-only.
    mutableSettings = true;

    inherit (cfg) skills;

    context = cfg.context + ''

      # Command approvals

      - When requesting escalated shell permissions, propose a reusable `prefix_rule` for commands with the same operation and risk.
      - Include stable scope arguments such as the subcommand and registry, repository, or resource class. Omit one-off arguments such as a search term, branch, file, or issue number unless they constrain risk.
      - For example, `nix search nixpkgs '^actionlint$'` should request `["nix", "search", "nixpkgs"]`.
    '';

    rules.agents = lib.concatLines rules;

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
      cfg.preToolUse;

    settings = {
      approval_policy = "on-request";
      approvals_reviewer = "auto_review";
      cli_auth_credentials_store = "file";
      hooks.state."${config.home.homeDirectory}/${codexHome}/hooks.json:pre_tool_use:1:0".enabled = true;
      mcp_oauth_credentials_store = "file";
    };
  };

  home.file =
    lib.mapAttrs' (name: text:
      lib.nameValuePair "${codexHome}/prompts/${name}.md" {inherit text;})
    cfg.commands;
}
