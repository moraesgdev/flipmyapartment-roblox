# Evidence Ledger — Template

Log **facts that were actually observed**, never expected outcomes copied from the specification.

| Evidence ID | Date/time | Requirement / test | Class E0–E5 | Tool / environment | Command or reproducible steps | Result and direct artifact | Limits |
|---|---|---|---|---|---|---|---|
| EV-0001 | YYYY-MM-DD | FR-03 / data | E2 | local Python | `python tools/validate_spec.py` | PASS / link to log | does not prove Studio |

## Claim classifier

- **Observed:** console output, source, screenshot, Studio action actually seen.
- **Inferred:** follows from observed evidence but is not separately measured; explain reasoning.
- **Planned:** intent/contract only, not a tested feature.
- **Blocked / NOT RUN:** verification step could not be performed; state what is missing.

Attach real screenshots, test logs and source commits without reconstructing or fabricating them. No misleading filenames like `runtime_pass.png` for an AI concept image.
