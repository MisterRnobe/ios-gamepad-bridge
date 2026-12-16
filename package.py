import gzip, hashlib, io, plistlib, tarfile
from pathlib import Path
build = Path('build')
app = './Applications/PadTest.app/'
tweak = './Library/MobileSubstrate/DynamicLibraries/U2Bridge'
info = dict(CFBundleName='PadTest', CFBundleDisplayName='Pad Test', CFBundleIdentifier='local.u2.padtest',
            CFBundleExecutable='PadTest', CFBundlePackageType='APPL', CFBundleVersion='6',
            CFBundleShortVersionString='0.1.6', MinimumOSVersion='10.0', UIDeviceFamily=[2],
            UIRequiresFullScreen=True, LSRequiresIPhoneOS=True, UIStatusBarHidden=True,
            UISupportedInterfaceOrientations=['UIInterfaceOrientation'+d for d in ('LandscapeLeft','LandscapeRight','Portrait')])
control = b"""Package: local.u2.bridge
Version: 0.1-6
Name: Gamepad Bridge
Architecture: iphoneos-arm
Maintainer: MisterRnobe <23142587+MisterRnobe@users.noreply.github.com>
Homepage: https://github.com/MisterRnobe/ios-gamepad-bridge
Section: Tweaks
Description: 8BitDo Ultimate 2 Wireless bridge and Pad Test for iOS 10
Depends: firmware (>= 10.0), firmware (<< 11.0), mobilesubstrate
"""
def archive(files):
    stream = io.BytesIO()
    with tarfile.open(fileobj=stream,mode='w',format=tarfile.USTAR_FORMAT) as tar:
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
    with io.BytesIO() as data:
        with gzip.GzipFile(fileobj=data, mode="wb", mtime=0) as compressed:
            compressed.write(stream.getvalue())
        return data.getvalue()
files = {app+'LICENSE':Path('LICENSE').read_bytes(),
         app+'NOTICE':Path('NOTICE').read_bytes(),
         app+'Info.plist':plistlib.dumps(info),app+'PadTest':build/'PadTest',
                tweak+'.dylib':build/'U2Bridge.dylib',
                tweak+'.plist':plistlib.dumps(dict(Filter=dict(Bundles=['local.thug2.ipad','local.fo2.ipad4'])))}
data = archive(files)
checksums = ''.join(
    hashlib.md5(item.read_bytes() if isinstance(item, Path) else item).hexdigest()
    + '  ' + name[2:] + '\n' for name,item in files.items()).encode()
with (build/'gamepad-bridge.deb').open('wb') as f:
    f.write(b'!<arch>\n')
    for name,payload in [('debian-binary',b'2.0\n'),('control.tar.gz',archive({'./control':control, './md5sums':checksums})),('data.tar.gz',data)]:
        f.write(f'{name:<16}{0:<12}{0:<6}{0:<6}{"100644":<8}{len(payload):<10}`\n'.encode())
        f.write(payload)
        if len(payload)%2: f.write(b'\n')
