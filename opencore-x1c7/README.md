# OpenCore for ThinkPad X1 Carbon Gen 7 (20QD / 20QE)

OpenCore 1.0.8 configuration for the 8th-gen (Whiskey Lake) X1 Carbon Gen 7:
an i5-8265U or i5-8365U, UHD 620, 16 GB RAM, Intel Wireless-AC 9560.

**Target macOS: Sonoma 14.4 or newer.** The Wi-Fi kext (AirportItlwm) has no
Sequoia build. See [Wi-Fi on other macOS versions](#wi-fi-on-other-macos-versions).

> **Status: untested on hardware.** The config passes `ocvalidate` and every
> file it references is present. It is built from the Dortania guide plus two
> X1C7 builds that report working hardware. Expect to iterate. Boot verbose
> (`-v` is on) and read the [first-boot checklist](#first-boot-checklist).

Not for the 10th-gen X1C7 (20R1 / 20R2, Comet Lake): that has different iGPU,
Wi-Fi and USB.

## Layout

| Path | What |
| --- | --- |
| `config.plist` | The OpenCore config. Edit this one. |
| `ACPI/*.dsl` | SSDT sources. `build.sh` compiles them with `iasl`. |
| `Kexts/USBMap.kext` | USB port map (plist-only kext). |
| `build.sh` | Downloads pinned OpenCore and kexts, builds `out/EFI`, validates. |
| `gen-smbios.sh` | Generates your serials into `smbios.env` (git-ignored). |

## Build

Needs `curl`, `unzip`, `python3` and `iasl` (Debian/Ubuntu `acpica-tools`, Fedora `acpica-tools`, macOS `brew install acpica`).

```sh
./build.sh          # first run: downloads everything, builds out/EFI
./gen-smbios.sh     # once: writes smbios.env with your own serials
./build.sh          # rebuild with your serials applied
```

Check the generated serial at <https://checkcoverage.apple.com>. It must be
**invalid**. If it is a real Mac's serial, delete `smbios.env` and run
`gen-smbios.sh` again. Never commit or share `smbios.env`.

Then copy `out/EFI` to the root of the EFI partition of your installer USB.
Follow Dortania's installer guide to make the USB:
<https://dortania.github.io/OpenCore-Install-Guide/installer-guide/>.

## BIOS settings

Update the BIOS to the latest Lenovo release first. Press F1 at boot.

| Menu | Setting | Value |
| --- | --- | --- |
| Config > USB | UEFI BIOS Support | On |
| Config > USB | Always On USB | Off (helps sleep) |
| Config > Power | Sleep State | **Linux** (S3). The Windows option uses Modern Standby, which macOS cannot use. |
| Config > Thunderbolt 3 | Thunderbolt BIOS Assist Mode | Off for install. Try On later for TB3 hot-plug. |
| Config > Thunderbolt 3 | Security Level | No Security |
| Config > Thunderbolt 3 | Support in Pre Boot Environment | Off |
| Config > Display | Total Graphics Memory | 512 MB (if offered) |
| Security > Security Chip | Security Chip | Off (Intel PTT) |
| Security > Virtualization | VT-x | On |
| Security > Virtualization | VT-d | On is fine: `DisableIoMapper` handles it |
| Security > I/O Port Access | Fingerprint Reader | Off (no macOS driver) |
| Security > I/O Port Access | Wireless WAN | Off |
| Security > Secure Boot | Secure Boot | **Off** |
| Security > Intel SGX | Intel SGX | Off |
| Startup | UEFI/Legacy Boot | UEFI Only, CSM Off |
| Startup | Boot Mode | Diagnostics (shows errors at boot) |

CFG Lock cannot be turned off in this BIOS, so `AppleXcpmCfgLock` is on. DVMT
pre-allocation is fixed at 32 MB, so the iGPU has `framebuffer-stolenmem` and
`framebuffer-fbmem` patches.

## What the config does

### Hardware

| Hardware | How | Expected |
| --- | --- | --- |
| UHD 620 graphics | WhateverGreen, `ig-platform-id 0x3E9B0000`, `device-id 0x3E9B` spoof | Full acceleration |
| Backlight | `SSDT-PNLF` (CFL `_UID 0x13`), `enable-backlight-registers-fix`, BrightnessKeys | Slider and Fn keys |
| HDMI 1.4 | Connector patches (con1 = HDMI) | Works. Hot-plug only: replug if plugged in at boot. |
| USB-C DisplayPort | con2 | Expected to work, less tested |
| Audio, Realtek ALC285 | AppleALC, `layout-id` 71 | Speakers, headphone jack. Fallback layouts: 11, 21. |
| Internal microphone | - | **Not working** in any known X1C7 build |
| Wi-Fi 9560 (CNVi) | AirportItlwm (Sonoma 14.4+ build) | Native Wi-Fi menu. No AirDrop or Continuity. |
| Bluetooth | IntelBluetoothFirmware, IntelBTPatcher, BlueToolFixup | Works. Headset mic over BT is unreliable. |
| Keyboard | VoodooPS2Keyboard | Works |
| Fn / ThinkPad hotkeys, fan readout, keyboard backlight | YogaSMC, `SSDT-THINK`, `SSDT-ECRW` | Works. Install the YogaSMC app for the menu-bar UI. |
| Trackpad | VoodooRMI over SMBus, with VoodooPS2Trackpad as fallback | Multitouch gestures. Physical buttons work. |
| TrackPoint | VoodooRMI passthrough, or VoodooPS2Mouse | Works |
| Touchscreen (touch models only) | VoodooI2C, VoodooI2CHID, `SSDT-XOSI` | Should work |
| Battery | ECEnabler, SMCBatteryManager | Percentage, charging state |
| CPU power management | `SSDT-PLUG`, native XCPM | Works. Add CPUFriend after install to tune. |
| NVMe | NVMeFix | Power management |
| Ethernet (Lenovo adapter or dock) | IntelMausi | Works |
| USB | `USBMap.kext` | See [USB map](#usb-map) |
| Thunderbolt 3 (Alpine Ridge) | - | USB-C devices work. TB3 hot-plug is unreliable. |
| Sleep (S3) | BIOS Sleep State = Linux | Works in reference builds |
| Fingerprint reader | - | **No driver.** Disable it in BIOS. |
| WWAN | - | **No driver.** Disable it in BIOS. |
| DRM (Apple TV+, Netflix in Safari) | - | Broken on iGPU-only hackintoshes |

### ACPI

| SSDT | Why |
| --- | --- |
| `SSDT-PLUG-DRTNIA` | Dortania prebuilt: `plugin-type=1` on the first CPU thread |
| `SSDT-AWAC` | Cannon Point PCH: enable the legacy RTC, which macOS needs |
| `SSDT-USBX` | USB power properties. The EC is already named `EC`, so no fake EC is added. |
| `SSDT-PNLF` | Backlight device. Under `\_SB.PCI0` because this iGPU is named `VID`, not `GFX0`. |
| `SSDT-XOSI` | `_OSI` returns Windows so the DSDT turns on I2C, USB-C and thermal features. Needs the `_OSI -> XOSI` rename (enabled). |
| `SSDT-ECRW` | EC read/write helpers for YogaSMC (YogaSMC sample, EC path set for ThinkPad) |
| `SSDT-THINK` | YogaSMC ThinkPad sample: DYTC thermal modes, LEDs, EC sensors |

### Notable quirks

- Booter: `RebuildAppleMemoryMap`, `SyncRuntimePermissions`, `SetupVirtualMap`,
  `ProvideCustomSlide`, `AvoidRuntimeDefrag`, `EnableSafeModeSlide`. These are
  Dortania's Coffee Lake laptop defaults.
- Kernel: `AppleXcpmCfgLock`, `DisableIoMapper`, `PanicNoKextDump`,
  `PowerTimeoutKernelPanic`, `DisableLinkeditJettison`. `XhciPortLimit` is off
  because `USBMap.kext` is used.
- Security: `SecureBootModel=Default`, `Vault=Optional`, `ScanPolicy=0`.
- boot-args: `-v keepsyms=1 debug=0x100 revpatch=sbvmm`. `revpatch=sbvmm` lets
  a T2 SMBIOS get OTA updates on Sonoma 14.4 and later.
- SMBIOS: `MacBookPro15,4` (13-inch 2019, quad-core 15 W, the closest to the
  i5-8265U). Supported up to Sequoia.

## First-boot checklist

1. **Stuck before the Apple logo** (`EB|#LOG:EXITBS:START` or similar): set
   `Booter > Quirks > RebuildAppleMemoryMap` and `SyncRuntimePermissions` to
   false, and `EnableWriteUnprotector` to true. One reference X1C7 build uses
   that combination.
2. **Panic or black screen when graphics load**: try
   `AAPL,ig-platform-id = 0000A53E` with `device-id = A53E0000`. That is the
   other X1C7 build's value.
3. **No sound**: add `alcid=11` (then `alcid=21`) to boot-args.
4. **Trackpad dead in the installer**: the PS/2 fallback should still drive it.
   If not, disable the four VoodooRMI / VoodooSMBus entries and enable
   `VoodooPS2Controller.kext/Contents/PlugIns/VoodooInput.kext`.
5. **Hangs at VoodooI2C on a non-touch model**: disable `VoodooI2C.kext`,
   `VoodooI2CHID.kext` and the two enabled VoodooI2C plugins.
6. **4K panel** shows garbage or a black screen: add `dpcd-max-link-rate =
   14000000` to the iGPU's DeviceProperties.

## After install

- Copy `out/EFI` to the internal disk's EFI partition. Set
  `Misc > Boot > LauncherOption = Full` so the firmware boots OpenCore first.
- Remove `-v` from boot-args. Set `Misc > Debug > AppleDebug`/`ApplePanic` to
  false and `Misc > Boot > ShowPicker` to false if you like.
- **Verify the USB map.** Use Hackintool's USB tab or IORegistryExplorer, plug a
  USB 3 stick into each USB-A port and see which `SS0x` lights up. The map
  marks `SS01`-`SS04` (ports 13-16) as candidate USB-A SuperSpeed lanes. Keep
  the two that work and delete the others. Models with an IR (Windows Hello)
  camera may use one more internal `HS` port.
- CPUFriend: generate a `CPUFriendDataProvider.kext` with
  [CPUFriendFriend](https://github.com/corpnewt/CPUFriendFriend) for better
  idle power, then add `CPUFriend.kext` and the data provider after
  `Lilu.kext`.
- Install the YogaSMC app and prefpane (from the YogaSMC release zip) for
  ThinkPad controls. Install [HeliPort](https://github.com/OpenIntelWireless/HeliPort)
  only if you switch to itlwm.
- Hibernation: add [HibernationFixup](https://github.com/acidanthera/HibernationFixup)
  if you want `hibernatemode 3` or `25`.
- iMessage / FaceTime: follow
  <https://dortania.github.io/OpenCore-Post-Install/universal/iservices.html>.
  You may want ROM set to the Ethernet adapter's MAC address.

## Wi-Fi on other macOS versions

`AirportItlwm.kext` is per-macOS. The pinned one has `MinKernel 23.4.0` and
`MaxKernel 23.99.99`, so it loads only on Sonoma 14.4 and later.

- **Ventura / Monterey**: change the AirportItlwm URL in `build.sh` to the
  `_Ventura` or `_Monterey` build, and change MinKernel / MaxKernel in
  `config.plist` to match.
- **Sequoia**: no AirportItlwm build exists. Use `itlwm.kext` with the HeliPort
  app instead (no native Wi-Fi menu).

## Sources

- Dortania OpenCore Install Guide, Laptop Coffee Lake and Whiskey Lake:
  <https://dortania.github.io/OpenCore-Install-Guide/config-laptop.plist/coffee-lake.html>
- Dortania Getting Started With ACPI (SSDT-PLUG-DRTNIA, SSDT-AWAC, SSDT-XOSI)
- [mamunaco/X1C7-OpenCore-Hackintosh](https://github.com/mamunaco/X1C7-OpenCore-Hackintosh)
  (20QE, Sonoma): layout 71, ECEnabler, YogaSMC
- [seven-of-eleven/Lenovo-ThinkPad-X1C7-OC-Hackintosh](https://github.com/seven-of-eleven/Lenovo-ThinkPad-X1C7-OC-Hackintosh)
  (i5, Ventura): iGPU connector patches, HDMI, USB ports, BIOS settings
- [aidanchandra/x1c7-hackintosh](https://github.com/aidanchandra/x1c7-hackintosh):
  VoodooRMI/SMBus, Thunderbolt notes
- [VoodooRMI README](https://github.com/VoodooSMBus/VoodooRMI): kext order for SMBus
- [YogaSMC](https://github.com/zhen-zen/YogaSMC): SSDT samples
