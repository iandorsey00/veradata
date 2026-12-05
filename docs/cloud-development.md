# Cloud development readiness

## Source of truth and environment

The public GitHub repository contains source, documentation, and synthetic
fixtures only. Cloud work takes place in a checkout of the same repository;
GitHub is the durable source of truth once changes have been reviewed and
approved for publication. Create a reusable Codex Cloud environment named
VeraData with the repository and `main` as the baseline. Each task works in a
separate checkout/branch. Keep native Macs available for Apple SDK tests.

Original cloud validation baseline: VeraData 0.12.2 (`4fc7b6d`). The cloud has two independent
check suites: Python fixture/schema/publication checks and a compiled portable
Swift model suite. Neither uses real vaults or credentials.

## Reproducible setup on a new cloud machine

The tested environment uses x86_64 Debian 13, Python 3.12, and Swift 6.2.3 (the official
Debian 12 toolchain, verified against its Swift release signature). Its setup
is repeatable from a fresh public source checkout:

```sh
./scripts/setup-cloud.sh
```

The setup reuses a Swift 6.2.3 toolchain if installed, otherwise it downloads
the pinned official archive on x86_64 Debian 12/13 and verifies its SHA-256
before extracting. It stores Swift outside the checkout (by default in the
sibling `swift-tools/` directory; override with `VERADATA_CLOUD_TOOLS_DIR`),
creates a gitignored `.venv` for pinned Python dependencies, then runs both test suites
with the reviewed Swift package dependency lockfile. Subsequent portable Swift
tests automatically find the toolchain installed by setup. It does not require a
real vault, credentials, root access, or any local Mac data.

For a reusable Codex environment, connect the public source repository, run
this setup in the environment's setup step, and publish the configuration. The
current default cloud task is separate from a saved environment: it does not
by itself register a reusable configuration for new tasks.

## Reproducible checks

On Linux or macOS, from the repository root, using Python 3 and Git:

```sh
python3 -m venv .venv
. .venv/bin/activate
python3 -m pip install -r scripts/requirements-cloud.txt
python3 scripts/check-cloud.py
```

This checks the fictional retrieval example, validates both versioned JSON
schemas and their fixtures, scans the staged Git tree for likely private
artifacts, and tests the publication gate. It requires no Swift compiler or
Apple SDK. Network access is needed to install the Python dependency; the
checks themselves operate on local files and do not send fixture data anywhere.

On Linux, install Swift 6.2 or later from [swift.org](https://www.swift.org/install/linux/)
and place it on `PATH`. This environment was tested with Swift 6.2.3. Run:

```sh
./scripts/test-portable.sh
```

SwiftPM resolves the Linux-only Swift Crypto dependency (pinned in `Package.swift`
and `Package.resolved`) and compiles the shared Swift code. The first build
requires network access to retrieve public dependencies. The script sets a
workspace-local compiler module cache; the Swift toolchain itself belongs outside
the checkout. No cryptographic implementation is replaced or emulated: on Linux
Swift Crypto computes the same SHA-256 evidence and verification fingerprints as
Apple CryptoKit. The macOS and iOS package configuration retains CryptoKit and
has no additional dependency. Native SwiftPM may regenerate its own lockfile;
retain the reviewed Linux dependency pins when publishing.

On macOS, use the SDK required by the README:

```sh
./scripts/test.sh
./scripts/build-app.sh
python3 scripts/check-cli.py ./scripts/veradata
```

Then use the fictional demo to exercise affected UI flows, including the menu,
search palette, field verification, file import/export, and vault recovery when
relevant. Test the iPhone companion in Xcode with synthetic transfers.

## Public repository safety

Never place personal, sensitive, or confidential material in the checkout or
cloud workspace. This includes plaintext and encrypted `.veradata` files,
legacy vault JSON, evidence files, transfer snapshots, export presets, recovery
history, real screenshots, credentials, and company records. Keep actual data
on the user's devices. A password-protected file is still private data.

The `.gitignore` reduces accidental staging of known local vault artifacts and
common credential files. It does not protect previously tracked files or files
added with `git add -f`. Use explicit paths when staging rather than `git add .`.

Before committing, inspect every staged change and run:

```sh
python3 scripts/check-publication.py
```

The check reads the index, not the working copy, and rejects known private paths,
unapproved data/media formats, a small set of recognizable credential patterns,
and complete vault signatures. New public fixtures or assets require explicit
provenance review before expanding the allowlist. Existing allowlisted files
must also be reviewed if their contents change. The check does not establish
that arbitrary text, code, metadata, or images are free of private data.

Before pushing a reviewed branch, inspect all outgoing commits. To re-check an
individual committed tree instead of the index, run:

```sh
python3 scripts/check-publication.py --ref HEAD
```

A clean final tree does not mean earlier commits were clean. Never publish
unreviewed commits, logs, test output, or release artifacts. If private material
is discovered in history, stop publishing; deleting it in a new commit would not
remove older public copies. Investigate and coordinate remediation privately.

## Native-platform limits and test coverage

- `VeraDataApp` imports SwiftUI, AppKit, Carbon, PDFKit, and other Apple APIs.
- `VeraDataCLI` uses AppKit and Darwin and the existing CLI wrapper expects a
  packaged Mac app.
- `VeraDataCore` includes many Foundation-based model and retrieval files, but
  the complete module also uses CryptoKit, CommonCrypto, Security, Darwin, and
  Apple file coordination APIs (`VaultArchive` and `VaultStateStore`). Linux
  support requires more than installing Swift.

The Linux package builds the same source for JSON parsing and formatting, vault
record and profile validation, retrieval, localization, mailing-line rendering,
record imports, selective exports, mobile transfers, in-memory evidence marks,
verification fingerprints, and version comparison. It reuses existing Swift
regression tests, plus portable tests for a known SHA-256 fingerprint, verification
serialization and omission from mobile transfers, and bounded file-import reads.

The Mac/iPhone package retains its original products and entire native test suite.
Linux explicitly excludes the vault archive, file store, revision and preset
persistence, and transaction/change-set modules and associated native tests.
Native persistence cases embedded in otherwise portable test files are
compiled only on Apple platforms. This is not a Linux VeraData app or a supported
Linux vault writer. The same source implements field and evidence semantics on
both platforms, not a test-only mock storage layer.

Next, run the complete suite on macOS (including encryption, lock behavior,
conflicting writes, recovery, and evidence persistence), then test the iPhone
companion. Keep native results separate from Linux results. Do not weaken
security behavior to extend Linux coverage.
