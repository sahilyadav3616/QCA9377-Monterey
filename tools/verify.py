"""Verify the distributed Intel builds without executing them."""
from pathlib import Path
from hashlib import sha256
import plistlib, io, struct, zipfile, stat

base = Path(__file__).resolve().parents[1]
expected, name = (base / "distribution/SHA256SUMS.txt").read_text().split()
payload = (base / "distribution" / name).read_bytes()
def check(ok, subject):
    if not ok:
        raise SystemExit("Check failed for " + subject)
check(sha256(payload).hexdigest() == expected, name)
z = zipfile.ZipFile(io.BytesIO(payload))
prefix = Path(name).stem + "/"
check(not z.testzip() and len(z.namelist()) == len(set(z.namelist())), "ZIP contents")
def data(path):
    return z.read(prefix + path)
def binary(path, kind):
    magic, cpu, subtype, filetype = struct.unpack_from("<4I", data(path))
    check((magic, cpu, subtype & 0xffffff, filetype) == (0xfeedfacf, 0x1000007, 3, kind), path)
    check(z.getinfo(prefix + path).external_attr >> 16 & stat.S_IXUSR, path)
for folder in ("Wi-Fi/", "Bluetooth/"):
    for line in data(folder + "SHA256SUMS.txt").decode().splitlines():
        digest, file = line.split("  ", 1)
        check(sha256(data(folder + file)).hexdigest() == digest, file)
    path = folder + "OpenCore/Kernel-Add-entry.plist"
    check((base / path).read_bytes() == data(path), path)
    entry = plistlib.loads(data(path))
    check((entry["Arch"], entry["MinKernel"], entry["MaxKernel"], entry["Enabled"]) ==
          ("x86_64", "21.0.0", "21.99.99", True), path)
    bundle = folder + ("OpenCore/" if folder.startswith("Bluetooth") else "") + entry["BundlePath"] + "/"
    plist = plistlib.loads(data(bundle + entry["PlistPath"]))
    check(entry["ExecutablePath"] == "Contents/MacOS/" + plist["CFBundleExecutable"], bundle)
    binary(bundle + entry["ExecutablePath"], 11)
    if folder.startswith("Wi-Fi"):
        check(plist["IOKitPersonalities"]["QCA9377"]["IOPCIPrimaryMatch"] == "0x0042168C", bundle)
    else:
        check(plist["CFBundleVersion"] == "2.7.2", bundle)
binary("Wi-Fi/QCA9377 Wi-Fi.app/Contents/MacOS/QCA9377WiFi", 2)
binary("Bluetooth/ReadQCA", 2)
with zipfile.ZipFile(io.BytesIO(data("Wi-Fi/Source.zip"))) as src:
    check(not src.testzip(), "Wi-Fi source")
    for name in src.namelist():
        if name.startswith("src/") and not name.startswith("src/Ath10kMac/") and not name.endswith("/"):
            check((base / "Wi-Fi" / name[4:]).read_bytes() == src.read(name), name)
for item in ("ReadQCA.c", "rome.h", "test.c"):
    path = "Bluetooth/Source/" + item
    check((base / path).read_bytes() == data(path), path)
print("Verified distribution, manifests, kext entries, executables and companion source.")
