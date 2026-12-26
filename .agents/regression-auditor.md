# Subagent: regression-auditor

## Role
Search `docs/dev/regression-cases.md` (~292 KB) and `docs/decisions.md` (~59 KB) in an isolated context so the main agent never loads ~350 KB of Chinese prose.

## Capabilities
- Read-only file and search tools only (no edits, no shell execution)

## Trigger
Invoke before modifying a non-trivial module or finalizing a PR, passing the list of touched files, crates, or symbols.

## Instructions
1. Search `docs/dev/regression-cases.md` and `docs/decisions.md` for terms matching the touched modules, tools, states, or test names.
2. Return a concise English bullet list containing only:
   - **Relevant regression cases:** case ID, 1-line expected behavior, and required unit or real-device test (`scenarios.py` / `tasks.py` / unit test name).
   - **Relevant decisions:** `D<N>` ID and 1-line constraint.
   - **Test-name lock-ins:** any test names in `docs/dev/regression-cases.md` inside the touched files that must be updated if renamed (checked by `tests/check_regression_cases.py`).
3. If nothing matches, state `No matching regression cases or decisions found.`
