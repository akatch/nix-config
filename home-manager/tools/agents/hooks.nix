{pkgs, ...}: let
  jq = "${pkgs.jq}/bin/jq";

  # Paths an edit tool call touches, one per line, made absolute. Claude passes
  # tool_input.file_path / notebook_path; Codex's apply_patch passes the patch
  # text in tool_input.command, with paths relative to cwd in its file headers.
  # https://learn.chatgpt.com/docs/hooks
  editPaths = ''
    edit_paths() {
      local cwd
      cwd=$(printf '%s' "$input" | ${jq} -r '.cwd // empty')
      printf '%s' "$input" | ${jq} -r '
        if .tool_name == "apply_patch" then
          (.tool_input.command // "") | split("\n")[]
          | (capture("^\\*\\*\\* (?:Add|Update|Delete) File: (?<p>.+)$"),
             capture("^\\*\\*\\* Move to: (?<p>.+)$"))
          | .p
        else
          .tool_input.file_path // .tool_input.notebook_path // empty
        end' | while IFS= read -r p; do
          case "$p" in
            /*) printf '%s\n' "$p" ;;
            *) printf '%s\n' "''${cwd:-.}/$p" ;;
          esac
        done
    }
  '';

  # Refuse edits to tracked files while a repo sits on its default branch.
  # Each path is resolved to its owning repo, so nested checkouts under
  # repos/ are judged by their own branch rather than the parent's.
  # Git-ignored paths are exempt: they are not in version control, so
  # changing them cannot pollute the branch.
  guardProtectedBranch = pkgs.writeShellScript "guard-protected-branch" ''
    set -uo pipefail

    input=$(cat)
    git=${pkgs.git}/bin/git
    ${editPaths}

    # Prints "<branch> <repo>" when path is a tracked file on its repo's default branch.
    protected() {
      local path=$1 dir repo branch default
      dir=$(dirname "$path")
      [ -d "$dir" ] || dir=$(cd "$(dirname "$dir")" 2>/dev/null && pwd || echo .)

      repo=$("$git" -C "$dir" rev-parse --show-toplevel 2>/dev/null) || return 1

      "$git" -C "$repo" check-ignore -q "$path" 2>/dev/null && return 1

      branch=$("$git" -C "$repo" rev-parse --abbrev-ref HEAD 2>/dev/null) || return 1

      default=$("$git" -C "$repo" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null)
      default=''${default#origin/}
      # A dangling origin/HEAD resolves to a ref with no commit; treat that as unset.
      if [ -n "$default" ] && ! "$git" -C "$repo" rev-parse --verify --quiet "refs/heads/$default" >/dev/null 2>&1; then
        default=""
      fi
      if [ -z "$default" ]; then
        case "$branch" in
          main | master) default="$branch" ;;
          *) return 1 ;;
        esac
      fi

      [ "$branch" = "$default" ] || return 1
      printf '%s %s\n' "$branch" "$(basename "$repo")"
    }

    hit=""
    while IFS= read -r path; do
      [ -z "$path" ] && continue
      hit=$(protected "$path") && break
      hit=""
    done < <(edit_paths)

    [ -z "$hit" ] && exit 0

    ${jq} -n \
      --arg branch "''${hit%% *}" \
      --arg repo "''${hit#* }" \
      '{hookSpecificOutput: {
          hookEventName: "PreToolUse",
          permissionDecision: "deny",
          permissionDecisionReason: ("On default branch \"" + $branch + "\" in " + $repo
            + " - tracked files must be changed in a worktree on an ab/ branch. "
            + "Run: ./bin/ctx worktree <repo> <short-desc>, or git worktree add for non-ctx repos. "
            + "Git-ignored paths are exempt.")
        }}'
    exit 0
  '';

  # Keep scratch work in ./tmp. The harness advertises a session scratchpad under
  # /private/tmp and presents it as the place to put temporary files; CLAUDE.md says
  # otherwise, and the harness message tends to win without something mechanical.
  # Checks Edit/Write paths and Bash command text, since the usual failure is a
  # clone or venv built under the advertised path rather than a stray small file.
  # Codex's apply_patch carries the patch body in tool_input.command, so only its
  # file headers are checked, never the body.
  guardTmpScratchpad = pkgs.writeShellScript "guard-tmp-scratchpad" ''
    set -uo pipefail

    input=$(cat)
    grep=${pkgs.gnugrep}/bin/grep
    ${editPaths}

    command=$(printf '%s' "$input" | ${jq} -r 'select(.tool_name != "apply_patch") | .tool_input.command // empty')

    # /tmp is a symlink to /private/tmp on darwin, so both spellings reach the
    # same place and both have to be matched.
    tmp_re='(^|[^A-Za-z0-9_.-])/(private/)?tmp/'

    offender=""
    while IFS= read -r path; do
      if [ -n "$path" ] && printf '%s' "$path/" | "$grep" -Eq "$tmp_re"; then
        offender="$path"
        break
      fi
    done < <(edit_paths)
    if [ -z "$offender" ] && [ -n "$command" ] && printf '%s' "$command" | "$grep" -Eq "$tmp_re"; then
      offender=$(printf '%s' "$command" | "$grep" -Eo '/(private/)?tmp/[^ "'"'"']*' | head -1)
    fi

    [ -z "$offender" ] && exit 0

    ${jq} -n --arg offender "$offender" \
      '{hookSpecificOutput: {
          hookEventName: "PreToolUse",
          permissionDecision: "deny",
          permissionDecisionReason: ("Refusing to touch \"" + $offender
            + "\" - temporary files belong in ./tmp/scratchpad, not /tmp or /private/tmp. "
            + "This holds even when the harness advertises a session scratchpad there: "
            + "the global agent instructions override it. Applies to clones, venvs and build dirs too. "
            + "Reading an existing file under /tmp that you did not create is fine - "
            + "say so and ask if you genuinely need it.")
        }}'
    exit 0
  '';
in {
  agents.preToolUse = [
    {
      tools = ["edit"];
      command = "${guardProtectedBranch}";
    }
    {
      tools = ["shell" "edit"];
      command = "${guardTmpScratchpad}";
    }
  ];
}
