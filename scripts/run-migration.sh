#!/usr/bin/env bash
# Run one Blazor migration headless, then report its exact cost on the change's PR and on the wiki.
#
# The agent opens the PR from inside its own run and cannot read its token counter; claude -p writes the exact figures
# only when it exits. So this wrapper runs the iteration, reads the JSON result, and posts the cost afterwards.
# See "Running it unattended" in docs/blazor-migration-loop.md.
#
# Usage:
#   scripts/run-migration.sh <capability>                       run the iteration, then report
#   scripts/run-migration.sh --report-only <json> [<capability>] print the cost comment for a result file, post nothing
#
# Run from the repo root. Needs claude, node, gh and git on the PATH.
# MIGRATION_WIKI_URL overrides the wiki repository (for a test against a local copy).

set -uo pipefail

usage() {
  echo "Usage: $0 <capability>" >&2
  echo "       $0 --report-only <result.json> [<capability>]" >&2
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
  "Bash($DOTNET *)" "Bash(EVIDENCE_DIR=*)" "Bash(powershell -File *playwright.ps1 install chromium)"
  "Bash(git status *)" "Bash(git diff *)" "Bash(git log *)" "Bash(git show *)" "Bash(git fetch *)"
  "Bash(git checkout *)" "Bash(git branch *)" "Bash(git rev-parse *)" "Bash(git cherry *)"
  "Bash(git merge-base *)" "Bash(git add *)" "Bash(git commit *)" "Bash(git push -u origin migrate-*)"
  "Bash(git clone $WIKI_URL *)" "Bash(git -C *)"
  "Bash(gh pr create *)" "Bash(gh pr list *)" "Bash(gh pr view *)" "Bash(gh repo view *)"
)
DENIED=(
  "Bash(git push --force*)" "Bash(git push -f*)" "Bash(git push * --force*)" "Bash(git push * main*)"
  "Bash(git push origin main*)" "Bash(git -C * push --force*)" "Bash(git -C * push -f*)" "Bash(git reset --hard*)" "Bash(gh pr merge *)" "Bash(rm -rf *)"
)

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
      `| ${ok ? "succeeded" : "**failed** (" + (r.subtype || "exit " + rc) + ")"} | $${(r.total_cost_usd ?? 0).toFixed(2)} | ${n(u.input_tokens)} | ${n(u.output_tokens)} | ${n(u.cache_read_input_tokens)} | ${n(u.cache_creation_input_tokens)} | ${r.num_turns ?? "?"} | ${dur} |`,
    ].join("\n"));
  ' "$1" "$2" "$3"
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

# --- report-only mode -------------------------------------------------------------------------------------------
if [ "${1:-}" = "--report-only" ]; then
  [ -n "${2:-}" ] && [ -f "$2" ] || usage
  cost_comment "$2" "${3:-<capability>}" 0
  exit 0
fi

[ "$#" -eq 1 ] && [[ "$1" =~ ^[a-z][a-z0-9-]*$ ]] || usage
cap="$1"
branch="migrate-$cap-to-blazor-web"
result="$REPO_ROOT/loop-run-$cap.json"

# --- run the iteration ------------------------------------------------------------------------------------------
echo "Running $branch headless; the result goes to $result"
(cd "$REPO_ROOT/WPF" && claude -p "/migrate-capability-to-blazor $cap" --output-format json \
  --allowedTools "${ALLOWED[@]}" --disallowedTools "${DENIED[@]}" > "$result")
rc=$?

# --- report the cost, also for a failed run ---------------------------------------------------------------------
comment=$(cost_comment "$result" "$cap" "$rc")
echo "$comment"

pr=$(gh pr list --head "$branch" --state all --json number,url --jq '.[0] | "\(.number) \(.url)"' 2>/dev/null)
if [ -n "$pr" ] && [ "$pr" != "null null" ]; then
  number=${pr%% *}; url=${pr#* }
  gh pr comment "$number" --body "$comment" >/dev/null && echo "Posted the cost on PR #$number."
  link="[#$number]($url)"
else
  echo "No PR for $branch; the cost goes to the wiki only."
  link="none"
fi

update_wiki "$(cost_row "$result" "$cap" "$rc" "$link")" "$cap" && echo "Added the cost to the wiki page."

ok=$(node -e 'try{const r=JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"));console.log(r.is_error?"no":"yes")}catch(e){console.log("no")}' "$result")
[ "$rc" -eq 0 ] && [ "$ok" = yes ] || { echo "The run failed (exit $rc). A calling loop should stop here." >&2; exit 1; }
