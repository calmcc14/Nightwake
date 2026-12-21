"""Small offline fixtures for release gates. No console or device is required."""
import io
import json
from pathlib import Path
import struct
import tempfile
import unittest
from zipfile import ZipFile
import release_preflight as gate
import runtime_identity as identity

SHA="c"*40; V="4.5.0"
def fixture_pack(version, duplicate=False, revision=None):
    kv={"application/config/name":"Nightwake","application/config/version":version,"application/run/main_scene":"res://FlightDeck.tscn"}
    if revision is not None:kv["nightwake_build/source_commit"]=revision
    entry=lambda b: struct.pack("<I",len(b))+b
    cfg=b"ECFG"+struct.pack("<I",len(kv))
    for key,value in kv.items():
        val=struct.pack("<II",4,len(value))+value.encode()
        cfg+=entry(key.encode())+entry(val)
    name=b"project.binary".ljust(16,bytes(1))
    member=entry(name)+struct.pack("<QQ",0,len(cfg))+bytes(20)
    return b"GDPC"+struct.pack("<5IQQ",4,4,7,2,2,40,40+len(cfg))+cfg+struct.pack("<I",2 if duplicate else 1)+member*(2 if duplicate else 1)

class ReleaseGate(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(); self.addCleanup(self.temp.cleanup)
        self.p=Path(self.temp.name); self.exe=self.p/"Nightwake.exe"
        pe=bytearray(2048);pe[:2]=b"MZ";struct.pack_into("<I",pe,60,128);pe[128:134]=b"PE\0\0\x64\x86"
        self.pe=bytes(pe);pack=fixture_pack(V,revision=SHA);pe+=pack+struct.pack("<Q",len(pack))+b"GDPC"
        self.exe.write_bytes(pe); self.row={"name":self.exe.name, "sha256":gate.digest(self.exe),"bytes":len(pe)}
        self.data={"version":V,"git_commit":SHA,"godot":"4.7.2.stable.fixture","artifacts":[self.row]};self.write()
    def write(self): (self.p/"manifest.json").write_text(json.dumps(self.data))
    def run_gate(self): return gate.validate(self.p,SHA,V,["windows"])
    def test_manifest_and_pe(self): self.assertIn("Nightwake.exe",self.run_gate())
    def test_wrong_revision(self):
        self.data["git_commit"]="a"*40;self.write()
        with self.assertRaisesRegex(ValueError,"another release"): self.run_gate()
    def test_corrupt_equal_size(self):
        self.exe.write_bytes(b"x"*self.row["bytes"])
        with self.assertRaisesRegex(ValueError,"SHA-256"):self.run_gate()
    def test_mislabeled_binary(self):
        self.exe.write_bytes(b"x"*self.row["bytes"]);self.row["sha256"]=gate.digest(self.exe);self.write()
        with self.assertRaisesRegex(ValueError,"header"):self.run_gate()
    def test_wrong_embedded_game_even_if_manifest_is_rehashed(self):
        pack=fixture_pack("4.4.9");self.exe.write_bytes(self.pe+pack+struct.pack("<Q",len(pack))+b"GDPC")
        self.row.update(bytes=self.exe.stat().st_size,sha256=gate.digest(self.exe));self.write()
        with self.assertRaisesRegex(ValueError,"embedded game is"):self.run_gate()
    def test_executable_alignment_padding_is_zero_only(self):
        pack=fixture_pack(V)
        for pad,ok in [(bytes(4),True),(b"x",False),(bytes(16),False)]:
            payload=pack+pad
            f=io.BytesIO(self.pe+payload+struct.pack("<Q",len(payload))+b"GDPC")
            if ok:self.assertEqual(identity.settings_in_pack(f,True)["application/config/version"],V)
            else:
                with self.assertRaisesRegex(ValueError,"PCK directory"):identity.settings_in_pack(f,True)
    def test_same_version_rehashed_candidate_must_have_the_right_embedded_commit(self):
        version="4.9.0";self.data["version"]=version
        for commit,ok in [(SHA,True),("e"*40,False),(None,False),("not-a-hash",False)]:
            pack=fixture_pack(version,revision=commit)
            self.exe.write_bytes(self.pe+pack+struct.pack("<Q",len(pack))+b"GDPC")
            self.row.update(bytes=self.exe.stat().st_size,sha256=gate.digest(self.exe));self.write()
            if ok:gate.validate(self.p,SHA,version,["windows"])
            else:
                with self.assertRaisesRegex(ValueError,"embedded source commit"):gate.validate(self.p,SHA,version,["windows"])
    def test_malformed_pack(self):
        with self.assertRaisesRegex(ValueError,"project.binary"):
            identity.settings_in_pack(io.BytesIO(fixture_pack(V,True)))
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
