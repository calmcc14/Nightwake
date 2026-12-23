"""Synthetic install-manifest fixtures; tests do not need the Android SDK or Xcode."""
from io import BytesIO
import plistlib
import struct
import unittest
from zipfile import ZipFile
from install_identity import ANDROID, ANDROID_ID, IOS_ID, verify_android, verify_ios, verify_apple_network_prompt

def axml(utf8=False,version="4.7.0",ident=ANDROID_ID,rotate=11,internet=True,capped=False):
    strings=[ANDROID,"manifest","activity","package",ident,"versionName",version,"versionCode","name","com.godot.game.GodotApp","screenOrientation","uses-permission","android.permission.INTERNET","maxSdkVersion"]
    allstrings=bytearray();offsets=[]
    for s in strings:
        offsets.append(len(allstrings))
        if utf8:allstrings.extend(bytes([len(s),len(s)])+s.encode()+bytes(1))
        else:allstrings.extend(struct.pack("<H",len(s))+s.encode("utf-16-le")+bytes(2))
    while len(allstrings)%4:allstrings.append(0)
    start=28+4*len(strings);pool=struct.pack("<HH6I",1,28,start+len(allstrings),len(strings),0,0x100 if utf8 else 0,start,0)+struct.pack("<"+"I"*len(strings),*offsets)+allstrings
    no=0xffffffff
    def node(name,attrs):
        a=b"".join(struct.pack("<IIIHBBI",ns,key,no,8,0,t,v) for ns,key,t,v in attrs)
        return struct.pack("<HHIII",0x102,16,36+len(a),1,no)+struct.pack("<II6H",no,name,20,20,len(attrs),0,0,0)+a
    nodes=node(1,[(no,3,3,4),(0,5,3,6),(0,7,0x10,sum(n*m for n,m in zip(map(int,version.split(".")),(10000,100,1))))])+node(2,[(0,8,3,9),(0,10,0x10,rotate)])
    if internet:nodes+=node(11,[(0,8,3,12)]+([(0,13,0x10,32)] if capped else []))
    return struct.pack("<HHI",3,8,len(pool)+len(nodes)+8)+pool+nodes

def apk(**kw):
    out=BytesIO()
    with ZipFile(out,"w") as z:z.writestr("AndroidManifest.xml",axml(**kw));z.writestr("lib/arm64-v8a/libgodot.so","test")
    return ZipFile(out)

def xcode(rotations=("Left","Right"),bundle=IOS_ID,version="4.7.0",build="7",local_network="Nightwake connects to local games."):
    out=BytesIO();oslist=["UIInterfaceOrientationLandscape"+s for s in rotations]
    with ZipFile(out,"w") as z:
        z.writestr("NightwakePreview.xcodeproj/project.pbxproj","\n".join(["PRODUCT_BUNDLE_IDENTIFIER = "+bundle+";",f"MARKETING_VERSION = {version};",f"CURRENT_PROJECT_VERSION = {build};","TARGETED_DEVICE_FAMILY = \"1,2\";"]))
        z.writestr("NightwakePreview/NightwakePreview-Info.plist",plistlib.dumps(dict(CFBundleIdentifier="$(PRODUCT_BUNDLE_IDENTIFIER)",CFBundleShortVersionString="$(MARKETING_VERSION)",CFBundleVersion="$(CURRENT_PROJECT_VERSION)",UISupportedInterfaceOrientations=oslist,NSLocalNetworkUsageDescription=local_network,**{"UISupportedInterfaceOrientations~ipad":oslist})))
    return ZipFile(out)

class InstallIdentity(unittest.TestCase):
    def test_android_pool_encodings(self):
        for utf8 in (False,True):
            with apk(utf8=utf8) as z:self.assertEqual(verify_android(z,"4.7.0")["code"],40700)
    def test_android_stale_version_and_wrong_id(self):
        for kw in ({"version":"4.6.0"},{"ident":"another.app"}):
            with apk(**kw) as z,self.assertRaisesRegex(ValueError,"install identity"):verify_android(z,"4.7.0")
    def test_android_single_direction_rejected(self):
        with apk(rotate=0) as z,self.assertRaisesRegex(ValueError,"userLandscape"):verify_android(z,"4.7.0")
    def test_android_network_permission(self):
        for utf8 in (False,True):
            with apk(version="5.0.0",utf8=utf8) as z:self.assertEqual(verify_android(z,"5.0.0")["code"],50000)
            for kwargs in ({"internet":False},{"capped":True}):
                with apk(version="5.0.0",utf8=utf8,**kwargs) as z,self.assertRaisesRegex(ValueError,"INTERNET"):verify_android(z,"5.0.0")
    def test_apple_network_prompt(self):
        for value in (None,""," ",False):
            payload={} if value is None else {"NSLocalNetworkUsageDescription":value}
            with self.assertRaisesRegex(ValueError,"local network"):verify_apple_network_prompt(payload,"5.0.0")
        self.assertIsNone(verify_apple_network_prompt({"NSLocalNetworkUsageDescription":"Nightwake joins local games."},"5.0.0"))
        with xcode(version="5.0.0",build="10.0.0",local_network="") as z,self.assertRaisesRegex(ValueError,"local network"):verify_ios(z,"5.0.0")
    def test_major_rollover_build_identity(self):
        with xcode(version="5.0.0",build="10.0.0") as z:self.assertEqual(verify_ios(z,"5.0.0"),"10.0.0")
        for stale in ("1","9","10..0"):
            with xcode(version="5.0.0",build=stale) as z,self.assertRaisesRegex(ValueError,"build number"):verify_ios(z,"5.0.0")
    def test_xcode_identity_and_orientation(self):
        with xcode() as z:self.assertEqual(verify_ios(z,"4.7.0"),"7")
        with xcode(("Left",)) as z,self.assertRaisesRegex(ValueError,"landscape"):verify_ios(z,"4.7.0")
        with xcode(bundle="another.app") as z,self.assertRaisesRegex(ValueError,"install identity"):verify_ios(z,"4.7.0")
if __name__=="__main__":unittest.main()
