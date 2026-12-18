"""Small offline fixtures for release gates. No console or device is required."""
import json
from pathlib import Path
import struct
import tempfile
import unittest
from zipfile import ZipFile
import release_preflight as gate

SHA="c"*40; V="4.5.0"
class ReleaseGate(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.p=Path(self.temp.name); self.exe=self.p/"Nightwake.exe"
        pe=bytearray(2048);pe[:2]=b"MZ";struct.pack_into("<I",pe,60,128);pe[128:134]=b"PE\0\0\x64\x86"
        self.exe.write_bytes(pe); self.row={"name":self.exe.name, "sha256":gate.digest(self.exe),"bytes":len(pe)}
        self.data={"version":V,"git_commit":SHA,"godot":"4.7.2.stable.fixture","artifacts":[self.row]};self.write()
    def write(self): (self.p/"manifest.json").write_text(json.dumps(self.data))
    def run_gate(self): return gate.validate(self.p,SHA,V,["windows"])
    def test_manifest_and_pe(self): self.assertIn("Nightwake.exe",self.run_gate())
    def test_wrong_revision(self):
        self.data["git_commit"]="a"*40;self.write()
        with self.assertRaisesRegex(ValueError,"another release"): self.run_gate()
    def test_corrupt_equal_size(self):
        self.exe.write_bytes(b"x"*2048)
        with self.assertRaisesRegex(ValueError,"SHA-256"):self.run_gate()
    def test_mislabeled_binary(self):
        self.exe.write_bytes(b"x"*2048);self.row["sha256"]=gate.digest(self.exe);self.write()
        with self.assertRaisesRegex(ValueError,"header"):self.run_gate()
    def test_duplicate(self):
        self.data["artifacts"].append(self.row);self.write()
        with self.assertRaisesRegex(ValueError,"duplicate"):self.run_gate()
    def test_unlisted_file(self):
        (self.p/"staging-notes.txt").write_text("unpublished")
        with self.assertRaisesRegex(ValueError,"unexpected file"):self.run_gate()
    def test_reject_zip_paths(self):
        with ZipFile(self.p/"bad.zip","w") as z:z.writestr("../spoof","x")
        with ZipFile(self.p/"bad.zip") as z, self.assertRaisesRegex(ValueError,"unexpected path"):gate.archive_names(z)
    def test_sync_preserves_controller_and_docs(self):
        d=self.p/"docs"; d.mkdir(); helper=d/"nes-controller.js";helper.write_bytes(b"// helper\r\n")
        keep=d/"README.md";keep.write_text("manual")
        with ZipFile(self.p/gate.NAMES["web"],"w") as z:
            for n in sorted(gate.WEB):z.writestr(n,b"// helper\n" if n==helper.name else b"game")
        gate.sync_web(self.p,d);self.assertEqual(keep.read_text(),"manual")
        self.assertEqual(helper.read_bytes(),b"// helper\r\n");self.assertEqual((d/"index.pck").read_bytes(),b"game")
        helper.write_text("// changed")
        with self.assertRaisesRegex(ValueError,"helper differs"):gate.sync_web(self.p,d)
if __name__=="__main__":unittest.main()
