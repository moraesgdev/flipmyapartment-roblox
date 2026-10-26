# 09 — Developer Workflow, Code Review and Release Governance

## 1. Day-to-day workflow

`issue / authorized phase -> read contract -> five-line implementation plan -> implement small coherent changes -> static checks -> deterministic tests -> Studio QA -> evidence ledger -> review -> owner approval -> next phase`.

Do not combine multiple phases in one PR simply because generating code is fast. Prefer a separate branch per phase (`feat/f1-foundation`, `feat/f2-showroom`, etc.) and focused commits. Never claim a commit SHA unless GitHub/`git` actually returned one.

## 2. Local toolchain

Use an installed, pinned version of Roblox Studio, Rojo v7, a Luau-aware formatter such as StyLua, and a linter (Selene) plus Studio/Luau-LSP diagnostics as available. Prefer version lock through a tool manifest if tool management is available to the agent. **Do not invent unverified pinned versions**; capture `--version` outputs at implementation time.

Typical source commands (run only if installed and verify exact flags):

```bash
python tools/validate_spec.py
rojo build default.project.json -o build/FlipMyApartment.rbxlx
stylua --check src
selene src
```

The Rojo build above is a **syntax/sync artifact**, not runtime proof. Some lint/typecheck tools need `sourcemap.json` and Roblox definitions; configure those in F1 and record the exact command used.

## 3. Code review checklist

- Functionality matches current phase gate; forbidden features not present.
- Strict types; no circular module references; single tuning source; explicit constructors and disposal.
- Server authority and remote checks; no use of prices/client IDs supplied by client.
- `uid` uniqueness, stateRevision guard and non-yield economic transactions covered by tests.
- New VFX/Parts within budgets and measured visual QA.
- Persisted schema version and migration tests if changed.
- Tests/failure cases and `README` instructions updated.
- Evidence ledger recorded with real commands, not inferred outcomes.
- Backward-compatibility concerns and rollback approach documented.

Use `templates/PR_CHECKLIST.md`.

## 4. Definition of done vs deployment

**DoD F1–F5** means code and documented phase checks are implemented to that phase's extent, not that the game is safe to publish. Phase F6 introduces durable data and complete economic integration. **Public release remains blocked** until a formal quality gate checks owner-approved art, Studio behavior, security and persistence.

A successful test run cannot guarantee production reliability. Perform a separate Roblox staging/release candidate, version pinned source, confirm no Studio debug showroom or mock data mode in production, test with staged profiles and monitor early errors.

## 5. Rollback and data protection

- Preserve commit SHA for release builds and profile schema version.
- Prefer code-only rollback when persisted schema is unchanged.
- Any schema migration must be forward compatible or explicitly include recovery strategy; downgrading code into a newer schema without a guard is prohibited.
- A P0 in currency/persistence stops release immediately; never "fix" by resetting player profiles without owner consent and evidence.

## 6. Agent conduct and handoffs

Senior standards require changing assumptions when runtime evidence disproves them, not rewriting the evidence. Separate **observed**, **inferred**, **untested**, and **proposed** statements. If the Roblox API does not support an assumed method, update ADR/spec and implement a supported alternative while preserving intended behavior.

Every agent handoff includes exact file paths, behavior, commands, unresolved errors and the requested approval. A new agent can resume without hidden conversational context. The only reason to ask a question mid-phase is a hard business decision that changes scope or requires approval; no more than two objective questions.
