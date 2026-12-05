# VeraData development instructions

VeraData is a local-first macOS app with a read-only iPhone companion, a CLI,
and a shared Swift core. Preserve the existing vault format, privacy model,
localization (English and Simplified Chinese), and platform requirements.

## Public repository boundary

- Use only clearly fictional test records and synthetic evidence. Never copy a
  real vault, backup, export, evidence document, preset, revision history,
  personal record, credential, or confidential material into this repository,
  including encrypted vaults. Keep private files outside the checkout.
- Use `private/` or `local-data/` only for disposable local synthetic artifacts;
  do not place real data in a cloud environment.
- Before committing, review the entire staged diff and run
  `python3 scripts/check-publication.py`. Review binary assets visually and
  confirm fixture provenance. Before pushing, inspect every outgoing commit,
  not just the final tree. Automated checks are not proof that data is safe.
- Do not publish a branch, commit, release, or other artifact without the
  user's authorization. Never print sensitive data in logs or error reports.

## Verification

- Fresh Linux/cloud checkout: `./scripts/setup-cloud.sh` reproduces the verified
  toolchain and runs both portable suites with pinned dependencies.
- Linux/cloud: `python3 -m pip install -r scripts/requirements-cloud.txt`
  (prefer a virtual environment), then `python3 scripts/check-cloud.py` and
  `./scripts/test-portable.sh` with Swift 6.2 or later on PATH.
- macOS: `./scripts/test.sh`, `./scripts/build-app.sh`, and
  `python3 scripts/check-cli.py ./scripts/veradata`.
- iPhone: open `iOS/VeraData.xcodeproj` on a Mac and use the VeraDataPhone scheme.
- Clearly distinguish portable fixture/schema checks from compiled Swift or
  native UI tests. Do not skip or weaken security behavior just to make Linux
  tests pass. See `docs/cloud-development.md` for details.
