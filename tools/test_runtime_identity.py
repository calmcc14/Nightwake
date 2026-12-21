"""Exercise the desktop artifact revision contract without running a game."""
import unittest
from unittest.mock import patch

from runtime_identity import verify_identity

REV = "a" * 40


class RuntimeIdentity(unittest.TestCase):
    def verify(self, version, stamp=None, revision=None):
        settings = {
            "application/config/name": "Nightwake",
            "application/config/version": version,
            "application/run/main_scene": "res://FlightDeck.tscn",
        }
        if stamp is not None:
            settings["nightwake_build/source_commit"] = stamp
        with patch("runtime_identity.runtime_identity", return_value=settings):
            return verify_identity("Nightwake.exe", "windows", version, revision)

    def test_legacy_with_no_revision_request(self):
        self.assertNotIn("nightwake_build/source_commit", self.verify("4.8.0"))

    def test_explicit_revision_requires_stamp_even_on_legacy_builds(self):
        with self.assertRaisesRegex(ValueError, "missing or invalid embedded source commit"):
            self.verify("4.8.0", revision=REV)

    def test_modern_build_requires_stamp_without_revision_request(self):
        with self.assertRaisesRegex(ValueError, "missing or invalid embedded source commit"):
            self.verify("5.0.0")

    def test_revision_requires_exact_match(self):
        self.assertEqual(self.verify("5.0.0", REV, REV)["nightwake_build/source_commit"], REV)
        with self.assertRaisesRegex(ValueError, "does not match requested"):
            self.verify("5.0.0", REV, "b" * 40)


if __name__ == "__main__":
    unittest.main()
