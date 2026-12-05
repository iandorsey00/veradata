#!/usr/bin/env python3
"""Regression tests for the public-tree gate; all examples are synthetic."""
import importlib.util
import contextlib
import io
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("publication", Path(__file__).with_name("check-publication.py"))
publication = importlib.util.module_from_spec(spec)
spec.loader.exec_module(publication)


class PublicationTests(unittest.TestCase):
    def test_private_artifacts(self):
        for path in ("private/notes.md", "local-data/test.txt", "Example.VERADATA", "vault.json.history/1.json",
                     "vault.json.evidence/fake.pdf", "vault.json.export-presets/a.json", "data/.env.local",
                     "exports/fictional.txt", "sample.veradata.bak", "test.pem", "backup.zip", "other.json"):
            with self.subTest(path=path):
                self.assertIsNotNone(publication.path_issue(path))

    def test_public_paths(self):
        for path in (*publication.PUBLIC_DATA, "Sources/VeraDataCore/Vault.swift", "AGENTS.md"):
            with self.subTest(path=path):
                self.assertIsNone(publication.path_issue(path))

    def test_secret_and_vault_signatures(self):
        for data in (b"VERADATA\x01test", b"VERADATAVAULT\x01test", b"-----BEGIN " + b"PRIVATE KEY-----",
                     b"ghp_" + b"x" * 36, b"AKIA" + b"X" * 16, b"sk-" + b"x" * 40):
            self.assertTrue(list(publication.content_issues(data)))
        self.assertFalse(list(publication.content_issues(b"fictional example")))

    def test_index_and_committed_tree(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)

            def git(*args):
                subprocess.run(["git", "-C", directory, *args], check=True,
                               stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

            git("init", "-q")
            (root / "README.md").write_text("Fictional example\n", encoding="utf-8")
            git("add", "README.md")
            git("-c", "user.name=Test", "-c", "user.email=test@example.invalid", "commit", "-qm", "Initial fixture")
            # A safe working copy must not hide a risky staged file.
            (root / "README.md").write_bytes(b"ghp_" + b"x" * 36)
            git("add", "README.md")
            (root / "README.md").write_text("Fictional example\n", encoding="utf-8")
            with patch.object(publication, "ROOT", root):
                with patch("sys.argv", ["check-publication.py"]), contextlib.redirect_stdout(io.StringIO()) as output:
                    self.assertEqual(publication.main(), 1)
                    self.assertIn("GitHub token", output.getvalue())
                    self.assertNotIn("ghp_" + "x" * 36, output.getvalue())
                with patch("sys.argv", ["check-publication.py", "--ref", "HEAD"]), contextlib.redirect_stdout(io.StringIO()):
                    self.assertEqual(publication.main(), 0)



if __name__ == "__main__":
    unittest.main()
