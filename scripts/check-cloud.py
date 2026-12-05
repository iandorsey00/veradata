#!/usr/bin/env python3
"""Run portable VeraData checks; no native Swift or Apple SDK tests."""
import json
from pathlib import Path
import subprocess
import sys

from jsonschema.validators import validator_for

ROOT = Path(__file__).resolve().parents[1]


def main():
    for script in ("check-portability.py", "check-publication.py", "test-publication.py"):
        subprocess.run([sys.executable, str(ROOT / "scripts" / script)], check=True)
    for schema_path, fixture_path in (
        ("schema/vault-v1.schema.json", "Sources/VeraDataApp/Resources/demo.json"),
        ("schema/change-set-v1.schema.json", "examples/change-set.json"),
    ):
        schema = json.loads((ROOT / schema_path).read_text(encoding="utf-8"))
        fixture = json.loads((ROOT / fixture_path).read_text(encoding="utf-8"))
        validator = validator_for(schema)
        validator.check_schema(schema)
        if not validator(schema).is_valid(fixture):
            raise SystemExit(f"Fixture does not conform to {schema_path} (values omitted).")
        print(f"Schema and fictional fixture verified: {schema_path}")
    print("Portable checks passed. Native Swift, macOS, and iPhone tests were not run.")


if __name__ == "__main__":
    main()
