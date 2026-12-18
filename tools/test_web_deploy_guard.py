"""Exercise stale-candidate protection in disposable Git repos, never the user's checkout."""
from pathlib import Path
import subprocess
import tempfile
import unittest
from zipfile import ZipFile
from release_preflight import guard_web_mirror, sync_web, NAMES, WEB

class MirrorGuard(unittest.TestCase):
    def setUp(self):
        self.dir=tempfile.TemporaryDirectory();self.addCleanup(self.dir.cleanup)
        base=Path(self.dir.name);self.repo=base/"repo";self.repo.mkdir();self.docs=self.repo/"docs";self.docs.mkdir()
        self.out=base/"release";self.out.mkdir();(self.repo/"scripts").mkdir()
        (self.repo/"scripts/game.gd").write_text("initial",encoding="utf-8")
        for n in WEB:(self.docs/n).write_bytes(b"old" if n!="nes-controller.js" else b"// controller\n")
        self.git("init","-q");self.git("config","core.autocrlf","false");self.git("add",".");self.commit()
        self.rev=self.git("rev-parse","HEAD").strip()
        with ZipFile(self.out/NAMES["web"],"w") as z:
            for n in WEB:z.writestr(n,b"new" if n!="nes-controller.js" else b"// controller\n")
    def git(self,*args):
        return subprocess.check_output(["git","-c","user.name=Test","-c","user.email=test@example.invalid","-c","commit.gpgSign=false",*args],cwd=self.repo,text=True)
    def commit(self):self.git("commit","-qm","fixture")
    def guard(self):return guard_web_mirror(self.repo,self.docs,self.out,self.rev)
    def test_clean_and_pages_only_commit_and_idempotent_mirror(self):
        self.guard();(self.repo/"README.md").write_text("manual",encoding="utf-8");self.git("add","README.md");self.commit();self.guard()
        sync_web(self.out,self.docs);self.guard()
    def test_old_commit_after_gameplay_fix(self):
        (self.repo/"scripts/game.gd").write_text("fixed",encoding="utf-8");self.git("add","scripts/game.gd");self.commit()
        with self.assertRaisesRegex(ValueError,"game source differs"):self.guard()
        self.assertEqual((self.docs/"index.pck").read_bytes(),b"old")
    def test_uncommitted_inputs(self):
        (self.repo/"scripts/fix.gd").write_text("new",encoding="utf-8")
        with self.assertRaisesRegex(ValueError,"new game inputs"):self.guard()
        self.git("add","scripts/fix.gd")
        with self.assertRaisesRegex(ValueError,"game source differs"):self.guard()
    def test_protect_generated_edit(self):
        (self.docs/"index.html").write_text("user edit",encoding="utf-8")
        with self.assertRaisesRegex(ValueError,"local edits"):self.guard()
        self.git("add","docs/index.html")
        with self.assertRaisesRegex(ValueError,"staged"):self.guard()
        self.assertEqual((self.docs/"index.html").read_text(encoding="utf-8"),"user edit")
if __name__=="__main__":unittest.main()
