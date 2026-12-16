"""Validate the binary artifact, independently of the packaging code."""
import hashlib
import io
import plistlib
import struct
import subprocess
import tarfile
from pathlib import Path

deb = Path("build/gamepad-bridge.deb")
def unpack(section):
    blob = subprocess.check_output(["ar", "p", str(deb), section + ".tar.gz"])
    assert blob[4:8] == bytes(4), "non-deterministic gzip timestamp"
    files = {}
    with tarfile.open(fileobj=io.BytesIO(blob), mode="r:gz") as archive:
        for entry in archive:
            assert entry.uid == entry.gid == 0
            if entry.isdir():
                assert entry.name == "./Applications/PadTest.app"
                continue
            assert entry.isfile() and entry.name.startswith("./")
            name = entry.name[2:]
            assert name not in files
            files[name] = archive.extractfile(entry).read()
            assert entry.mode == (0o644 if name.endswith((".plist", "/LICENSE", "/NOTICE")) or section == "control" else 0o755)
    return files

assert subprocess.check_output(["ar","t",str(deb)]).splitlines() == [
    b"debian-binary", b"control.tar.gz", b"data.tar.gz"]
assert subprocess.check_output(["ar","p",str(deb),"debian-binary"]) == b"2.0\n"
meta = unpack("control")
assert set(meta) == {"control", "md5sums"}
assert b"Depends: firmware (>= 10.0), firmware (<< 11.0), mobilesubstrate\n" in meta["control"]
files = unpack("data")
app = "Applications/PadTest.app/"
tweak = "Library/MobileSubstrate/DynamicLibraries/U2Bridge"
assert set(files) == {app+"LICENSE", app+"NOTICE", app+"PadTest", app+"Info.plist", tweak+".dylib", tweak+".plist"}
for name in ("LICENSE", "NOTICE"):
    assert files[app+name] == Path(name).read_bytes()
assert plistlib.loads(files[tweak+".plist"]) == {
    "Filter": {"Bundles": ["local.thug2.ipad", "local.fo2.ipad4"]}}
assert plistlib.loads(files[app+"Info.plist"])["CFBundleIdentifier"] == "local.u2.padtest"
for name, kind in [(app+"PadTest",2), (tweak+".dylib",6)]:
    magic, cpu, subtype, filetype = struct.unpack_from("<4I", files[name])
    assert (magic,cpu,subtype & 0xffffff,filetype) == (0xfeedface,12,9,kind)
assert sorted(meta["md5sums"].decode().splitlines()) == sorted(
    hashlib.md5(data).hexdigest()+"  "+name for name,data in files.items())
print("Package layout, filter, dependencies, armv7 binaries and checksums passed")
