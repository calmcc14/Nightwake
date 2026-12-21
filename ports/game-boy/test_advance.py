"""mGBA solo and linked-console regressions."""
from advance_test_api import *
boot();frame(100)
assert state()==(0,0),state()
screenshot('title')
tap(0,START);frame(50)
assert r(0,'state')==1 and r(0,'hull')==4
x=r(0,'px');tap(0,LEFT);assert r(0,'px')<x
tap(0,BTN_B);assert r(0,'cooldown')>0
tap(0,RIGHT,12);tap(0,A,5)
assert any(block(0,'rail',72)[3::8])
screenshot('flight')

def clear_wave(i):
    tap(i,START);assert r(i,'state')==3
    block(i,'foe',25,[80,87,2,2,3]+[0]*20)
    block(i,'rail',72,[0]*72);block(i,'bolts',40,[0]*40)
    w(i,'remaining',0);w(i,'px',80);w(i,'py',105);w(i,'facing',0)
    w(i,'intro',0);w(i,'gun',0);w(i,'invuln',70)
    k=r(i,'kills')
    tap(i,START);tap(i,A,15);assert r(i,'kills')!=k
for stage in range(10):
    assert r(0,'state')==1 and r(0,'stage')==stage
    for wave in range(3):
        assert r(0,'wave')==wave
        clear_wave(0)
    if stage<9:
        assert r(0,'state')==2
        if not stage:
            screenshot('exchange')
            tap(0,A);assert block(0,'owned',148)[0]==1
        tap(0,START)
assert r(0,'state')==5
assert read_save(0,0)==ord('N') and read_save(0,2)==9
tap(0,START);tap(0,SEL);assert r(0,'code_choice')==9;tap(0,BTN_B)
print('Advance native ROM: movement, firing, dash, shop, ten-stage ending and SRAM passed.',flush=True)

def mode():
    for i in range(2):
        tap(i,A);tap(i,A);tap(i,START)
    assert state()==(7,7),state()
def lobby(host):
    tap(host,A);tap(host^1,BTN_B);frame(125)
    assert state()==(8,8) and all(r(i,'peer_ready') for i in range(2)),(state(),[r(i,'peer_ready') for i in range(2)])
    tap(host,START)
    for _ in range(100):
        if state()==(1,1):break
        frame(3)
    assert state()==(1,1),state()
    assert all(not r(i,'parcel') and not r(i,'freight_paid') for i in range(2))
def count(i):return sum(bool(x) for x in block(i,'foe',25)[2::5])
mode()
for i in range(2):w(i,'parcel',1);w(i,'freight_paid',1)
lobby(1) # software host intentionally not the physical cable clock master
word(0,'score',41);frame(48)
assert word(1,'peer_score')==41 and r(1,'handicap')==2,(word(0,'score'),word(1,'peer_score'),r(1,'handicap'),state())
word(0,'score',175);frame(48)
assert word(1,'peer_score')==175 and r(1,'handicap')==4
for _ in range(5):
    w(0,'invuln',128);w(1,'invuln',128);frame(32)
assert [count(0),count(1)]==[2,5],[count(0),count(1)]
screenshot('link',True)
frame(3700)
assert state()==(11,11) and [r(i,'vs_result') for i in range(2)]==[1,2],state()
screenshot('results',True)
tap(0,START);tap(1,START)
lobby(0);wire(0);frame(140);assert state()==(12,12),state()
print('Advance two-console SIO link: reversed roles, score sync, surge, final result and disconnect passed.',flush=True)
