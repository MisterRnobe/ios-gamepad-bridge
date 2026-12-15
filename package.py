import io, plistlib, tarfile
from pathlib import Path
build = Path('build')
app = './Applications/PadTest.app/'
tweak = './Library/MobileSubstrate/DynamicLibraries/U2Bridge'
info = dict(CFBundleName='PadTest', CFBundleDisplayName='Pad Test', CFBundleIdentifier='local.u2.padtest',
            CFBundleExecutable='PadTest', CFBundlePackageType='APPL', CFBundleVersion='1',
            CFBundleShortVersionString='0.1', MinimumOSVersion='10.0', UIDeviceFamily=[2],
            UIRequiresFullScreen=True, LSRequiresIPhoneOS=True, UIStatusBarHidden=True,
            UISupportedInterfaceOrientations=['UIInterfaceOrientation'+d for d in ('LandscapeLeft','LandscapeRight','Portrait')])
control = b"""Package: local.u2.bridge
Version: 0.1-3
Name: Gamepad Bridge
Architecture: iphoneos-arm
Maintainer: Local <local@localhost>
Section: Tweaks
Description: 8BitDo Ultimate 2 Wireless bridge and Pad Test for iOS 10
Depends: firmware (>= 10.0)
"""
def archive(files):
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream,mode='w:gz',format=tarfile.USTAR_FORMAT) as tar:
        if app+"Info.plist" in files:
            folder = tarfile.TarInfo(app)
            folder.type = tarfile.DIRTYPE
            folder.mode = 0o755
            tar.addfile(folder)
        for name,value in files.items():
            entry = tarfile.TarInfo(name)
            entry.mode = 0o755 if isinstance(value,Path) else 0o644
            data = value.read_bytes() if isinstance(value,Path) else value
            entry.size = len(data)
            tar.addfile(entry,io.BytesIO(data))
    return stream.getvalue()
data = archive({app+'Info.plist':plistlib.dumps(info),app+'PadTest':build/'PadTest',
                tweak+'.dylib':build/'U2Bridge.dylib',
                tweak+'.plist':plistlib.dumps(dict(Filter=dict(Bundles=['local.thug2.ipad','local.fo2.ipad4'])))})
with (build/'gamepad-bridge.deb').open('wb') as f:
    f.write(b'!<arch>\n')
    for name,payload in [('debian-binary',b'2.0\n'),('control.tar.gz',archive({'./control':control})),('data.tar.gz',data)]:
        f.write(f'{name:<16}{0:<12}{0:<6}{0:<6}{"100644":<8}{len(payload):<10}`\n'.encode())
        f.write(payload)
        if len(payload)%2: f.write(b'\n')
