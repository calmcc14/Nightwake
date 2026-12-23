"""Verify the real startup ROM-bank transition and tile upload on DMG/CGB."""
import re
import shutil
import tempfile
from pathlib import Path
import test_gb as g

def rom_offset(symbol):
    address = g.labels[symbol]
    assert address >> 16 == 2
    return 0x8000 + (address & 0x3fff)

# Fixed sections must not grow into ordinary gameplay code, which currently
# spans banks 0 and 1. No linker overlap or accidental bank-1 code overflow.
sections = {n: (int(a,16), int(z,16)) for n,a,z in re.findall(
    r'^(_[A-Z0-9_]+)\s+([0-9A-F]+)\s+([0-9A-F]+) =', g.rom.with_suffix('.map').read_text(), re.M)}
for name in ('_HOME','_INITIALIZER','_GSINIT','_GSFINAL'):
    if name in sections:
        address,size=sections[name]
        assert 0x200 <= address and address+size <= 0x500,(name,address,size)
address,size=sections['_CODE']
assert address==0x500 and address+size<=0x8000
address,size=sections['_CODE_2']
assert address==0x24000 and address+size<=0x28000
address,size=sections['_CODE_3']
assert address==0x34000 and address+size<=0x38000
for symbol in ('collect_read_bank','collect_save_bank','collect_cycle_bank'):
    assert g.labels[symbol] >> 16 == 3, symbol

# Fixed-ROM trampoline and copying routines must remain visible with bank 2 selected.
for symbol in ('__sdcc_bcall_ehl', 'set_bkg_data', 'set_sprite_data'):
    assert 0x200 <= g.labels[symbol] < 0x4000, (symbol, hex(g.labels[symbol]))
assert 'load_cart_art' in g.labels and g.labels['load_cart_art'] >> 16 == 2
bg = rom_offset('bg_art')
sprite = rom_offset('sprite_art')
assert bg+132*16 == sprite and sprite+55*16 < 0xc000
with tempfile.TemporaryDirectory() as tmp:
    g.testrom = Path(tmp)/g.rom.name
    shutil.copy(g.rom, g.testrom)
    g.run()
    g.frame(130)
    assert g.read('state') == 0 and 'PILOT CARD EDITION' in g.text(6)
    assert g.read('_current_bank') == 1
    # Signed background tile mode and sprite data have distinct VRAM regions.
    assert not (g.gb.memory[0xff40] & 0x10)
    assert bytes(g.gb.memory[0x9000:0x9800]) == g.b[bg:bg+128*16]
    assert bytes(g.gb.memory[0x8800:0x8840]) == g.b[bg+128*16:bg+132*16]
    assert bytes(g.gb.memory[0x8000:0x8370]) == g.b[sprite:sprite+55*16]
    g.tap('start')
    assert g.read('state') == 1 and g.read('_current_bank') == 1
    g.gb.stop()
print('PASS: bank 2 real art copy, fixed bank helpers and restored bank 1, bank 3 collection placement, native title and campaign launch.')
