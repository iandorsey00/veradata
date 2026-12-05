#!/usr/bin/env python3
"""Check Git's staged tree (or a committed tree) for likely private artifacts.

This conservative gate is not a secret scanner or a substitute for human review.
Only paths and rule names are reported; matched contents are never printed.
"""
import argparse
import re
import subprocess
from pathlib import Path, PurePosixPath

ROOT = Path(__file__).resolve().parents[1]
PUBLIC_DATA = {
    "Assets/VeraData.icns",
    "Assets/VeraData.png",
    "Sources/VeraDataApp/Resources/demo.json",
    "docs/portfolio/screenshots/01-employment-record.png",
    "examples/change-set.json",
    "examples/record-import.json",
    "iOS/Assets.xcassets/AppIcon.appiconset/AppIcon.png",
    "iOS/Assets.xcassets/AppIcon.appiconset/Contents.json",
    "iOS/Assets.xcassets/Contents.json",
    "iOS/Info.plist",
    "schema/change-set-v1.schema.json",
    "schema/vault-v1.schema.json",
    "scripts/Info.plist",
}
PRIVATE_DIRS = {"private", "local-data", "backups", "exports", "credentials", "secrets"}
PRIVATE_SUFFIXES = (".veradata", ".veradatavault", ".evidence", ".history", ".export-presets")
REVIEW_SUFFIXES = {
    ".json", ".jsonl", ".json5", ".csv", ".tsv", ".xlsx", ".xls", ".docx", ".doc",
    ".pdf", ".png", ".jpg", ".jpeg", ".gif", ".webp", ".heic", ".tiff", ".svg", ".icns",
    ".plist", ".zip", ".tar", ".gz", ".7z", ".rar", ".db", ".sqlite", ".sqlite3", ".dump",
    ".pem", ".key", ".p12", ".pfx", ".mobileprovision", ".log",
}
SECRET_PATTERNS = {
    "private-key header": re.compile(rb"(?m)^-----BEGIN (?:[A-Z0-9]+ )*PRIVATE KEY-----"),
    "GitHub token": re.compile(rb"\b(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,})\b"),
    "AWS access key": re.compile(rb"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b"),
    "OpenAI-style key": re.compile(rb"\bsk-(?:proj-|svcacct-)?[A-Za-z0-9_-]{32,}\b"),
}


def path_issue(name):
    path = PurePosixPath(name)
    parts = tuple(part.lower() for part in path.parts)
    if any(part in PRIVATE_DIRS or part.endswith(PRIVATE_SUFFIXES) or
           ".veradata." in part or ".veradatavault." in part or
           part == ".env" or part.startswith(".env.") or
           part == ".vault.lock" or part.startswith(".veradata-write-")
           for part in parts):
        return "private artifact path"
    if path.suffix.lower() in REVIEW_SUFFIXES and name not in PUBLIC_DATA:
        return "unapproved data, media, or credential file type"
    return None


def content_issues(data):
    if data.startswith((b"VERADATA\x01", b"VERADATAVAULT\x01")):
        yield "complete vault signature"
    for name, pattern in SECRET_PATTERNS.items():
        if pattern.search(data):
            yield name


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def entries(ref):
    if ref is None:
        raw = git("ls-files", "--stage", "-z")
        for entry in raw.split(b"\0"):
            if entry:
                metadata, path = entry.split(b"\t", 1)
                mode, oid, stage = metadata.decode("ascii").split()
                yield path.decode("utf-8", errors="surrogateescape"), mode, oid, stage
    else:
        revision = git("rev-parse", "--verify", "--end-of-options", ref + "^{tree}").strip().decode("ascii")
        for entry in git("ls-tree", "-r", "-z", revision).split(b"\0"):
            if entry:
                metadata, path = entry.split(b"\t", 1)
                mode, _, oid = metadata.decode("ascii").split()
                yield path.decode("utf-8", errors="surrogateescape"), mode, oid, "0"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ref", help="Check a committed tree instead of the index")
    args = parser.parse_args()
    count = 0
    failures = 0
    for path, mode, oid, stage in entries(args.ref):
        count += 1
        issue = path_issue(path)
        if stage != "0" or mode not in {"100644", "100755"}:
            issue = "unmerged or non-regular Git entry"
        if issue:
            print(f"BLOCK: {path!r}: {issue}")
            failures += 1
            continue
        for issue in content_issues(git("cat-file", "blob", oid)):
            print(f"BLOCK: {path!r}: {issue}")
            failures += 1
    if failures:
        print(f"Publication check blocked: {failures} finding(s). Review privately.")
        return 1
    print(f"Publication check passed for {count} tracked entries; manual review is still required.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
