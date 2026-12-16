// SPDX-License-Identifier: MIT
// Read-only check for the user's 0cf3:e500 rev 0001 module.
// USB request layouts follow Linux btusb.c, tag v6.12, btusb_setup_qca.
#include <CoreFoundation/CoreFoundation.h>
#include <IOKit/IOKitLib.h>
#include <IOKit/IOCFPlugIn.h>
#include <IOKit/usb/IOUSBLib.h>
#include <stdio.h>
#include "rome.h"

typedef IOUSBDeviceInterface500 **Device;
static int number(io_service_t obj, CFStringRef key) {
    CFTypeRef value = IORegistryEntryCreateCFProperty(obj, key, kCFAllocatorDefault, 0);
    int result = -1;
    if (value && CFGetTypeID(value)==CFNumberGetTypeID()) {
        if (!CFNumberGetValue((CFNumberRef)value,kCFNumberIntType,&result)) result=-1;
    }
    if (value) CFRelease(value);
    return result;
}
static int read_reply(Device d, UInt8 cmd, UInt8 *buf, UInt16 n) {
    if (!((cmd==9 && n==20) || (cmd==5 && n==1))) return 0;
    IOUSBDevRequestTO q = {0};
    q.bmRequestType = 0xc0; // device-to-host vendor query
    q.bRequest = cmd;
    q.wLength = n;
    q.pData = buf;
    q.noDataTimeout = 1200;
    q.completionTimeout = 1800;
    IOReturn r=(*d)->DeviceRequestTO(d,&q);
    if (r!=kIOReturnSuccess || q.wLenDone!=n) {
        printf("USB read %02x unavailable (0x%08x, %u of %u bytes).\n",cmd,(unsigned)r,(unsigned)q.wLenDone,n);
        return 0;
    }
    return 1;
}
static int query(Device d) {
    UInt16 v=0,p=0,r=0;
    UInt8 cls=0,sub=0,proto=0;
    if ((*d)->GetDeviceVendor(d,&v) || (*d)->GetDeviceProduct(d,&p) ||
        (*d)->GetDeviceReleaseNumber(d,&r) || !is_target(v,p,r) ||
        (*d)->GetDeviceClass(d,&cls) || (*d)->GetDeviceSubClass(d,&sub) ||
        (*d)->GetDeviceProtocol(d,&proto) || cls!=0xe0 || sub!=1 || proto!=1) {
        puts("Identity or Bluetooth USB class could not be confirmed. Skipping queries.");
        return 3;
    }
    UInt8 data[20]={0},state=0;
    Version ver;
    if (!read_reply(d,9,data,sizeof data) || !decode(data,sizeof data,&ver)) {
        puts("No usable ROM reply. This can happen when macOS owns the USB device.");
        return 4;
    }
    printf("ROM %08x   Patch %08x   RAM %08x\nChip %02x   Platform %02x   Flags %04x\n",
        ver.rom, ver.patch, ver.ram, ver.chip, ver.platform, ver.flags);
    if (!read_reply(d,5,&state,1)) return 5;
    printf("Status %02x   Patch bit %d   Configuration bit %d\n",
           state,patch_bit(state),config_bit(state));
    puts("These are controller-reported values. Pairing and audio still need a live test.");
    return 0;
}
static int inspect(io_service_t service) {
    IOCFPlugInInterface **plugin=NULL;
    SInt32 score=0;
    IOReturn kr=IOCreatePlugInInterfaceForService(service,kIOUSBDeviceUserClientTypeID,
                                    kIOCFPlugInInterfaceID,&plugin,&score);
    if (kr!=kIOReturnSuccess || !plugin) {
        printf("USB user client unavailable (0x%08x).\n",(unsigned)kr);
        return 3;
    }
    Device d=NULL;
    HRESULT hr=(*plugin)->QueryInterface(plugin,CFUUIDGetUUIDBytes(kIOUSBDeviceInterfaceID500),(LPVOID *)&d);
    IODestroyPlugInInterface(plugin);
    if (hr!=S_OK || !d) { puts("No USB device interface available."); return 3; }
    int result=query(d);
    (*d)->Release(d);
    return result;
}
int main(void) {
    io_iterator_t iter=0;
    IOReturn kr=IOServiceGetMatchingServices(kIOMainPortDefault,IOServiceMatching("IOUSBHostDevice"),&iter);
    if (kr || !iter) { puts("Unable to enumerate USB devices."); return 1; }
    io_service_t obj;
    int found=0, result=2;
    while ((obj=IOIteratorNext(iter))) {
        int v=number(obj,CFSTR("idVendor")),p=number(obj,CFSTR("idProduct"));
        if (v==0x0cf3 && p==0xe500) {
            found++;
            int r=number(obj,CFSTR("bcdDevice"));
            if (r>=0) printf("Found USB 0cf3:e500 revision %04x\n",r);
            else puts("Found USB 0cf3:e500, revision unavailable.");
            if (is_target(v,p,r)) result=inspect(obj);
            else puts("Expected 0001. No controller requests sent.");
        }
        IOObjectRelease(obj);
    }
    IOObjectRelease(iter);
    if (!found) puts("0cf3:e500 is absent from the USB tree. Check the internal Bluetooth port in your USB map.");
    return result;
}
