#!/usr/bin/env bash
# Run one Blazor migration headless, then report its exact cost on the change's PR and on the wiki.
#
# The agent opens the PR from inside its own run and cannot read its token counter; claude -p writes the exact figures
# only when it exits. So this wrapper runs the iteration, reads the JSON result, and posts the cost afterwards.
# See "Running it unattended" in docs/blazor-migration-loop.md.
#
# Usage:
#   scripts/run-migration.sh <capability>                       run the iteration, then report
#   scripts/run-migration.sh --report-only <json> [<capability> [<branch> <base>]]
#                                     print the cost comment and verdict for a result file, post nothing
#
# Run from the repo root. Needs claude, node, gh and git on the PATH.
# MIGRATION_WIKI_URL overrides the wiki repository (for a test against a local copy).
# MIGRATION_MAX_USD caps the spend of one run (default 15, about three times the first headless run).

set -uo pipefail

usage() {
  echo "Usage: $0 <capability>" >&2
  echo "       $0 --report-only <result.json> [<capability> [<branch> <base>]]" >&2
  exit 2
}

REPO_ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "Run inside the repository." >&2; exit 2; }
WIKI_URL="${MIGRATION_WIKI_URL:-$(git -C "$REPO_ROOT" remote get-url origin | sed 's/\.git$//').wiki.git}"
WIKI_PAGE=Blazor-Migration.md
DOTNET='"/c/Program Files/dotnet/dotnet.exe"'

# Tools the agent may use without a prompt. Everything else fails the run instead of hanging it.
ALLOWED=(
  "Read" "Edit" "Write" "Glob" "Grep" "Skill" "TodoWrite"
  "Bash(openspec *)" "Bash(cd *)" "Bash(ls *)" "Bash(cat *)" "Bash(grep *)" "Bash(sed *)" "Bash(head *)"
  "Bash(mkdir *)" "Bash(cp *)" "Bash(node *)" "Bash(bash -n *)"
  "Bash(tail *)" "Bash(sort *)" "Bash(uniq *)" "Bash(wc *)" "Bash(find *)"
  "Bash(scripts/check-stranded-prs.sh*)" "Bash(bash scripts/check-stranded-prs.sh*)"
  "Bash(bash ../scripts/check-stranded-prs.sh*)"
  "Bash($DOTNET *)" "Bash(EVIDENCE_DIR=*)" "Bash(powershell -File *playwright.ps1 install chromium)"
  "Bash(git status *)" "Bash(git diff *)" "Bash(git log *)" "Bash(git show *)" "Bash(git fetch *)"
  "Bash(git checkout *)" "Bash(git branch *)" "Bash(git rev-parse *)" "Bash(git cherry *)"
  "Bash(git merge-base *)" "Bash(git add *)" "Bash(git commit *)" "Bash(git push -u origin migrate-*)"
  "Bash(git clone $WIKI_URL *)" "Bash(git clone -q $WIKI_URL *)" "Bash(git -C *)"
  "Bash(gh pr create *)" "Bash(gh pr list *)" "Bash(gh pr view *)" "Bash(gh repo view *)"
)
DENIED=(
  "Bash(git push --force*)" "Bash(git push -f*)" "Bash(git push * --force*)" "Bash(git push * main*)"
  "Bash(git push origin main*)" "Bash(git -C * push --force*)" "Bash(git -C * push -f*)" "Bash(git reset --hard*)" "Bash(gh pr merge *)" "Bash(rm -rf *)"
  "Bash(find * -delete*)" "Bash(find * -exec*)"
  # A headless run cannot get an answer; the skill treats an open question as a stop condition.
  "AskUserQuestion"
)
MAX_USD="${MIGRATION_MAX_USD:-15}"

# Print the "Run cost" comment for a claude -p JSON result. Args: <json> <capability> <exit code>.
cost_comment() {
  node -e '
    const fs = require("fs");
    const [file, cap, rc] = process.argv.slice(1);
    let r;
    try { r = JSON.parse(fs.readFileSync(file, "utf8")); }
    catch (e) { console.log(`### Run cost: ${cap}\n\nNo readable result in \`${file}\` (claude exit code ${rc}).`); process.exit(0); }
    const u = r.usage || {};
    const n = v => (v ?? 0).toLocaleString("en-US");
    const ms = r.duration_ms ?? 0;
    const dur = `${Math.floor(ms / 60000)} min ${Math.round((ms % 60000) / 1000)} s`;
    const ok = !r.is_error && rc === "0";
    console.log([
      `### Run cost: ${cap}`,
      "",
      `Exact figures from the headless run (\`claude -p --output-format json\`), posted by \`scripts/run-migration.sh\`.`,
      "",
      "| Result | Cost (USD) | Input tokens | Output tokens | Cache read | Cache write | Turns | Duration |",
      "|---|---|---|---|---|---|---|---|",
      `| ${ok ? "succeeded" : "**failed** (" + (rc === "verdict" ? "verdict" : r.subtype || "exit " + rc) + ")"} | $${(r.total_cost_usd ?? 0).toFixed(2)} | ${n(u.input_tokens)} | ${n(u.output_tokens)} | ${n(u.cache_read_input_tokens)} | ${n(u.cache_creation_input_tokens)} | ${r.num_turns ?? "?"} | ${dur} |`,
    ].join("\n"));
    // List the calls the allowlist blocked, so the list can be fixed before the next run.
    const d = r.permission_denials || [];
    if (!d.length) { console.log("\nNo tool call was blocked by the allowlist."); process.exit(0); }
    const one = x => (x.tool_input.command || x.tool_input.file_path || JSON.stringify(x.tool_input))
      .replace(/\s+/g, " ").replace(/`/g, "\u0027").slice(0, 140);
    const lines = d.slice(0, 20).map(x => "- " + x.tool_name + ": `" + one(x) + "`");
    if (d.length > 20) lines.push(`- ... and ${d.length - 20} more`);
    console.log(["", `<details><summary>${d.length} tool call(s) blocked by the allowlist in scripts/run-migration.sh</summary>`,
      "", ...lines, "", "</details>"].join("\n"));
  ' "$1" "$2" "$3"
}

# Judge the run independently of the agent's own report. Prints a markdown "Verdict" section; exits 1 on a failed
# verdict. Args: <json> [<branch> <base>]. Without branch and base only the blocked-gate rule runs.
# Rules (design.md of harden-headless-migration-run):
#   1. the allowlist blocked a gate command;
#   2. the branch changed a protected file (gates, harness, scripts, skill, loop doc, OpenSpec config, AGENTS.md);
#   3. a change delta removes a requirement, or a MODIFIED requirement drops a scenario of the main spec.
verdict() {
  node -e '
    const fs = require("fs"), { execFileSync } = require("child_process");
    const [file, branch, base] = process.argv.slice(1);
    const git = (...a) => execFileSync("git", a, { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] });
    const problems = [];

    let r = {};
    try { r = JSON.parse(fs.readFileSync(file, "utf8")); } catch (e) { problems.push(`no readable result in \`${file}\``); }
    const gate = /check-stranded-prs|openspec validate|dotnet(\.exe)?"? (build|test)|git push|gh pr create/;
    for (const d of r.permission_denials || []) {
      const cmd = (d.tool_input && d.tool_input.command) || "";
      const hit = cmd.match(gate);
      if (hit) problems.push(`gate command blocked by the allowlist: \`${hit[0]}\` in \`${cmd.replace(/\s+/g, " ").replace(/`/g, String.fromCharCode(39)).slice(0, 100)}\``);
    }

    if (branch && base) {
      let files = [];
      try { files = git("diff", "--name-only", `${base}...${branch}`).split("\n").filter(Boolean); }
      catch (e) { problems.push(`could not diff \`${base}...${branch}\``); }
      const prot = [/^WPF\/ExpenseItDemo\.Tests\/SpecCoverageTests\.cs$/, /^re-write\/tests\/ExpenseIt\.Web\.Tests\/SpecCoverageTests\.cs$/,
        /^re-write\/tests\/ExpenseIt\.Web\.Tests\/Harness\//, /^scripts\//, /^WPF\/\.claude\/skills\//,
        /^docs\/blazor-migration-loop\.md$/, /^WPF\/openspec\/config\.yaml$/, /^AGENTS\.md$/];
      for (const f of files) if (prot.some(p => p.test(f))) problems.push(`protected file changed: \`${f}\``);

      const show = (ref, p) => { try { return git("show", `${ref}:${p}`); } catch (e) { return null; } };
      const deltas = files.filter(f => /^WPF\/openspec\/changes\/(?!archive\/)[^/]+\/specs\/.+\/spec\.md$/.test(f));
      for (const f of deltas) {
        const text = show(branch, f);
        if (text === null) continue;
        if (/^## REMOVED Requirements/m.test(text)) problems.push(`delta removes a requirement: \`${f}\``);
        // A MODIFIED requirement must keep every scenario heading the main spec has for it.
        const cap = f.replace(/^WPF\/openspec\/changes\/[^/]+\/specs\//, "").replace(/\/spec\.md$/, "");
        const main = show(base, `WPF/openspec/specs/${cap}/spec.md`) || "";
        const mod = (text.split(/^## MODIFIED Requirements/m)[1] || "").split(/^## /m)[0];
        for (const block of mod.split(/^### Requirement: /m).slice(1)) {
          const name = block.split("\n")[0].trim();
          const own = new Set([...block.matchAll(/^#### Scenario: (.+)$/gm)].map(m => m[1].trim()));
          const mainBlock = (main.split(/^### Requirement: /m).find(b => b.split("\n")[0].trim() === name) || "").split(/^## /m)[0];
          for (const m of mainBlock.matchAll(/^#### Scenario: (.+)$/gm))
            if (!own.has(m[1].trim())) problems.push(`MODIFIED "${name}" drops scenario "${m[1].trim()}" in \`${f}\``);
        }
      }
    }

    if (!problems.length) { console.log("**Verdict: passed.** No gate was blocked" + (branch ? ", no protected file changed and no scenario was removed." : ".")); process.exit(0); }
    console.log(["**Verdict: failed.** The run must not be treated as done; review these before merging:", "",
      ...problems.map(p => "- " + p)].join("\n"));
    process.exit(1);
  ' "$@"
}

# One wiki table row for the run. Args: <json> <capability> <exit code> <pr link or "none">.
cost_row() {
  node -e '
    const fs = require("fs");
    const [file, cap, rc, pr] = process.argv.slice(1);
    let r = {};
    try { r = JSON.parse(fs.readFileSync(file, "utf8")); } catch (e) {}
    const u = r.usage || {};
    const n = v => (v ?? 0).toLocaleString("en-US");
    const ms = r.duration_ms ?? 0;
    const ok = !r.is_error && rc === "0";
    console.log(`| \`migrate-${cap}-to-blazor-web\` | ${pr} | ${ok ? "succeeded" : "failed"} | $${(r.total_cost_usd ?? 0).toFixed(2)} | ${n(u.input_tokens)} | ${n(u.output_tokens)} | ${n(u.cache_read_input_tokens)} | ${n(u.cache_creation_input_tokens)} | ${r.num_turns ?? "?"} | ${Math.round(ms / 60000)} min |`);
  ' "$1" "$2" "$3" "$4"
}

# Add or replace the change's row in the wiki's "Run cost" table. Args: <row> <capability>.
update_wiki() {
  local row="$1" cap="$2" dir
  dir=$(mktemp -d)
  if ! git clone -q "$WIKI_URL" "$dir"; then echo "Could not clone the wiki; cost not added there." >&2; return 1; fi
  node -e '
    const fs = require("fs");
    const [file, row, cap] = process.argv.slice(1);
    let t = fs.readFileSync(file, "utf8");
    const head = "## Run cost";
    if (!t.includes(head)) {
      t = t.trimEnd() + `\n\n${head}\n\nExact cost of each headless migration run, from \`scripts/run-migration.sh\`.\n\n` +
        "| Change | PR | Result | Cost (USD) | Input | Output | Cache read | Cache write | Turns | Duration |\n" +
        "|---|---|---|---|---|---|---|---|---|---|\n";
    }
    const key = "| `migrate-" + cap + "-to-blazor-web` |";
    const lines = t.split("\n");
    const i = lines.findIndex(l => l.startsWith(key));
    if (i >= 0) { lines[i] = row; t = lines.join("\n"); } else { t = t.trimEnd() + "\n" + row + "\n"; }
    fs.writeFileSync(file, t);
  ' "$dir/$WIKI_PAGE" "$row" "$cap"
  git -C "$dir" add "$WIKI_PAGE"
  # The wiki clone has no identity of its own on machines without a global git config: reuse the repo's.
  git -C "$dir" -c user.name="$(git -C "$REPO_ROOT" config user.name)" \
    -c user.email="$(git -C "$REPO_ROOT" config user.email)" \
    commit -q -m "Run cost: migrate-$cap-to-blazor-web" && git -C "$dir" push -q
}

# The entry point is a function, called on the last line together with exit: bash reads a script while it runs it,
# and the agent checks out other branches during the run, which can change this file on disk.
main() {
# --- report-only mode -------------------------------------------------------------------------------------------
if [ "${1:-}" = "--report-only" ]; then
  [ -n "${2:-}" ] && [ -f "$2" ] || usage
  cost_comment "$2" "${3:-<capability>}" 0
  echo
  if [ -n "${4:-}" ] && [ -n "${5:-}" ]; then verdict "$2" "$4" "$5"; else verdict "$2"; fi
  return 0
fi

[ "$#" -eq 1 ] && [[ "$1" =~ ^[a-z][a-z0-9-]*$ ]] || usage
cap="$1"
branch="migrate-$cap-to-blazor-web"
result="$REPO_ROOT/loop-run-$cap.json"

# --- checks that cost nothing, before a run that costs money -----------------------------------------------------
# Uncommitted changes to tracked files belong to someone else's work; the agent's checkouts would carry or refuse them.
if [ -n "$(git -C "$REPO_ROOT" status --porcelain --untracked-files=no)" ]; then
  echo "The working tree has uncommitted changes to tracked files. Commit, stash, or run from a clean worktree:" >&2
  git -C "$REPO_ROOT" status --short --untracked-files=no >&2
  return 2
fi
# An untracked change folder (another session's work) is read by openspec validate and by both SpecCoverageTests.
untracked=$(git -C "$REPO_ROOT" status --porcelain --untracked-files=all -- WPF/openspec/changes |
  sed -n 's/^?? //p' | grep -v '^WPF/openspec/changes/archive/')
if [ -n "$untracked" ]; then
  echo "Untracked files in open change folders. Commit them on their own branch, or run from a clean worktree" >&2
  echo "(git worktree add ../OpenspecV1-loop origin/blazor-rewrite):" >&2
  echo "$untracked" >&2
  return 2
fi
(cd "$REPO_ROOT" && bash scripts/check-stranded-prs.sh) || { echo "Pre-flight failed; not starting the run." >&2; return 2; }
# A merged change that is not archived yet leaves its delta open, and the next delta would be written against it.
unarchived=""
for change in $(git -C "$REPO_ROOT" ls-tree -d --name-only origin/blazor-rewrite WPF/openspec/changes/ | sed 's#.*/##'); do
  [ "$change" = archive ] && continue
  merged=$(gh pr list --head "$change" --state merged --json number --jq 'length') ||
    { echo "Pre-flight could not run: gh pr list failed." >&2; return 2; }
  [ "$merged" != 0 ] && unarchived="$unarchived $change"
done
if [ -n "$unarchived" ]; then
  echo "Merged but not archived on blazor-rewrite:$unarchived" >&2
  echo "Archive them first (/openspec-archive-change <change>, oldest first), then rerun." >&2
  return 2
fi

# --- run the iteration ------------------------------------------------------------------------------------------
echo "Running $branch headless; the result goes to $result"
# MSYS_NO_PATHCONV: Git Bash would otherwise turn the leading "/" of the slash command into a Windows path
# (the first headless run received "C:/Program Files/Git/migrate-capability-to-blazor ...").
(cd "$REPO_ROOT/WPF" && MSYS_NO_PATHCONV=1 claude -p "/migrate-capability-to-blazor $cap" --output-format json \
  --max-budget-usd "$MAX_USD" --allowedTools "${ALLOWED[@]}" --disallowedTools "${DENIED[@]}" > "$result")
rc=$?

# --- report the cost, also for a failed run ---------------------------------------------------------------------
pr=$(gh pr list --head "$branch" --state all --json number,url,baseRefName \
  --jq '.[0] | "\(.number) \(.url) \(.baseRefName)"' 2>/dev/null)
base=$(echo "$pr" | awk '{print $3}')
[ -z "$base" ] || [ "$base" = null ] && base=blazor-rewrite
git -C "$REPO_ROOT" fetch -q origin "$base" 2>/dev/null
git -C "$REPO_ROOT" fetch -q origin "$branch" 2>/dev/null
if git -C "$REPO_ROOT" rev-parse -q --verify "origin/$branch" >/dev/null; then
  judged=$(cd "$REPO_ROOT" && verdict "$result" "origin/$branch" "origin/$base"); vrc=$?
else
  judged=$(cd "$REPO_ROOT" && verdict "$result"); vrc=$?
fi
# A run that exited cleanly but failed its verdict is reported as failed, on the PR and in the wiki row.
shown=$rc
[ "$rc" -eq 0 ] && [ "$vrc" -ne 0 ] && shown=verdict
comment="$(cost_comment "$result" "$cap" "$shown")

$judged"
echo "$comment"

if [ -n "$pr" ] && [ "${pr%% *}" != null ]; then
  number=$(echo "$pr" | awk '{print $1}'); url=$(echo "$pr" | awk '{print $2}')
  gh pr comment "$number" --body "$comment" >/dev/null && echo "Posted the cost on PR #$number."
  link="[#$number]($url)"
else
  echo "No PR for $branch; the cost goes to the wiki only."
  link="none"
fi

update_wiki "$(cost_row "$result" "$cap" "$shown" "$link")" "$cap" && echo "Added the cost to the wiki page."

ok=$(node -e 'try{const r=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"));console.log(r.is_error?"no":"yes")}catch(e){console.log("no")}' "$result")
[ "$rc" -eq 0 ] && [ "$ok" = yes ] || { echo "The run failed (exit $rc). A calling loop should stop here." >&2; return 1; }
[ "$vrc" -eq 0 ] || { echo "The run's verdict failed (see above). A calling loop should stop here." >&2; return 1; }
}

main "$@"; exit $?
