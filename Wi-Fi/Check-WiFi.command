#!/bin/sh
# Read-only, local diagnostics. Does not write a file or change EFI.
set -u
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
printf 'QCA9377 Wi-Fi check\n'
if [ "$(uname -s)" != Darwin ]; then echo 'Run this on your Mac.'; exit 1; fi
printf 'macOS %s   Darwin %s   %s\n' "$(sw_vers -productVersion)" "$(uname -r)" "$(uname -m)"
case "$(uname -r)/$(uname -m)" in
    21.*/x86_64) ;;
    *) echo 'Outside the Monterey Intel target. Do not use this build.';;
esac
ioreg -p IOService -r -c IOPCIDevice -w0 -l -d 1 | awk '
function hexid(a) {gsub(/[<>]/,"",a); return tolower(substr(a,3,2) substr(a,1,2))}
function report() {
 if (vendor=="168c" && device=="0042") {
   found=1
   print "Found PCI 168c:0042. Subsystem " (sv?sv:"????") ":" (sd?sd:"????")
 }
 vendor=device=sv=sd=""
}
/\+-o / {report()}
/"vendor-id" = </ {vendor=hexid($NF)}
/"device-id" = </ {device=hexid($NF)}
/"subsystem-vendor-id" = </ {sv=hexid($NF)}
/"subsystem-id" = </ {sd=hexid($NF)}
END {report(); if (!found) print "PCI 168c:0042 was not visible in this scan. Verify the hardware ID before testing."}'
printf '\nLoaded extension\n'
kmutil showloaded 2>/dev/null | grep -i 'br.com.jonasw8.driver.ath10kmac' || echo 'No loaded Ath10kMac entry reported.'
printf '\nDriver properties\n'
ioreg -r -c Ath10kPCIDevice -d 1 -l -w0 | awk '
/"Ath10k(BuildProfile|ChipRevision|RequestedBoardKey|PreparedBoardKey|PreparedBoardSelection|BoardLookupStatus|FirmwareProfileAvailable|FirmwareStatus|FirmwareBootStatus|WMIInitStatus|WMIRuntimeStatus|WMIScanStatus|RuntimeStatus|BoardUploadStatus|PreparedFirmwareVersion)" = / { sub(/^[^"]*/,"");print; found=1 }
END {if(!found) print "No matching driver properties. This is expected before the USB test."}'
printf '\nReview the output before sharing it. No changes were made.\n'
