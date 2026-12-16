#!/bin/sh
# Local checks only. No elevation, writes, firmware uploads, or network use.
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
cd "$(dirname "$0")" || exit 1
echo "QCA9377 Bluetooth   |   Monterey"
if [ "$(uname -s)" != Darwin ]; then echo 'Run this on Monterey.'; exit 1; fi
printf 'macOS %s  Darwin %s  %s\n' "$(sw_vers -productVersion)" "$(uname -r)" "$(uname -m)"
case "$(uname -r)/$(uname -m)" in
    21.*/x86_64) ;;
    *) echo "Outside the target system. Stopping."; exit 1;;
esac
printf '\nUSB controller\n'
./ReadQCA
r=$?
if [ "$r" -gt 5 ]; then echo 'Reader could not run. Check executable permission and macOS security messages.'; fi
printf '\nLoaded kexts (versions when reported)\n'
kmutil showloaded 2>/dev/null | awk '
/as\.vit9696\.Lilu |as\.acidanthera\.BlueToolFixup |br\.com\.jonasw8\.driver\.ath10kmac / {
 for(i=1;i<=NF;i++) if($i=="as.vit9696.Lilu" || $i=="as.acidanthera.BlueToolFixup" || $i=="br.com.jonasw8.driver.ath10kmac") {print $i,$(i+1); seen=1}
}
END {if(!seen) print "No matching entries reported. Check your USB config if expected."}'
printf '\nCheck System Preferences > Bluetooth for power and pairing.\n'
echo 'Only share the short diagnostic output above. No EFI changes made.'
exit "$r"
