
{
  agents = {
    skills = {
      nix-run = ''
        ---
        name: nix-run
        description: Run a CLI tool that is not installed by finding it in nixpkgs and invoking it with `nix run`. Use whenever a needed command is missing (command not found), or before suggesting the user install anything with brew, npm -g, pip, cargo install, or go install. Also use when asked to run a one-off tool, try a tool without installing it, or find the nixpkgs attribute for a program.
        ---

        # Run Tools From nixpkgs

        This machine is managed declaratively with nix. Do not install software imperatively.
        When a tool is missing, locate it in nixpkgs and run it with `nix run`.

        ## Task

        1. Check whether the command already exists: `command -v <tool>`. If it does, just use it.
        2. Find the nixpkgs attribute name. The attribute is often, but not always, the
           command name.
           - `nix search nixpkgs <tool>` — searches attribute names and descriptions.
           - If that is ambiguous or empty, search by the binary the package installs at
             <https://search.nixos.org/packages> and confirm the attribute there.
        3. Run it: `nix run nixpkgs#<attr> -- <args>`
           - Everything after `--` is passed to the program, not to nix.
           - With no `--`, nix will try to interpret the flags itself.
        4. If the attribute's default app is not the binary you want, use the package's
           store path instead: `nix shell nixpkgs#<attr> --command <binary> <args>`.
        5. Report the exact command you ran, and note that the tool was run ephemerally
           and is not installed.

        ## Rules

        - Never run `brew install`, `npm install -g`, `pip install`, `cargo install`, or
          `go install`. Those escape the nix configuration.
        - Never edit files under ~/.nix-profile or run `nix profile install` without asking.
        - Prefer `nix run` for one-off invocations. It fetches into the store and leaves no
          imperative state.
        - Prefer `nix shell nixpkgs#<attr> --command ...` when a single invocation needs
          several binaries from the package, or when the package's default app is wrong.
        - Verify the attribute exists before running: an unfree or renamed package will fail
          with a confusing error. `nix search nixpkgs ^<attr>$` confirms an exact match.
        - For unfree packages, add `--impure` with `NIXPKGS_ALLOW_UNFREE=1`, and say so
          explicitly rather than doing it silently.
        - Pin nothing by default. `nixpkgs#<attr>` follows the registry entry; only pin a
          specific revision if the user asks for reproducibility.
        - Do not guess an attribute name. If `nix search` finds nothing, say so and ask,
          rather than inventing a plausible attribute.
        - If the tool will be needed repeatedly, mention that it belongs in
          `home.packages` in this repo, but do not add it without being asked.

        ## Reference

        - `nix run` — <https://nix.dev/manual/nix/stable/command-ref/new-cli/nix3-run>
        - `nix shell` — <https://nix.dev/manual/nix/stable/command-ref/new-cli/nix3-shell>
        - `nix search` — <https://nix.dev/manual/nix/stable/command-ref/new-cli/nix3-search>
        - Package search — <https://search.nixos.org/packages>
        - Ad hoc environments — <https://nix.dev/tutorials/first-steps/ad-hoc-shell-environments.html>
      '';
      save-note = ''
        ---
        description: Save the previous response as a Zettelkasten note
        ---

        ## Task

        Save the previous response using Zettelkasten conventions

        ## Rules

        - Save notes in ~/Documents/Notes
        - Use a timestamp based filename with the pattern YYYYMMDDHHmmss.md
        - Include the prompt in the note
        - The body of the note must contain the exact text of the response
        - Use YAML front matter
        - Always include title, date, and appropriate tags in the front matter
        - Date frontmatter must use the format YYYY-MM-DD HH:mm
        - Always include the 'claude' tag
        - When linking to other notes, use the note title as the link text (eg [My Cool Note](20260430125026.md), not [[20260430125026]])
      '';

      commit-msg = ''
        ---
        description: Propose a meaningful conventional commits style commit message
        ---

        ## Task

        Based on the currently staged changes, generate a concise commit message using conventional commits style.

        ## Rules

        - Do not include yourself as the author in commit messages
        - Don't mention code by, authored by or anything by Claude Code, AI Agent etc.
        - Don't include me as coauthor
        - Follow the pattern of existing commits
        - Use simple language
        - Include only major and meaningful changes
        - Don't need to be exhaustive and capture every last detail
        - Avoid enumerating meaningless metrics like lines of code, number of tests etc
        - For single commit PRs, its sufficient to create the PR with `gh pr create --fill` reusing the commit's message
        - Avoid using emojis and check marks etc in messages
      '';

      pr-review = ''
        ---
        description: Address pull request review comments
        ---

        # PR Review Response

        ## Task

        Address comments on the provided GitHub pull request

        ## Rules

        - Read each comment and list them before changing code
        - Make ONLY the minimal change requested in each comment
        - Do NOT make unrelated improvements or add options not requested
        - Do NOT post replies to GitHub - output suggested replies as text for the user to post
        - After changes, run all tests, linters, and pre-commit hooks
        - Show a summary of files changed and ask before committing
        '';

      new-worktree = ''
        ---
        description: Create a git worktree + ab/ branch for a task, following the worktrees/ convention
        ---

        # New Worktree For Task

        Create a new worktree and branch for a task named: **$1**

        ## Rules

        - Derive names from the task name `$1`:
          - Worktree dir: `worktrees/$1` (relative to the repo root; NO `ab/` prefix)
          - Branch: `ab/$1` (WITH the `ab/` prefix)
        - Determine the repo root with `git rev-parse --show-toplevel` and build an
          absolute worktree path. Never `cd`; use `git -C <repo-root>` for all git calls.
        - Base the branch on the up-to-date default branch:
          - `git -C <repo-root> fetch origin`
          - `git -C <repo-root> worktree add <repo-root>/worktrees/$1 -b ab/$1 origin/main`
            (use the actual default branch if it is not `main`)
        - After creation, confirm with `git -C <repo-root> worktree list` and report the
          absolute worktree path so it can be used with `/in-worktree`.
        - Do NOT edit any files or start work; only create the worktree.
      '';

      in-worktree = ''
        ---
        description: Run a command scoped to a worktree path without cd prompts
        ---

        # Run In Worktree

        Run a command inside a worktree without changing the shell's working directory.

        **Worktree:** `$1`
        **Command:** `$2`

        ## Rules

        - Resolve `$1` to an absolute path. If it is a bare name, treat it as
          `<repo-root>/worktrees/$1`.
        - Never use a bare `cd`.
          - For git operations, use `git -C "<abs-worktree>" ...`.
          - For build/test, prefer the repo's already-allowlisted Makefile targets
            (e.g. `make -C "<abs-worktree>" build`, `make -C "<abs-worktree>" test`)
            over a `cd && go ...` subshell, so no permission prompt is triggered.
        - Report the command's output and exit status. Do not modify files unless `$2`
          itself does so.
      '';

      update-nix-config = ''
        ---
        description: Update the agent configuration settings
        ---

        # Update Agent Configuration

        Make changes to agent permissions, skills, or other global configuration parameters.

        ## Rules

        - Shared, agent-neutral configuration lives in ~/code/github.com/akatch/nix-config/home-manager/tools/agents
          and is set through `agents.*` options; prefer it over agent-specific files
          - `default.nix` — declares the `agents.*` options, shared `home.packages`, and imports the files below
          - `context.nix` — `agents.context`, the shared global instructions
          - `commands.nix` — `agents.commands`, slash commands, each a nix `'''` string keyed by command name
          - `skills.nix` — `agents.skills`, skill definitions
          - `permissions.nix` — `agents.permissions.allow` / `ask` / `deny` in Claude Code rule
            syntax. All permission changes go here. Codex gets the `Bash(...)` rules as `prefix_rule`s.
          - `hooks.nix` — `agents.preToolUse` guard scripts; they must handle both Claude and
            Codex (`apply_patch`) payloads
        - Shared MCP servers go in `programs.mcp.servers`; use per-agent files only when auth differs
        - Agent adapters translate `agents.*` into each tool's options:
          - `tools/claude/` — `settings.nix` (output style, thinking mode, hook mapping),
            `mcp-servers.nix`, `default.nix` (Claude-only context)
          - `tools/codex/default.nix` — rules, hooks, prompts, Codex-only MCP auth
        - MCP tool permissions are prefixed `mcp__<server>__<tool>`, where `<server>` is the
          server's registered name. The same upstream (e.g. Glean) can appear under several
          names, and each needs its own allow entry.
        - Skill bodies are nix `'''` strings: a literal `'''` or `''${` inside one breaks the build.
          Escape a literal two-quote sequence as three quotes, and a literal dollar-brace as
          `''${`. Always check with `nix-instantiate --parse <file>` after editing.
        - Never edit ~/.claude directly — it is generated from this repo and changes there are lost
          on the next rebuild.
        - After editing, report that a rebuild (`home-manager switch`) is needed to apply it. Do not
          run the rebuild or commit unless asked.
      '';

      rootcause-pd = ''
        ---
        description: Root cause a PagerDuty incident from telemetry and put a concise summary on the clipboard
        ---

        # Root Cause PagerDuty Incident

        Root cause PagerDuty incident **$1** using observability data, then draft a summary for the incident and copy it to the clipboard.

        ## Task

        1. Pull the incident with the PagerDuty MCP server (`get_incident`, then `list_alerts_from_incident`).
           - `list_alerts_from_incident` needs the *incident ID* (eg Q063SMA4HKXRJM), not the incident number. Get it from `get_incident` first.
           - Read the alert's labels and annotations: they carry namespace, pod, cluster, region, the dashboard URL, the runbook URL, and the alert expression in `generator_url`.
        2. Check `get_past_incidents` to see whether this recurs and on what cadence. A daily or hourly repeat means the alert is firing on the tail of a permanent condition, not a new event.
        3. Identify the datasource from the alert's `generator_url` / dashboard URL, then confirm with `list_datasources`. Match the region (VictoriaMetrics US-EAST, US-WEST, EU-SOUTH; Loki US-EAST etc).
        4. Establish the failure mode before theorizing. For a restart or crashloop, go straight to `kube_pod_container_status_last_terminated_reason` for the real kill reason.
           - `last_terminated_reason` is a sticky gauge: it persists long after the event and says nothing about *when*. Before blaming it, confirm the pod name matches the workload you're chasing and that `kube_pod_container_status_restarts_total` actually moved in your window. A flat restart count means the process never died and the reason is stale.
           - Not every stall is a kill. If the process is alive and serving traffic while work stops, look for a component that failed *inside* it — a Kafka Connect task, a worker thread, a consumer — rather than a container-level cause.
        5. Prove the mechanism with a metric that ties the symptom to a specific limit or threshold, and quote the actual numbers.
        6. Explicitly rule out the plausible alternatives, and say in the writeup which ones you eliminated and how.
        7. Pull logs from the matching Loki datasource around the event window. Note that sparse logs are themselves a signal: a cleanly exiting process logs shutdown messages, an OOM kill does not.
        8. Check whether the problem is specific to this workload or fleet-wide, by comparing the same metric across peers. This decides whether the fix is one config change or a systemic ticket.
        9. Present the root cause with the evidence chain, then draft the summary and copy it to the clipboard.

        ## Diagnostic rules

        - Query the observability knowledge base before running metric queries, per the o11yops server instructions.
        - Start with a narrow time range and widen only as needed. Prefer instant queries when a single point answers the question.
        - Always aggregate with `max()` / `sum()` / `topk()`. Raw selectors across a churning workload return thousands of series and blow the token limit.
        - Beware summing a gauge across pod generations: `sum(vm_promscrape_active_scrapers)` over 190 dead pods reports a nonsense total. Use `max by (pod)` or scope to the live pod.
        - Distinguish steady state from transient peaks. A healthy baseline with a short spike into a limit still kills the process, and a 60s scrape interval will usually miss the true peak.
        - Correlate `go_memstats_heap_inuse_bytes` with `container_memory_working_set_bytes` against `kube_pod_container_resource_limits` for memory faults.
        - Goroutine count discriminates causes: hundreds means a leak or thundering herd, one or two means a single large allocation.
        - A sidecar dying alongside the main container points at a cgroup-level kill, not an application fault.
        - Count affected pods with `count(count by (pod) (...))` to reveal churn the alert text understates.
        - Parent-level health often lies about children. Kafka Connect reports `kafka_connect_connector_status` RUNNING while every task in `kafka_connect_connector_task_status` is `failed`. Check the child/task metric, not just the parent.
        - For consumer lag, separate "slow" from "stopped": chart the committed offset itself. A frozen offset with lag rising at the produce rate is a hard stall, not backpressure. A commit-sequence counter resetting to 1 means tasks were torn down and re-failed.
        - A flat low value is not proof of health if the input is also idle. Confirm a topic or endpoint is actually busy before reading its zero as good news.
        - Sparse or single-purpose logs are evidence. If every line in the failure window is a health probe, the failure path never logged to stdout — say so and note where the detail does live (eg a REST status endpoint, whose response size hints at how much is hidden there).

        ## Summary rules

        - Lead with the root cause in the first clause of the first sentence.
        - Keep sentences short — one claim each. Never chain clauses with semicolons or a trailing
          "and the durable fix is..." just to satisfy a length target. Readability beats compression.
        - Structure as short paragraphs, one idea per paragraph, blank line between: root cause;
          the evidence that proves it; what was ruled out and how; blast radius and why it went
          unnoticed; anything unproven; the fixes. Omit a paragraph that has nothing to say.
        - Aim for under ~250 words. If the evidence genuinely needs more, spend the words rather
          than compressing into run-on sentences — but cut redundant detail first.
        - Cite specific measured values, not adjectives. Name the metric that proves it.
        - State what was ruled out, and the observation that eliminated it.
        - Say whether it is isolated or systemic, and give the immediate fix plus the durable fix.
        - Call out any detection gap: if the symptom that paged is downstream of the real failure,
          say what should have alerted instead.
        - Separate proven from inferred. If the triggering error was never captured, say so and
          name where it still lives.
        - No emojis, no check marks, no preamble, no sign-off. Plain prose that reads as an engineer's incident note.
        - Do not mention Claude, AI, or that the analysis was generated.

        ## Clipboard

        - Write the summary to the session scratchpad directory, then `pbcopy < <file>`.
        - Do not use echo, heredocs, or shell redirects to author the text; use the Write tool.
        - Verify with `pbpaste | wc -c` and report the byte count so UTF-8 punctuation is confirmed intact.

        ## Rules

        - Keep responses CONCISE and SCOPED
        - **Never post to PagerDuty.** Do not call `add_note_to_incident`, `manage_incidents`, or any other write tool. Draft only, copy to clipboard, and let me paste it.
        - Read-only PagerDuty and observability queries are fine without asking.
        - Do not change any code or config as part of root causing. Recommend the fix and name the file, but wait for confirmation before editing.
        - If evidence is inconclusive, say so plainly rather than presenting a confident guess. Distinguish what is proven from what is inferred.
        - Include the incident URL and relevant doc links with the final writeup.
      '';
    };
  };
}
