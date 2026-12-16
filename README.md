# Qualcomm Atheros QCA9377 Wi-Fi & Bluetooth for macOS Monterey

**macOS 12.x · Intel x86_64 · OpenCore · Experimental v0.1.0**

[**Download the Wi-Fi + Bluetooth kit (18.1 MiB)**](distribution/QCA9377-Monterey-WiFi-Bluetooth.zip?raw=true) · [SHA-256](distribution/SHA256SUMS.txt) · [Board IDs](Wi-Fi/Verification/Board-IDs.txt) · [Build from source](BUILDING.md)

One Hackintosh owner reports that **both Wi-Fi and Bluetooth work on Monterey** with this kit. The Wi-Fi app runs on macOS 12 and presents a network picker without requiring an upgrade to Ventura. macOS lists the resulting network interface as Ethernet.

| Component | Target | Included |
| --- | --- | --- |
| Wi-Fi | PCI `168C:0042`, QCA9377 hw1.1 | Ath10kMac 0.0.98 derivative with a single spatial stream and a QCA9377-only PCI match |
| Connection app | Intel macOS 12.0 or later | QCA9377 Wi-Fi 0.1.0 with an AppKit window for scanning, WPA2-Personal AES, and connection status |
| Bluetooth | USB `0CF3:E500` revision `0001` on the reported machine | Acidanthera BlueToolFixup 2.7.2 and a read-only USB diagnostic |

The Bluetooth result is specific to the reported system. The package contains no Qualcomm Bluetooth firmware loader. The report does not establish whether BlueToolFixup was necessary. Sleep and wake, cold boot persistence, headset microphones, throughput and other card revisions still need testing.

## Try it with a spare USB EFI

An experimental kext can prevent booting. First verify that your unmodified USB copy of OpenCore boots Monterey. Keep your internal EFI unchanged so you can roll back by removing the USB. Test one change at a time.

1. Extract the kit. In the extracted folder, run `sh Wi-Fi/Check-WiFi.command` and `sh Bluetooth/Check-Bluetooth.command` from Terminal to check the device IDs. Both checks run without sudo.
2. Copy `Wi-Fi/Ath10kMac.kext` to the USB's `EFI/OC/Kexts/`. Add the dictionary from [the Wi-Fi entry](Wi-Fi/OpenCore/Kernel-Add-entry.plist) to **Kernel → Add** in the USB config. Each supplied plist contains one entry. Never replace your entire config with one. Avoid duplicate drivers. Validate the config with the matching version of ocvalidate.
3. Boot from the USB. Drag **QCA9377 Wi-Fi.app** into Applications and launch it. Select a WPA2-Personal AES network in the app. If needed, enable the new Ethernet service and DHCP in System Preferences → Network. Keep the app open for key updates. You can minimize it with Command-M.
4. Test Bluetooth in System Preferences. If it already works, leave it alone. Otherwise, check the internal USB port mapping, then try the included **BlueToolFixup.kext** after **Lilu 1.5.4+** using [the Bluetooth entry](Bluetooth/OpenCore/Kernel-Add-entry.plist). Skip this step if BlueToolFixup already loads. Lilu is a separate dependency.

The Wi-Fi kext is unsigned. The app and Bluetooth reader have ad-hoc signatures and no Apple notarization. Review the source before use. No installer runs automatically. WPA3-only, enterprise authentication, native Apple Wi-Fi controls and AirDrop are outside this release.

[Wi-Fi troubleshooting](Wi-Fi/START-HERE.txt) · [Bluetooth troubleshooting](Bluetooth/START-HERE.txt) · [Build-time checks](Wi-Fi/Verification/BUILD-NOTES.txt)

## Help test another card

Open a **Hardware report** issue. Include the exact macOS build, PCI subsystem ID, USB ID, and whether you tested after a complete shutdown or a warm reboot. Tell us what worked at each step. Remove passwords, network names, addresses, serial numbers and personal details from logs. Please keep full EFI folders private.

## Credits and licensing

- [jonasw8/Ath10kMac](https://github.com/jonasw8/Ath10kMac/tree/3d1afc98e60e8605a5d074bfafc8cf61aaeaf41c) provides the Wi-Fi driver. [Review our Monterey changes](Wi-Fi/Patches/monterey.patch).
- [jonasw8/Ath10k-Connectivity](https://github.com/jonasw8/Ath10k-Connectivity/tree/761427d40f9a660c6b6c81602f159e906431fdb9) provides the Objective-C++ connection engine. [Monterey.mm](Wi-Fi/Monterey.mm) is the new AppKit front end.
- [Acidanthera](https://github.com/acidanthera) maintains [BlueToolFixup](https://github.com/acidanthera/BrcmPatchRAM/releases/tag/2.7.2), [Lilu](https://github.com/acidanthera/Lilu/releases) and [MacKernelSDK](https://github.com/acidanthera/MacKernelSDK). The Bluetooth diagnostic uses the USB request format documented by [Linux btusb](https://github.com/torvalds/linux/blob/v6.12/drivers/bluetooth/btusb.c).
- This independent community release includes AI-assisted development and a user-reported hardware test. No upstream endorsement is implied.

The Wi-Fi project is distributed under [GPLv3](LICENSE). See the [firmware, SDK and regulatory notices](Wi-Fi/Licenses), [BlueToolFixup license](Bluetooth/Source/BlueToolFixup-LICENSE.txt) and [Bluetooth reader license](Bluetooth/Source/LICENSE). Firmware is for Qualcomm Atheros hardware only. The download includes the corresponding source archives.
