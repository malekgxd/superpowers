#!/usr/bin/env bash
# Fork edit check: finishing reads a repo's `Finish branch:` line to skip the merge menu; every push still asks.
set -euo pipefail
F="${FINISH_SKILL:-$(cd "$(dirname "$0")/../../skills/finishing-a-development-branch" && pwd)/SKILL.md}"
fail=0
need() { grep -qF -- "$1" "$F" || { echo "MISSING: $1"; fail=1; }; }
gone() { grep -qF -- "$1" "$F" && { echo "STILL PRESENT: $1"; fail=1; } || true; }
PINS=('Ask for the base only when it is unknown'
  'A worktree made from a named base knows it.'
  '`Finish branch:`'
  '`git show <base-branch>:CLAUDE.md`'
  'Recognised values, exact match:'
  '- `merge locally`: merge and stop; do not offer a push.'
  '- `merge locally; ask before push`: merge, then ask once whether to push the base branch.'
  '- Step 1 tests passed;'
  '- the branch is a named branch (a detached HEAD always gets the menu);'
  "- this session ran the review chain on the branch's current HEAD and it passed (a fresh or resumed session with no such record gets the menu);"
  'Act on the line only when all of these hold:'
  'exactly one line starting'
  '- the main checkout is already on the base branch and `git status --porcelain` there prints nothing;'
  'Any refused checkout, pull or merge means stop and show the menu.'
  'If the repo has no `origin` remote, skip the pull and never offer a push.'
  'The question lists the output of `git log --oneline origin/<base-branch>..<base-branch>` and the merged commit'"'"'s sha.'
  'and only if <base-branch> still points at that sha (else ask again)'
  '- the line is present exactly once with a recognised value.'
  'Otherwise show the menu below, unchanged.'
  'Run Option 1 (Merge Locally) on the reviewed commit, exactly as written there'
  'including its test run on the merged result and its stop when they fail'
  'A merge conflict means stop and show the menu.'
  'push only after a yes'
  'a plain `git push origin <base-branch>`'
  'never with force'
  'rejected push is reported, not retried'
  'A deploy, OTA publish or release that usually follows still asks separately.'
  'Report which line was applied and what ran.'
  # Upstream 7.1.0's cleanup checks, with the fork's finished-plan archive exempt (Dee, 2026-12-16).
  '## Never-committed files are not yours to delete'
  '`_archive` holds only finished plans'"'"' workspaces: it'
  'find .superpowers/sdd .superpowers/brainstorm -mindepth 1 -maxdepth 1 ! \( -type d -path '"'"'*.superpowers/sdd/_archive'"'"' \) ! \( -type f \( -name .gitignore -o -path '"'"'*.superpowers/brainstorm/.last-token'"'"' -o -path '"'"'*.superpowers/brainstorm/.last-port'"'"' \) \)'
  'find "$WORKTREE_PATH/.superpowers/sdd" "$WORKTREE_PATH/.superpowers/brainstorm" -mindepth 1 -maxdepth 1 ! \( -type d -path '"'"'*.superpowers/sdd/_archive'"'"' \) ! \( -type f \( -name .gitignore -o -path '"'"'*.superpowers/brainstorm/.last-token'"'"' -o -path '"'"'*.superpowers/brainstorm/.last-port'"'"' \) \)')
for s in "${PINS[@]}"; do need "$s"; done
# Run the skill's own find line: a finished plan does not stop cleanup, an unfinished plan or a saved brainstorm does.
W=$(mktemp -d); cmd=$(grep -m1 '^find .superpowers/sdd' "$F" || true)
mkdir -p "$W/.superpowers/sdd/_archive/done-20261216-0000"; echo '*' > "$W/.superpowers/sdd/.gitignore"
mkdir -p "$W/.superpowers/brainstorm"; touch "$W/.superpowers/brainstorm/.last-token" "$W/.superpowers/brainstorm/.last-port"
[ -n "$cmd" ] && [ -z "$(cd "$W" && bash -c "$cmd")" ] || { echo "finished plan stops cleanup"; fail=1; }
mkdir -p "$W/.superpowers/sdd/open-plan" "$W/.superpowers/sdd/.last-retry" "$W/.superpowers/brainstorm/1-2"; echo '# old ledger' > "$W/.superpowers/sdd/progress.md"
[ "$(cd "$W" && bash -c "$cmd" | wc -l)" -eq 4 ] || { echo "unfinished plan, old ledger or brainstorm not listed"; fail=1; }
# The exemptions are by place and type: a plan named .last-port.md works in sdd/.last-port, and that is listed (Step 2 and Step 6 forms).
mkdir -p "$W/.superpowers/sdd/.last-port" "$W/.superpowers/brainstorm/_archive"; echo ledger > "$W/.superpowers/sdd/.last-port/progress.md"
[ "$(cd "$W" && bash -c "$cmd" | grep -cxF -e .superpowers/sdd/.last-port -e .superpowers/brainstorm/_archive)" -eq 2 ] || { echo "active .last-port workspace not listed (Step 2)"; fail=1; }
# A file directly in _archive is an unfinished workspace a plan named _archive.md got before 7.1.0: listed (review round 2).
A="$W/.superpowers/sdd/_archive"; echo _archive.md > "$A/plan-path"; echo '# ledger' > "$A/progress.md"
[ "$(cd "$W" && bash -c "$cmd" | grep -cxF -e .superpowers/sdd/_archive/plan-path -e .superpowers/sdd/_archive/progress.md)" -eq 2 ] || { echo "unfinished workspace in _archive not listed (Step 2)"; fail=1; }
[ "$(WORKTREE_PATH="$W" bash -c "$(grep -m1 -o '`find "\$WORKTREE_PATH/[^`]*`' "$F" | tr -d '`')" | grep -c '/sdd/_archive/p')" -eq 2 ] || { echo "unfinished workspace in _archive not listed (Step 6)"; fail=1; }
rm -f "$A/plan-path" "$A/progress.md"
cmd6=$(grep -m1 -o '`find "\$WORKTREE_PATH/[^`]*`' "$F" | tr -d '`' || true)
[ -n "$cmd6" ] && [ "$(WORKTREE_PATH="$W" bash -c "$cmd6" | wc -l)" -eq 6 ] || { echo "active .last-port workspace not listed (Step 6)"; fail=1; }
rm -rf "$W"
# The removed automatic-push design must stay gone.
for s in 'merge and push' 'PUSH_ALL' 'core.hooksPath' 'push only this branch' 'REVIEWED_OID' 'INTEGRATION' 'ff-only' 'EXTRAS'; do gone "$s"; done
if [ -z "${FINISH_MUTANT:-}" ]; then
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  for s in "${PINS[@]}"; do
    export PIN="$s"; cp "$F" "$tmp/m.md"; perl -0pi -e 's/\Q$ENV{PIN}\E/X/g' "$tmp/m.md"
    cmp -s "$F" "$tmp/m.md" && { echo "MUTANT NO-OP: $s"; fail=1; continue; }
    FINISH_MUTANT=1 FINISH_SKILL="$tmp/m.md" bash "$0" >/dev/null && { echo "MUTANT PASSED: $s"; fail=1; } || true
  done
  # Weakening mutants: the conditions must stay conjunctive.
  sed 's/when all of these hold/when any of these hold/' "$F" >"$tmp/w.md"
  cmp -s "$F" "$tmp/w.md" && { echo "MUTANT NO-OP: all->any"; fail=1; }
  FINISH_MUTANT=1 FINISH_SKILL="$tmp/w.md" bash "$0" >/dev/null && { echo "MUTANT PASSED: all->any"; fail=1; }
  sed 's/exactly one line starting/a line starting/' "$F" >"$tmp/w.md"
  cmp -s "$F" "$tmp/w.md" && { echo "MUTANT NO-OP: exactly one"; fail=1; }
  FINISH_MUTANT=1 FINISH_SKILL="$tmp/w.md" bash "$0" >/dev/null && { echo "MUTANT PASSED: exactly one"; fail=1; }
fi
[ "$fail" -eq 0 ] && echo "finishing: OK"
exit $fail
