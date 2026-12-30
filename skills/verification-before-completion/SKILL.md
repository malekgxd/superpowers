---
name: verification-before-completion
description: Use when about to claim work is complete, fixed, or passing, before committing or creating PRs - requires running verification commands and confirming output before making any success claims; evidence before assertions always
---

# Verification Before Completion

## Overview

**Core principle:** Evidence before claims, always.

**Violating the letter of this rule is violating the spirit of this rule.**

## The Iron Law

```
NO COMPLETION CLAIMS WITHOUT FRESH VERIFICATION EVIDENCE
```

If you haven't run the verification command in this message, you cannot claim it passes.

## The Gate Function

```
BEFORE claiming any status or expressing satisfaction:

1. IDENTIFY: What command proves this claim?
2. RUN: Execute the FULL command (fresh, complete)
3. READ: Full output, check exit code, count failures
4. VERIFY: Does output confirm the claim?
   - If NO: State actual status with evidence
   - If YES: State claim WITH evidence
5. ONLY THEN: Make the claim

Skip any step = lying, not verifying
```

## After review fixes

Run this after the fix commit exists.

1. Run the normal full suite on the fix commit. Always: the check below is extra and never replaces this run.
2. Run this skill's old-tests script by its absolute path, from the working tree that holds the fix commit: `bash <this skill's base directory>/scripts/old-tests <reviewed sha> <fix sha> -- <suite command>`.
3. It prints `no test file changed` (or that the fix only added tests) and exits 0 when there is nothing to compare: say so and go on.
4. Otherwise it runs the suite at the reviewed commit, then on the fix commit with every modified, renamed or deleted test file put back as it was (added tests stay), each in a worktree it removes itself. It prints one `STILL PASSES` or `REGRESSED` line per test that passed at the reviewed commit and exits 1 on any `REGRESSED`.
5. Exit 3 is `UNVERIFIED`, not a pass: git could not list the changes, or the baseline run printed no per-test pass line, so nothing was compared. Fix the cause (usually `-p`) and run it again; if it is still 3, or the script is missing, stop and hand your human partner the output. Never go on as if it had passed.
6. Every `REGRESSED` line is fixed in a follow-up commit or listed with its reason. Never report the check as passed on the suite's summary line or on a run you did by hand instead.
7. `-t <regex>` names the repo's test files and `-p <regex>` the runner's pass lines when the defaults miss them. A pass line names one test: a bare `PASS`/`OK` and go's per-package `ok` line never count, so make the runner print one line per test (`go test -v`). Setup the suite needs outside git (installed dependencies) goes into the suite command.

## The real thing

Before "done", one run against the real artifact (the running app, the live URL, the real data). If that cannot run here, the manual steps are listed and the claim says so.

## Common Failures

| Claim | Requires | Not Sufficient |
|-------|----------|----------------|
| Tests pass | Test command output: 0 failures | Previous run, "should pass" |
| Linter clean | Linter output: 0 errors | Partial check, extrapolation |
| Build succeeds | Build command: exit 0 | Linter passing, logs look good |
| Bug fixed | Test original symptom: passes | Code changed, assumed fixed |
| Regression test works | Red-green cycle verified | Test passes once |
| Agent completed | VCS diff shows changes | Agent reports "success" |
| Requirements met | Line-by-line checklist | Tests passing |

## Red Flags - STOP

- Using "should", "probably", "seems to"
- Expressing satisfaction before verification ("Great!", "Perfect!", "Done!", etc.)
- About to commit/push/PR without verification
- Trusting agent success reports
- Relying on partial verification
- Thinking "just this once"
- Tired and wanting work over
- **ANY wording implying success without having run verification**

## Rationalization Prevention

| Excuse | Reality |
|--------|---------|
| "Should work now" | RUN the verification |
| "I'm confident" | Confidence ≠ evidence |
| "Just this once" | No exceptions |
| "Linter passed" | Linter ≠ compiler |
| "Agent said success" | Verify independently |
| "I'm tired" | Exhaustion ≠ excuse |
| "Partial check is enough" | Partial proves nothing |
| "Different words so rule doesn't apply" | Spirit over letter |

## Key Patterns

**Tests:**
```
✅ [Run test command] [See: 34/34 pass] "All tests pass"
❌ "Should pass now" / "Looks correct"
```

**Regression tests (TDD Red-Green):**
```
✅ Write → Run (pass) → Revert fix → Run (MUST FAIL) → Restore → Run (pass)
❌ "I've written a regression test" (without red-green verification)
```

**Build:**
```
✅ [Run build] [See: exit 0] "Build passes"
❌ "Linter passed" (linter doesn't check compilation)
```

**Requirements:**
```
✅ Re-read plan → Create checklist → Verify each → Report gaps or completion
❌ "Tests pass, phase complete"
```

**Agent delegation:**
```
✅ Agent reports success → Check VCS diff → Verify changes → Report actual state
❌ Trust agent report
```

## When To Apply

**ALWAYS before:**
- ANY variation of success/completion claims
- ANY expression of satisfaction
- ANY positive statement about work state
- Committing, PR creation, task completion
- Moving to next task
- Delegating to agents

**Rule applies to:**
- Exact phrases
- Paraphrases and synonyms
- Implications of success
- ANY communication suggesting completion/correctness
