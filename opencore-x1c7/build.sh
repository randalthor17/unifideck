#!/usr/bin/env bash
# Assemble a bootable EFI folder for the ThinkPad X1 Carbon Gen 7 (20QD/20QE).
#
# Downloads the pinned OpenCore and kext releases, compiles the SSDTs in ACPI/,
# copies config.plist and USBMap.kext, and runs ocvalidate.
#
# Needs: bash, curl, unzip, iasl (acpica-tools). Runs on Linux and macOS.
# Output: ./out/EFI (copy it to the root of the USB stick's EFI partition).
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$HERE/out"
DL="$OUT/.download"
GH="https://github.com"

# name|url  (versions pinned on purpose: bump them together and re-test)
ASSETS=(
  "OpenCore|$GH/acidanthera/OpenCorePkg/releases/download/1.0.8/OpenCore-1.0.8-RELEASE.zip"
  "Lilu|$GH/acidanthera/Lilu/releases/download/1.7.2/Lilu-1.7.2-RELEASE.zip"
  "VirtualSMC|$GH/acidanthera/VirtualSMC/releases/download/1.3.8/VirtualSMC-1.3.8-RELEASE.zip"
  "WhateverGreen|$GH/acidanthera/WhateverGreen/releases/download/1.7.1/WhateverGreen-1.7.1-RELEASE.zip"
  "AppleALC|$GH/acidanthera/AppleALC/releases/download/1.9.8/AppleALC-1.9.8-RELEASE.zip"
  "ECEnabler|$GH/1Revenger1/ECEnabler/releases/download/1.0.6/ECEnabler-1.0.6-RELEASE.zip"
  "NVMeFix|$GH/acidanthera/NVMeFix/releases/download/1.1.3/NVMeFix-1.1.3-RELEASE.zip"
  "RestrictEvents|$GH/acidanthera/RestrictEvents/releases/download/1.1.6/RestrictEvents-1.1.6-RELEASE.zip"
  "IntelMausi|$GH/acidanthera/IntelMausi/releases/download/1.0.8/IntelMausi-1.0.8-RELEASE.zip"
  "AirportItlwm|$GH/OpenIntelWireless/itlwm/releases/download/v2.3.0/AirportItlwm_v2.3.0_stable_Sonoma14.4.kext.zip"
  "BrcmPatchRAM|$GH/acidanthera/BrcmPatchRAM/releases/download/2.7.2/BrcmPatchRAM-2.7.2-RELEASE.zip"
  "IntelBluetooth|$GH/OpenIntelWireless/IntelBluetoothFirmware/releases/download/v2.4.0/IntelBluetooth-v2.4.0.zip"
  "VoodooPS2|$GH/acidanthera/VoodooPS2/releases/download/2.3.7/VoodooPS2Controller-2.3.7-RELEASE.zip"
  "VoodooRMI|$GH/VoodooSMBus/VoodooRMI/releases/download/1.4.3/VoodooRMI-1.4.3-Release.zip"
  "VoodooI2C|$GH/VoodooI2C/VoodooI2C/releases/download/v2.9.1/VoodooI2C-2.9.1-RELEASE.zip"
  "YogaSMC|$GH/zhen-zen/YogaSMC/releases/download/1.5.3/YogaSMC-Release.zip"
  "BrightnessKeys|$GH/acidanthera/BrightnessKeys/releases/download/1.0.3/BrightnessKeys-1.0.3-RELEASE.zip"
)

need() { command -v "$1" >/dev/null || { echo "missing tool: $1" >&2; exit 1; }; }
need curl; need unzip; need iasl

rm -rf "$OUT/EFI"
mkdir -p "$DL"

for a in "${ASSETS[@]}"; do
  name="${a%%|*}"; url="${a#*|}"
  zip="$DL/$name.zip"
  [ -s "$zip" ] || { echo "download $name"; curl -fsSL -o "$zip" "$url"; }
  rm -rf "${DL:?}/$name"; mkdir -p "$DL/$name"
  unzip -q -o "$zip" -d "$DL/$name"
done

# OpenCore base
cp -R "$DL/OpenCore/X64/EFI" "$OUT/EFI"
OC="$OUT/EFI/OC"
find "$OC/Drivers" -type f ! -name OpenRuntime.efi ! -name OpenHfsPlus.efi ! -name ResetNvramEntry.efi -delete
find "$OC/Tools" -type f ! -name OpenShell.efi -delete
rm -rf "$OC/Resources"/*

# ACPI
for dsl in "$HERE"/ACPI/*.dsl; do
  iasl -ve -p "$OC/ACPI/$(basename "${dsl%.dsl}")" "$dsl" >/dev/null
done

# Kexts
K="$OC/Kexts"
kext() { cp -R "$1" "$K/"; }
kext "$DL/Lilu/Lilu.kext"
for k in VirtualSMC SMCBatteryManager SMCProcessor; do kext "$DL/VirtualSMC/Kexts/$k.kext"; done
kext "$DL/WhateverGreen/WhateverGreen.kext"
kext "$DL/AppleALC/AppleALC.kext"
kext "$DL/ECEnabler/ECEnabler.kext"
kext "$DL/NVMeFix/NVMeFix.kext"
kext "$DL/RestrictEvents/RestrictEvents.kext"
kext "$DL/IntelMausi/IntelMausi.kext"
kext "$(find "$DL/AirportItlwm" -maxdepth 3 -name AirportItlwm.kext -type d | head -1)"
kext "$DL/BrcmPatchRAM/BlueToolFixup.kext"
kext "$DL/IntelBluetooth/IntelBluetoothFirmware.kext"
kext "$DL/IntelBluetooth/IntelBTPatcher.kext"
kext "$DL/VoodooPS2/VoodooPS2Controller.kext"
kext "$DL/VoodooRMI/VoodooRMI.kext"
kext "$DL/VoodooRMI/VoodooSMBus.kext"
kext "$DL/VoodooI2C/VoodooI2C.kext"
kext "$DL/VoodooI2C/VoodooI2CHID.kext"
kext "$DL/YogaSMC/YogaSMC.kext"
kext "$DL/BrightnessKeys/BrightnessKeys.kext"
cp -R "$HERE/Kexts/USBMap.kext" "$K/"

cp "$HERE/config.plist" "$OC/config.plist"

# Machine-specific SMBIOS (from ./gen-smbios.sh), kept out of git
if [ -f "$HERE/smbios.env" ]; then
  command -v python3 >/dev/null || { echo "python3 needed to apply smbios.env" >&2; exit 1; }
  python3 - "$OC/config.plist" "$HERE/smbios.env" <<'PY'
import plistlib, sys
cfg, env = sys.argv[1], dict(l.strip().split("=", 1) for l in open(sys.argv[2]) if "=" in l)
d = plistlib.load(open(cfg, "rb"))
g = d["PlatformInfo"]["Generic"]
g["SystemProductName"] = env["MODEL"]
g["SystemSerialNumber"] = env["SERIAL"]
g["MLB"] = env["MLB"]
g["SystemUUID"] = env["UUID"]
g["ROM"] = bytes.fromhex(env["ROM"])
plistlib.dump(d, open(cfg, "wb"), sort_keys=True)
print("Applied smbios.env")
PY
fi

# Validate
case "$(uname -s)" in
  Linux)  V="$DL/OpenCore/Utilities/ocvalidate/ocvalidate.linux" ;;
  Darwin) V="$DL/OpenCore/Utilities/ocvalidate/ocvalidate" ;;
  *)      V="" ;;
esac
if [ -n "$V" ] && [ -f "$V" ]; then chmod +x "$V"; "$V" "$OC/config.plist"; fi

# Every file config.plist names must exist
if command -v python3 >/dev/null; then
  python3 - "$OC" <<'PY'
import os, plistlib, sys
oc = sys.argv[1]
d = plistlib.load(open(os.path.join(oc, "config.plist"), "rb"))
missing = []
for a in d["ACPI"]["Add"]:
    if not os.path.isfile(os.path.join(oc, "ACPI", a["Path"])): missing.append("ACPI/" + a["Path"])
for k in d["Kernel"]["Add"]:
    b = os.path.join(oc, "Kexts", k["BundlePath"])
    for p in (k["PlistPath"], k["ExecutablePath"]):
        if p and not os.path.isfile(os.path.join(b, p)): missing.append("Kexts/" + k["BundlePath"] + "/" + p)
for x in d["UEFI"]["Drivers"]:
    if not os.path.isfile(os.path.join(oc, "Drivers", x["Path"])): missing.append("Drivers/" + x["Path"])
for x in d["Misc"]["Tools"]:
    if not os.path.isfile(os.path.join(oc, "Tools", x["Path"])): missing.append("Tools/" + x["Path"])
if missing:
    print("MISSING:\n  " + "\n  ".join(missing)); sys.exit(1)
print("All files named in config.plist are present.")
pi = d["PlatformInfo"]["Generic"]
if pi["SystemSerialNumber"] == "W00000000001":
    print("WARNING: PlatformInfo still has placeholder serials. Run ./gen-smbios.sh first.")
PY
fi

echo "EFI ready: $OUT/EFI"
