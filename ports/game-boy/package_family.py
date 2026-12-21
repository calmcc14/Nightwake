"""Verify all release fixtures completed and bundle redistributable project files only."""
from pathlib import Path
import hashlib,zipfile
BASE=Path(__file__).resolve().parent
NAME='Nightwake-5.0-Game-Boy-Family-Pilot-Cards.zip'
checks={'dmg-test':'All ten secondaries triggered','cgb-test':'All ten secondaries triggered','advance-test':'final result and disconnect passed','link-test':'mid-match cable disconnect passed','wing-test':'new-run reset','wing-color-test':'new-run reset','wing-advance-test':'no auto-repeat','ace-dmg':'without inventing stamps','ace-color':'without inventing stamps','ace-advance':'signed ten-stage stamp extension','freight-dmg':'gauntlet isolation','freight-color':'gauntlet isolation','freight-advance':'gauntlet isolation','circuit-dmg':'death/retry on every route','circuit-color':'death/retry on every route','circuit-advance':'death/retry on every route'}
checks.update({k:'all three ship rebates' for k in ['winglink-dmg','winglink-color','winglink-advance']})
checks.update({k:'real-time solo trial' for k in ['trial-dmg','trial-color','trial-advance']})
checks.update({k:'two native Pilot Cards' for k in ['cards-dmg','cards-color','cards-advance']})
def build():
 for name,needle in checks.items():
  s=(BASE/(name+'.log')).read_text();assert needle in s and 'Traceback' not in s,name
 files={n:BASE/n for n in ['Makefile','README.txt','README-GameBoy-Link.txt','TESTING.txt','CATALOG.tsv','Nightwake-Advance.sym','Nightwake-GameBoy.noi','Nightwake-GameBoyColor.noi','Nightwake-GameBoy.gb','Nightwake-GameBoyColor.gbc','Nightwake-Advance.gba']}
 for pat in ['src/*','advance/*','*.py','*.h','test_*.c']:
  for p in BASE.glob(pat):
   if p.is_file():files[p.relative_to(BASE).as_posix()]=p
 for p in [*[BASE/(x+'.log') for x in checks],*BASE.glob('*freight*.png'),*BASE.glob('*wingmates.png'),*BASE.glob('*circuit*.png'),*BASE.glob('*wing-link*.png'),*BASE.glob('*score-trial*.png'),*BASE.glob('*pilot-cards*.png')]:
  files['verification/'+p.name]=p
 data={n:p.read_bytes() for n,p in files.items()}
 data['SHA256SUMS.txt']=''.join(hashlib.sha256(b).hexdigest()+'  '+n+'\n' for n,b in sorted(data.items())).encode()
 with zipfile.ZipFile(BASE/NAME,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=9) as z:
  for n,b in sorted(data.items()):
   info=zipfile.ZipInfo(n,(2026,12,18,0,0,0));info.compress_type=zipfile.ZIP_DEFLATED
   z.writestr(info,b,compresslevel=9)
 with zipfile.ZipFile(BASE/NAME) as z:
  assert z.testzip() is None
  assert all(z.read(n)==b for n,b in data.items())
 print(f'{len(checks)} suites verified, {len(data)} members, SHA256 {hashlib.sha256((BASE/NAME).read_bytes()).hexdigest()}, {(BASE/NAME).stat().st_size} bytes, {NAME}')
if __name__=='__main__':build()
