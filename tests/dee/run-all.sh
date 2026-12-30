#!/usr/bin/env bash
# All fork-edit checks. Exit non-zero on the first failure.
set -euo pipefail
cd "$(dirname "$0")"
for t in check-brainstorming.sh check-debugging.sh check-tdd.sh check-review.sh check-plans.sh check-sdd.sh check-gate.sh check-finishing.sh; do bash "$t"; done
bash ../old-tests/test-old-tests.sh
bash ../skill-size/test-skill-size.sh  # every SKILL.md under the compaction cut, not only brainstorming
python3 check-version.py
echo "fork checks: ALL OK"
