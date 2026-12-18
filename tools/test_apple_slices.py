from pathlib import Path
import plistlib
import struct
import tempfile
import unittest
from apple_slices import correct_export

def ar(cpu):
    member=b"\xcf\xfa\xed\xfe"+struct.pack("<II",cpu,0)
    header=b"test.o/".ljust(16)+b"0".ljust(12)+b"0".ljust(6)+b"0".ljust(6)+b"100644".ljust(8)+str(len(member)).encode().ljust(10)+b"`\n"
    return b"!<arch>\n"+header+member

class Slices(unittest.TestCase):
    def test_repair_misadvertised_simulator_without_changing_compiled_data(self):
        with tempfile.TemporaryDirectory() as d:
            root=Path(d);frame=root/"NightwakePreview.xcframework";frame.mkdir()
            rows=[]
            for ident,cpu,arch,variant in [("ios-arm64",0x100000c,["arm64"],None),("ios-arm64_x86_64-simulator",0x1000007,["arm64","x86_64"],"simulator")]:
                lib=frame/ident;lib.mkdir();(lib/"libgodot.a").write_bytes(ar(cpu))
                r=dict(LibraryIdentifier=ident,SupportedArchitectures=arch,SupportedPlatform="ios",LibraryPath="libgodot.a")
                if variant:r["SupportedPlatformVariant"]=variant
                rows.append(r)
            (frame/"Info.plist").write_bytes(plistlib.dumps(dict(AvailableLibraries=rows)))
            before=(frame/"ios-arm64/libgodot.a").read_bytes()
            self.assertEqual(dict(correct_export(root)),{"device":["arm64"],"simulator":["x86_64"]})
            self.assertEqual((frame/"ios-x86_64-simulator/libgodot.a").read_bytes(),ar(0x1000007))
            self.assertEqual((frame/"ios-arm64/libgodot.a").read_bytes(),before)
            p=plistlib.loads((frame/"Info.plist").read_bytes());self.assertEqual(p["AvailableLibraries"][1]["SupportedArchitectures"],["x86_64"])
            self.assertEqual(dict(correct_export(root))["simulator"],["x86_64"])
            (frame/"ios-arm64/libgodot.a").write_bytes(ar(0x1000007))
            with self.assertRaisesRegex(ValueError,"device runtime lacks arm64"):correct_export(root)
if __name__=="__main__":unittest.main()
