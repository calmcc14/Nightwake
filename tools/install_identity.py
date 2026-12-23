"""Verify installed-app identity, mobile orientation and networking permissions from the exported target's own metadata."""
import plistlib
import re
import struct

ANDROID="http://schemas.android.com/apk/res/android"
ANDROID_ID="io.github.calmcc14.nightwake.preview"
IOS_ID="io.github.calmcc14.nightwake.iospreview"
MAC_ID="io.github.calmcc14.nightwake"
LANDSCAPE={"UIInterfaceOrientationLandscapeLeft","UIInterfaceOrientationLandscapeRight"}
def check(ok,why):
    if not ok:raise ValueError(why)

def read_manifest(data):
    """Read the Android binary-XML string pool and only the app/activity attributes we need."""
    check(8<=len(data)<=4*1024*1024,"unexpected Android manifest size")
    def unpack(fmt,absolute,end):
        check(absolute>=0 and absolute+struct.calcsize(fmt)<=end<=len(data),"truncated Android manifest")
        return struct.unpack_from(fmt,data,absolute)
    typ,h,end=unpack("<HHI",0,len(data));check(typ==3 and 8<=h<=end==len(data),"not binary Android XML")
    pos=h;strings=[];found={};activities=[];permissions=set()
    def string(index):
        check(0<=index<len(strings),"invalid Android string index");return strings[index]
    while pos<end:
        typ,h,n=unpack("<HHI",pos,end);stop=pos+n;check(8<=h<=n and stop<=end,"invalid Android XML chunk")
        if typ==1:
            check(not strings and h>=28,"duplicate or short Android string pool")
            count,_,flags,start,_=unpack("<5I",pos+8,stop)
            check(count<=65536 and h+4*count<=start<=n,"invalid Android string pool")
            for i in range(count):
                offset,=unpack("<I",pos+h+i*4,stop);at=pos+start+offset
                def length(unit):
                    nonlocal at
                    fmt,mask,bits=("<B",128,8) if unit==1 else ("<H",32768,16)
                    v,=unpack(fmt,at,stop);at+=unit
                    if v&mask:
                        rest,=unpack(fmt,at,stop);at+=unit;v=((v&~mask)<<bits)|rest
                    return v
                if flags&0x100:
                    length(1);size=length(1);encoding="utf-8";term=1
                else:size=2*length(2);encoding="utf-16-le";term=2
                check(at+size+term<=stop and data[at+size:at+size+term]==bytes(term),"bad Android string")
                strings.append(data[at:at+size].decode(encoding))
        elif typ==0x102:
            tag,astart,stride,count=unpack("<IHHH",pos+h+4,stop)
            name=string(tag);base=pos+h+astart
            check(stride>=20 and base+count*stride<=stop,"bad Android attributes")
            if name in {"manifest","activity","uses-permission"}:
                attrs={}
                for j in range(count):
                    ns,k,raw,size,_,kind,value=unpack("<IIIHBBI",base+j*stride,stop)
                    key=(None if ns==0xffffffff else string(ns),string(k))
                    check(size==8 and key not in attrs,"invalid Android attribute")
                    attrs[key]=string(value) if kind==3 else value
                if name=="manifest":
                    check(not found,"duplicate manifest root")
                    found={"package":attrs.get((None,"package")),"version":attrs.get((ANDROID,"versionName")),"code":attrs.get((ANDROID,"versionCode"))}
                elif name=="uses-permission":
                    # An SDK-capped declaration is not permission for all supported versions.
                    if (ANDROID,"maxSdkVersion") not in attrs:
                        permissions.add(attrs.get((ANDROID,"name")))
                elif attrs.get((ANDROID,"name"))=="com.godot.game.GodotApp":
                    activities.append(attrs.get((ANDROID,"screenOrientation")))
        pos=stop
    check(found and len(activities)==1,"missing Nightwake Android activity");return found,activities[0],permissions

def version_tuple(s):
    return tuple(map(int,s.split(".")))

def verify_android(z,version):
    mi=z.getinfo("AndroidManifest.xml");check(mi.file_size<=4*1024*1024,"oversized Android manifest")
    found,rotation,permissions=read_manifest(z.read(mi));major,minor,patch=version_tuple(version)
    check(found==dict(package=ANDROID_ID,version=version,code=major*10000+minor*100+patch),"wrong Android install identity or version")
    if (major,minor,patch)>=(4,7,0):check(rotation==11,"Android game must support userLandscape (both directions, following system rotation preference)")
    if (major,minor,patch)>=(5,0,0):
        check("android.permission.INTERNET" in permissions,"Android cross-play requires INTERNET permission without a maxSdkVersion cap")
    libs={n.split("/")[1] for n in z.namelist() if n.startswith("lib/") and n.endswith(".so")}
    check(libs=={"arm64-v8a"},"wrong Android native ABI set")
    return found

def ios_build_version(version):
    """5.0.0 follows the historic iOS build 9; keep future build versions ordered."""
    major, minor, patch = version_tuple(version)
    return f"{major + 5}.{minor}.{patch}"

def verify_apple_network_prompt(plist,version):
    if version_tuple(version)>=(5,0,0):
        value=plist.get("NSLocalNetworkUsageDescription")
        check(isinstance(value,str) and bool(value.strip()),"Apple cross-play requires a local network usage description")


def verify_ios(z,version):
    project=z.read("NightwakePreview.xcodeproj/project.pbxproj").decode()
    def values(key):return {a.strip('"') for a in re.findall(r"^\s*"+key+r" = ([^;]+);",project,re.M)}
    check(values("PRODUCT_BUNDLE_IDENTIFIER")=={IOS_ID} and values("MARKETING_VERSION")=={version},"wrong Xcode install identity or version")
    check(values("TARGETED_DEVICE_FAMILY")=={"1,2"},"expected iPhone and iPad")
    builds=values("CURRENT_PROJECT_VERSION"); check(len(builds)==1 and re.fullmatch(r"[1-9][0-9.]*",next(iter(builds))),"missing iOS build number")
    if version_tuple(version)>=(5,0,0):
        check(builds=={ios_build_version(version)},"stale iOS build number for "+version)
    plist=plistlib.loads(z.read("NightwakePreview/NightwakePreview-Info.plist"))
    verify_apple_network_prompt(plist,version)
    check(plist["CFBundleIdentifier"]=="$(PRODUCT_BUNDLE_IDENTIFIER)","stale Info.plist install identity")
    check(plist["CFBundleShortVersionString"]=="$(MARKETING_VERSION)" and plist["CFBundleVersion"]=="$(CURRENT_PROJECT_VERSION)","stale Info.plist version settings")
    if version_tuple(version)>=(4,7,0):
        for key in ("UISupportedInterfaceOrientations","UISupportedInterfaceOrientations~ipad"):
            check(set(plist[key])==LANDSCAPE,"both landscape directions required for "+key)
    return next(iter(builds))
