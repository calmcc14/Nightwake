"""Two actual emulated consoles opt into read-only cross-cartridge card showcase."""
import sys

def run(tap,get,put,word,frame,row,wire,sram,bank_check=lambda: None):
    frame(80)
    assert get(0,'state')==get(1,'state')==0
    # Seed distinct valid collection state; snapshot all battery bytes to ensure
    # showcase/offer/disconnect and incompatible traffic can't write or trade.
    for i,owned,equipped,badge in [(0,5,1,1),(1,2,2,0)]:
        put(i,'collect_owned',owned);put(i,'collect_equipped',equipped);put(i,'collect_badge',badge)
    before=[sram(i) for i in range(2)]
    def port(i):
        tap(i,'down');assert get(i,'state')==16 and 'CABLE VIEW' in row(i,17)
        tap(i,'start');assert get(i,'state')==17 and 'NO CARDS WILL MOVE' in row(i,9)
    port(0);tap(0,'a');frame(100)
    assert get(0,'state')==18 and not get(0,'peer_ready') and '--' in row(0,6)
    port(1);tap(1,'b');frame(100)
    assert all(get(i,'state')==18 and get(i,'peer_ready') for i in range(2))
    assert row(0,6)[11:14]=='YES' and row(0,6)[16:18]=='NO'
    assert row(0,7)[11:13]=='NO' and row(0,7)[16:19]=='YES'
    assert row(1,8)[11:13]=='NO' and row(1,8)[16:19]=='YES'
    assert row(1,9)[16:19]=='YES'
    assert word(0,'peer_score')==18 and word(1,'peer_score')==77
    # Each can only show its owned card. Peer sees the actual transmitted selection.
    tap(0,'a');frame(32);assert 'RAIL' in row(1,12);bank_check()
    tap(0,'a');frame(32);assert 'BULWARK' in row(1,12);bank_check()
    tap(1,'a');frame(32);assert 'SWIFT' in row(0,12);bank_check()
    tap(0,'a');frame(32);assert 'NONE' in row(1,12);bank_check()
    assert all('PREVIEW ONLY' in row(i,14) for i in range(2))
    wire(False);frame(150)
    assert all(not get(i,'peer_ready') and '--' in row(i,12) for i in range(2))
    wire(True);frame(100)
    assert all(get(i,'peer_ready') for i in range(2))
    # Exit one view and try an actual Versus lobby; incompatible packet types
    # must remain disconnected instead of an accidental match or bogus cards.
    tap(0,'b');tap(0,'b')
    tap(0,'a');tap(0,'a');tap(0,'start');tap(0,'a');frame(180)
    assert get(0,'state')==8 and get(1,'state')==18
    assert not get(0,'peer_ready') and not get(1,'peer_ready')
    tap(0,'start');assert get(0,'state')==8
    tap(0,'b');tap(0,'select');tap(0,'a')
    tap(1,'b');tap(1,'b')
    # Reversed host and guest choices. Both enter from campaign collection again.
    port(1);tap(1,'a');port(0);tap(0,'b');frame(130)
    assert all(get(i,'peer_ready') and get(i,'state')==18 for i in range(2))
    assert [get(i,'collect_owned') for i in range(2)]==[5,2]
    assert [get(i,'collect_equipped') for i in range(2)]==[1,2]
    assert [get(i,'collect_badge') for i in range(2)]==[1,0]
    assert [sram(i) for i in range(2)]==before
    print('PASS: real paired cable Card View, two opt-ins, ownership/badge, owned offer cycle, unplug/reconnect without stale display, VS packet rejection, reversed roles, no inventory or SRAM mutation.')

if '--gba' in sys.argv:
    sys.argv.remove('--gba');import advance_test_api as a
    a.boot()
    def row(i,y):return ''.join(chr(a.readb(i,0x0600f800+(32*(y+1)+x+5)*2)) for x in range(20))
    run(lambda i,k:a.tap(i,{'a':a.A,'b':a.BTN_B,'down':a.DOWN,'select':a.SEL,'start':a.START}[k]),a.r,a.w,a.word,a.frame,row,lambda connected:a.wire(int(connected)),lambda i:bytes(a.read_save(i,n) for n in range(64)))
else:
    import test_link as g
    def sram(i):return bytes((g.U8*64).from_address(g.access(g.gbs[i],2,None,None)))
    read_memory=g.api('read_memory',g.U8,g.P,g.C.c_uint16)
    def bank_check():
        assert all(read_memory(m,g.maps[i]['_current_bank'])==1 for i,m in enumerate(g.gbs))
        assert all(g.read(i,'peer_ready') for i in range(2))
    run(lambda i,k:g.tap(i,{'a':g.A,'b':g.BTN_B,'down':g.DOWN,'select':g.SEL,'start':g.START}[k]),g.read,g.write,g.word,g.frame,g.row,lambda connected:setattr(g,'cable',connected),sram,bank_check)
    for machine in g.gbs:g.delgb(machine)
