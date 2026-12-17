#!/usr/bin/env bash
# SDD fork edits: reviewer findings land in a file, and a finished workspace is archived, not deleted.
set -euo pipefail
D="$(cd "${SDD_SKILL_DIR:-$(dirname "$0")/../../skills/subagent-driven-development}" && pwd)"
# Upstream 7.0.1 moved the fix loop and final review into references/: check the skill text as a whole.
SK=$(cat "$D/SKILL.md" "$D"/references/*.md)
fail=0
ok() { echo "OK   $1"; }
bad() { echo "FAIL $1"; fail=1; }

grep -qF -- '[REVIEW_FILE]' "$D/task-reviewer-prompt.md" && grep -qF -- 'Write your full report to [REVIEW_FILE]' "$D/task-reviewer-prompt.md" \
  && ok "task reviewer writes its report to [REVIEW_FILE]" || bad "task reviewer lacks [REVIEW_FILE] contract"
grep -qF -- '[REVIEW_FILE]' "$D/re-review-prompt.md" && grep -qF -- '## Re-review round [ROUND]' "$D/re-review-prompt.md" \
  && ok "re-reviewer appends a round heading to [REVIEW_FILE]" || bad "re-reviewer lacks [REVIEW_FILE] append contract"
grep -qF -- 'final message is the report itself' "$D/task-reviewer-prompt.md" && bad "task reviewer still told to reply with the whole report" || ok "old reply-is-the-report line is gone"
lean=$(sed -n '/^```$/,/^```$/p' "$D/task-reviewer-prompt.md" | tr -s ' \n' ' ')
grep -qF -- "is a named risk. Search this repo's own files once for an existing one by what it does" <<<"$lean" \
  && grep -qF -- "A hit is a finding: name the existing path to call instead." <<<"$lean" \
  && ok "task reviewer searches the repo for reuse" || bad "task reviewer lacks the lean reuse search"
grep -qF -- "Code the brief never asked for is also a Part 1 **Extra** finding: report it in both parts, so the spec verdict is ❌." <<<"$lean" \
  && ok "unrequested code stays a Part 1 Extra" || bad "lean block lost the Part 1 Extra routing"
grep -qE -- 'ponytail:|shortcut:' "$D/task-reviewer-prompt.md" && bad "shortcut comments exempt findings" || ok "no shortcut-comment exemption"
grep -qF -- 'task-N-review.md' <<<"$SK" && ok "SKILL names the review file" || bad "SKILL never names task-N-review.md"
grep -qF -- 'final-review.md' <<<"$SK" && ok "SKILL names final-review.md" || bad "SKILL never names final-review.md"
grep -qF -- 'review-file path' <<<"$SK" && ok "fix dispatches carry the review file" || bad "fix dispatches omit the review file"
grep -qF -- 'rm -rf <workspace>' <<<"$SK" && bad "SKILL still deletes the workspace" || ok "SKILL no longer deletes the workspace"
grep -qF -- 'scripts/sdd-archive' <<<"$SK" && ok "SKILL finishes with sdd-archive" || bad "SKILL never calls sdd-archive"
grep -qF -- 'delete this plan' <<<"$SK" && bad "SKILL still says delete this plan" || ok "process flow says archive"
[ -x "$D/scripts/sdd-archive" ] && ok "sdd-archive is executable" || bad "scripts/sdd-archive missing or not executable"
grep -qF -- '"${BASH:-bash}" "$here/sdd-workspace"' "$D/scripts/sdd-archive" && ok "sdd-archive calls sdd-workspace via bash" || bad "sdd-archive execs sdd-workspace directly"
grep -qE -- '(^|[^/])scripts/sdd-archive' <<<"$SK" && ! grep -qE -- '(^|[^h] )`?scripts/sdd-archive' <<<"$SK" && ok "SKILL calls sdd-archive via bash" || bad "SKILL calls sdd-archive without bash"

# Fixture: a throwaway repo with one plan, one workspace holding a ledger.
if [ -x "$D/scripts/sdd-archive" ]; then
  T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
  (cd "$T" && git init -q && mkdir -p docs && echo "# plan" > docs/feature-plan.md)
  ws=$(cd "$T" && "$D/scripts/sdd-workspace" docs/feature-plan.md)
  printf '# SDD ledger — plan: docs/feature-plan.md\nTask 1: complete (no commits, review clean)\n' > "$ws/progress.md"
  echo "findings" > "$ws/task-1-review.md"
  dest=$(cd "$T" && "$D/scripts/sdd-archive" docs/feature-plan.md)
  case "$dest" in "$T/.superpowers/sdd/_archive/feature-plan-"*) ok "archive path is _archive/<plan>-<stamp>";; *) bad "unexpected archive path: $dest";; esac
  [ -f "$dest/progress.md" ] && [ -f "$dest/task-1-review.md" ] && ok "ledger and review moved into the archive" || bad "archive is missing the ledger or review"
  [ ! -e "$ws" ] && ok "original workspace is gone" || bad "original workspace still exists"
  (cd "$T" && "$D/scripts/sdd-archive" docs/feature-plan.md >/dev/null 2>&1) && bad "archiving an empty workspace should fail" || ok "empty workspace refused"
  [ ! -e "$ws" ] && ok "refusal leaves no empty workspace behind" || bad "refusal left an empty workspace"
  (cd "$T" && git status --porcelain | grep -q superpowers) && bad "archive leaks into git status" || ok "archive stays git-ignored"
  ws=$(cd "$T" && "$D/scripts/sdd-workspace" docs/feature-plan.md); echo '# SDD ledger — plan: docs/feature-plan.md' > "$ws/progress.md"
  dest2=$(cd "$T" && "$D/scripts/sdd-archive" docs/feature-plan.md)
  [ "$dest2" != "$dest" ] && [ -f "$dest2/progress.md" ] && [ -f "$dest/progress.md" ] && ok "second archive in the same minute keeps both" || bad "same-minute archive collided"
  ws=$(cd "$T" && "$D/scripts/sdd-workspace" docs/feature-plan.md); echo brief > "$ws/task-1-brief.md"
  rc=0; (cd "$T" && "$D/scripts/sdd-archive" docs/feature-plan.md >/dev/null 2>&1) || rc=$?
  [ "$rc" -eq 2 ] && [ -f "$ws/plan-path" ] && [ -f "$ws/task-1-brief.md" ] && ok "ledgerless nonempty workspace kept with its marker" || bad "ledgerless nonempty workspace: rc=$rc, marker or brief removed"
fi

# Collision: once alpha's `plan` workspace is archived, beta must still resolve to its own `plan-beta`.
if [ -x "$D/scripts/sdd-archive" ]; then
  C=$(mktemp -d); trap 'rm -rf "${T:-}" "$C"' EXIT
  (cd "$C" && git init -q && mkdir -p docs/alpha docs/beta && echo "# a" > docs/alpha/plan.md && echo "# b" > docs/beta/plan.md)
  wa=$(cd "$C" && "$D/scripts/sdd-workspace" docs/alpha/plan.md)
  wb=$(cd "$C" && "$D/scripts/sdd-workspace" docs/beta/plan.md)
  [ "$wa" = "$C/.superpowers/sdd/plan" ] && [ "$wb" = "$C/.superpowers/sdd/plan-beta" ] && ok "same-name plans get plan and plan-beta" || bad "collision slugs: $wa $wb"
  echo '# SDD ledger — plan: docs/beta/plan.md' > "$wb/progress.md"
  echo '# SDD ledger — plan: docs/alpha/plan.md' > "$wa/progress.md"
  (cd "$C" && "$D/scripts/sdd-archive" docs/alpha/plan.md >/dev/null)
  wb2=$(cd "$C" && "$D/scripts/sdd-workspace" docs/beta/plan.md)
  [ "$wb2" = "$wb" ] && [ -f "$wb2/progress.md" ] && ok "beta keeps its owned workspace after alpha is archived" || bad "beta re-resolved to $wb2 (owned: $wb)"
  db=$(cd "$C" && "$D/scripts/sdd-archive" docs/beta/plan.md 2>/dev/null || true)
  [ -n "$db" ] && [ -f "$db/progress.md" ] && grep -q 'docs/beta/plan.md' "$db/progress.md" && [ ! -e "$wb" ] && ok "archiving beta moves beta's ledger" || bad "archiving beta did not move its ledger (dest=$db)"
fi

# A plan file deleted mid-run still resolves to its own workspace (upstream #2630), beside the archive rule above.
if [ -x "$D/scripts/sdd-workspace" ]; then
  G=$(mktemp -d); (cd "$G" && git init -q && mkdir -p docs && echo "# p" > docs/gone.md)
  g1=$(cd "$G" && "$D/scripts/sdd-workspace" docs/gone.md); rm "$G/docs/gone.md"
  g2=$(cd "$G" && "$D/scripts/sdd-workspace" docs/gone.md 2>/dev/null || true)
  [ -n "$g1" ] && [ "$g1" = "$g2" ] && ok "deleted plan keeps its workspace" || bad "deleted plan resolved to '$g2' (owned: $g1)"
  # _archive is reserved: cleanup skips that name, so no plan may work there.
  echo "# p" > "$G/docs/_archive.md"
  (cd "$G" && "$D/scripts/sdd-workspace" docs/_archive.md >/dev/null 2>&1) && bad "a plan may claim _archive" || ok "_archive is refused as a plan workspace"
  # A plan title that starts with a grouping word is still the title: the header reaches the brief.
  printf '# Batch Export Implementation Plan\n\n**Goal:** export\n\n## Global Constraints\n\n- keep UTF-8\n\n## Phase 1\n\nintro\n\n### Task 1: one\n\ndo it\n' > "$G/docs/b.md"
  (cd "$G" && "$D/scripts/task-brief" docs/b.md 1 "$G/b.out" >/dev/null 2>&1); grep -q 'keep UTF-8' "$G/b.out" && ! grep -q '^intro' "$G/b.out" && ok "header survives a grouping-word title" || bad "task brief lost the plan header"
  sed 's/^# Batch Export/# Task 2FA rollout/' "$G/docs/b.md" > "$G/docs/c.md"
  (cd "$G" && "$D/scripts/task-brief" docs/c.md 1 "$G/c.out" >/dev/null 2>&1); grep -q 'keep UTF-8' "$G/c.out" && ok "header survives a task-shaped title" || bad "task brief lost the header under a task-shaped title"
  # A title that ends in "Implementation Plan" (also with a closing #) is a title, whatever it starts with.
  for t in '# Task 2FA rollout Implementation Plan' '# Task 2FA rollout Implementation Plan #'; do
    { echo "$t"; sed 1d "$G/docs/b.md"; } > "$G/docs/d.md"; rm -f "$G/d.out"
    (cd "$G" && "$D/scripts/task-brief" docs/d.md 1 "$G/d.out" >/dev/null 2>&1) || true
    grep -q 'keep UTF-8' "$G/d.out" && grep -qF '**Goal:** export' "$G/d.out" && grep -q '^do it' "$G/d.out" && ok "header survives the title '$t'" || bad "task brief lost the header under the title '$t'"
  done
  # A titled plan whose tasks are ## Task N keeps its header.
  printf '# Export Implementation Plan\n\n**Goal:** export\n\n## Global Constraints\n\n- keep UTF-8\n\n## Task 1: one\n\ndo it\n' > "$G/docs/j.md"; rm -f "$G/j.out"
  (cd "$G" && "$D/scripts/task-brief" docs/j.md 1 "$G/j.out" >/dev/null 2>&1) || true
  grep -q 'keep UTF-8' "$G/j.out" && grep -qF '**Goal:** export' "$G/j.out" && grep -q '^do it' "$G/j.out" && ok "header survives a titled plan with ## Task N" || bad "task brief lost the header in a titled ## Task N plan"
  # A level-1 first heading that reads like a task cannot be told from the title: refuse (exit 5), write nothing, name the heading.
  refused() { # name file expected-heading
    rm -f "$G/r.out"; local rc=0 err
    err=$(cd "$G" && "$D/scripts/task-brief" "docs/$2" 1 "$G/r.out" 2>&1 >/dev/null) || rc=$?
    [ "$rc" -eq 5 ] && [ ! -e "$G/r.out" ] && grep -qF "$3" <<<"$err" && grep -q 'title line' <<<"$err" && ok "refused: $1" || bad "not refused (exit $rc, out exists: $([ -e "$G/r.out" ] && echo yes || echo no)): $1 -- $err"
  }
  { echo '# Task 2FA rollout'; sed 1d "$G/docs/b.md"; } > "$G/docs/k.md"
  refused "task-shaped title over a Goal" k.md '# Task 2FA rollout'
  printf '# Task 1: migrate\n\nmigrate it\n\n## Task 1a: verify\n\nverify it\n' > "$G/docs/f.md"
  refused "Task 1 that owns a Task 1a" f.md '# Task 1: migrate'
  printf '# Task 1: one\n\ndo it\n\n# Task 2: two\n\nthen this\n' > "$G/docs/e.md"
  refused "level-1 tasks with no title" e.md '# Task 1: one'
  printf '# Task 2 Rollout\n\n**Goal:** roll out\n\n## Global Constraints\n\n- keep UTF-8\n\n## Phase 2\n\nintro\n\n### Task 2.1: one\n\ndo it\n' > "$G/docs/h.md"
  refused "title sharing an ID prefix with a task" h.md '# Task 2 Rollout'
  printf '# Task 1\n\n**Files:** x\n\n## Constraints\n\nlocal\n\n## Task 1a: verify\n\nverify it\n' > "$G/docs/l.md"
  refused "Task 1 with a local Constraints heading" l.md '# Task 1'
  printf '# Task 2FA rollout\n\n  **Goal:** export\n\n## Task 1: one\n\ndo it\n' > "$G/docs/m.md"
  refused "indented Goal under a task-shaped title" m.md '# Task 2FA rollout'
  # The same plan with a title line above it is fine: Task 1 owns Task 1a.
  { printf '# Migration Implementation Plan\n\n'; cat "$G/docs/f.md"; } > "$G/docs/n.md"; rm -f "$G/n.out"
  (cd "$G" && "$D/scripts/task-brief" docs/n.md 1 "$G/n.out" >/dev/null 2>&1) || true
  grep -q '^migrate it' "$G/n.out" 2>/dev/null && grep -q '^verify it' "$G/n.out" && ok "Task 1 with a Task 1a sub-task briefs both under a title" || bad "titled Task 1 / Task 1a plan did not brief both bodies"
  # The "Implementation Plan" title exception is for the first heading only; a later level-1 task keeps its own brief.
  printf '# Foo Implementation Plan\n\n**Goal:** g\n\n# Task 1: one\n\nbody one\n\n# Task 2: Archive the Implementation Plan #\n\nbody two\n\n# Task 3: three\n\nbody three\n' > "$G/docs/p.md"
  for k in 1 2 3; do rm -f "$G/p$k.out"; (cd "$G" && "$D/scripts/task-brief" docs/p.md $k "$G/p$k.out" >/dev/null 2>&1) || true; done
  grep -q '^body two' "$G/p2.out" && ! grep -q '^body one' "$G/p2.out" && ! grep -q '^body three' "$G/p2.out" && ! grep -q '^body two' "$G/p1.out" && grep -q '^body one' "$G/p1.out" && grep -q '^body three' "$G/p3.out" \
    && ok "later level-1 task with an Implementation Plan # suffix keeps its own brief" || bad "later task ending in 'Implementation Plan #' left its own brief"
  printf '# Task 2FA rollout Implementation Plan#\n\n**Goal:** export\n\n## Task 1: one\n\ndo it\n' > "$G/docs/s.md"
  refused "closing hash glued to the text is not a title suffix" s.md '# Task 2FA rollout Implementation Plan#'
  # A BOM at file start or up to three leading spaces still make an ATX heading, in the refusal check too.
  printf '\xEF\xBB\xBF# Task 1: migrate\n\nmigrate it\n\n## Task 1a: verify\n\nverify it\n' > "$G/docs/o.md"
  refused "BOM before a task-shaped first heading" o.md '# Task 1: migrate'
  printf '   # Task 1: migrate\n\nmigrate it\n\n## Task 1a: verify\n\nverify it\n' > "$G/docs/q.md"
  refused "indented task-shaped first heading" q.md '# Task 1: migrate'
  { printf '\xEF\xBB\xBF# Migration Implementation Plan\n\n'; cat "$G/docs/f.md"; } > "$G/docs/t.md"; rm -f "$G/t.out"
  (cd "$G" && "$D/scripts/task-brief" docs/t.md 1 "$G/t.out" >/dev/null 2>&1) || true
  grep -q '^migrate it' "$G/t.out" 2>/dev/null && grep -q '^verify it' "$G/t.out" && ok "BOM title keeps Task 1 and its Task 1a" || bad "BOM-prefixed title plan lost a task body"
  # A refusal claims nothing: no workspace, no staged output, nothing on stdout (default invocation, -C, and task-start).
  R=$(mktemp -d); (cd "$R" && git init -q && git -c user.name=t -c user.email=t@t commit -q --allow-empty -m i && mkdir docs && cp "$G/docs/f.md" "$G/docs/q.md" docs/ && git add docs && git -c user.name=t -c user.email=t@t commit -q -m d)
  for p in f.md q.md; do
    for how in default dashC; do
      rc=0; if [ $how = default ]; then so=$(cd "$R" && "$D/scripts/task-brief" docs/$p 1 2>/dev/null) || rc=$?; else so=$("$D/scripts/task-brief" -C "$R" docs/$p 1 2>/dev/null) || rc=$?; fi
      [ "$rc" -eq 5 ] && [ -z "$so" ] && [ ! -e "$R/.superpowers" ] && [ -z "$(cd "$R" && git status --porcelain)" ] && ok "refusal ($how, $p) claims no workspace" || bad "refusal ($how, $p) exit $rc, stdout '$so', workspace: $(ls -A "$R/.superpowers" 2>&1 | head -3)"
    done
  done
  TS="$D/../executing-plans/scripts/task-start"
  if [ -x "$TS" ]; then
    rc=0; so=$(cd "$R" && "$TS" docs/f.md 1 2>/dev/null) || rc=$?
    [ "$rc" -eq 5 ] && [ -z "$so" ] && [ ! -e "$R/.superpowers" ] && ok "task-start refusal claims no workspace" || bad "task-start refusal exit $rc, stdout '$so', workspace: $(ls -A "$R/.superpowers" 2>&1 | head -3)"
  fi
  rm -rf "$R"
  rm -rf "$G"
fi
U="$(cd "$(dirname "$0")/../../skills/using-git-worktrees" && pwd)/SKILL.md"
grep -qF -- '--git-common-dir)/info/exclude' "$U" && ! grep -qF -- 'commit the change, then proceed' "$U" && ok "worktree fallback commits nothing on the starting branch" || bad "worktree fallback still commits .gitignore"

E="$(cd "$(dirname "$0")/../../skills/executing-plans" && pwd)/SKILL.md"
ER="$(dirname "$E")/references/final-review.md"
grep -qF -- '(references/final-review.md)' "$E" && [ -f "$ER" ] && grep -qF -- 'Declined to judge' "$ER" && grep -qF -- 'Sort the findings before you act on any of them.' "$ER" && ok "executing-plans reads its final-review reference" || bad "executing-plans lost its final-review reference"
grep -qF -- '**Never on main:**' "$E" && grep -qF -- '(references/branch-guard.md)' "$D/SKILL.md" && ok "both executors branch off main first" || bad "an executor lost the branch guard"
grep -qiF -- "delete this plan's workspace" "$E" && bad "executing-plans still deletes the workspace" || ok "executing-plans archives the workspace"
grep -qF -- 'sdd-archive PLAN_FILE' "$E" && ok "executing-plans finishes with sdd-archive" || bad "executing-plans never calls sdd-archive"
grep -qF -- 'Declined to judge' <<<"$SK" && ok "SDD final review returns Declined-to-judge lines" || bad "SDD final review drops Declined-to-judge lines"

# Reachability: rules that moved to references/ must be read from SKILL.md, and live in the file that is read.
for l in $(grep -oE '\(references/[a-z-]+\.md\)' "$D/SKILL.md" | tr -d '()' | sort -u); do [ -f "$D/$l" ] || bad "SKILL.md points at missing $l"; done
for r in fix-loop final-review review-file gate-check; do grep -qF "(references/$r.md)" "$D/SKILL.md" || bad "SKILL.md never points at references/$r.md"; done
grep -qF -- '<workspace>/final-review.md' "$D/references/final-review.md" && grep -qF -- 'Declined to judge' "$D/references/final-review.md" \
  && grep -qF -- 'bash scripts/sdd-archive' "$D/references/final-review.md" && ok "final-review.md carries report file, Declined-to-judge, sdd-archive" || bad "final-review.md lost a fork contract"
grep -qF -- 'review-file path' "$D/references/fix-loop.md" && ok "fix-loop.md carries the review file" || bad "fix-loop.md lost the review file"
for s in 'do not dispatch' 'Read it again before every round' '(references/waiting.md)'; do grep -qF -- "$s" "$D/SKILL.md" || bad "SKILL.md lost: $s"; done
grep -qF -- 'ledger each Minor finding' "$D/SKILL.md" && ok "SKILL.md ledgers Minor findings on every review" || bad "Minor findings only ledgered inside the fix loop"
grep -F -- '**DONE:**' "$D/SKILL.md" | grep -qF -- 'with the printed path and the review file.' && ok "DONE line dispatches the reviewer with the review file" || bad "DONE line lost the review file"
# Negative cases: each mutant of a copy of the skill dir must fail this check; a no-op mutant fails too.
if [ -z "${SDD_CHECK_MUTANT:-}" ]; then
  mt=$(mktemp -d); trap 'rm -rf "$mt"' EXIT
  mut() { rm -rf "$mt/m"; cp -r "$D" "$mt/m"; perl -0pi -e "$2" "$mt/m/$1"; cmp -s "$D/$1" "$mt/m/$1" && { bad "mutant no-op: $3"; return; }
    SDD_CHECK_MUTANT=1 SDD_SKILL_DIR="$mt/m" bash "$0" >/dev/null 2>&1 && bad "mutant passed: $3" || true; }
  mut SKILL.md 's/\(references\/final-review\.md\)/(references\/final.md)/g' 'final-review pointer broken'
  mut references/final-review.md 's/`<workspace>\/final-review\.md`/the workspace/' 'final review report file dropped'
  mut SKILL.md 's/^After every review, read its review file and ledger each Minor finding\n.*\n\n//m' 'Minor-finding ledger line dropped'
  mut references/fix-loop.md 's/review-file path/review path/g' 'fix-loop review file dropped'
  mut SKILL.md 's/ Read it again before every round,/,/' 'fix-loop reread dropped'
fi

[ "$fail" -eq 0 ] && echo "sdd: OK"
exit $fail
