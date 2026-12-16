from pathlib import Path
import struct,plistlib,hashlib,math
p=Path('QCA9377 Wi-Fi.app/Contents')
b=(p/'MacOS/QCA9377WiFi').read_bytes()
def get(o,f='>I',s=b):
 return struct.unpack_from(f,s,o)
assert get(0,'<III')[:2]==(0xfeedfacf,0x01000007) and get(12,'<I')[0]==2
ptr=32
for i in range(get(16,'<I')[0]):
 cmd,n=get(ptr,'<II')
 if cmd==0x1d: off,sz=get(ptr+8,'<II')
 if cmd==0x32: platform,mini,sdk=get(ptr+8,'<III')
 ptr+=n
assert platform==1 and mini==12<<16 and sdk==0xc0300
print('Intel x86_64 Mach-O app, minimum macOS 12.0, SDK 12.3')
magic,l,count=get(off,'>III')
assert magic==0xfade0cc0 and l<=sz
items={}
for i in range(count):
 t,v=get(off+12+8*i,'>II')
 m,n=get(off+v,'>II')
 items[t]=b[off+v:off+v+n]
cd=items[0]
magic,size,v,flags,hashoff,ident,special,slots,limit,hs,ht,_,ps=get(0,'>9I4B',cd)
assert magic==0xfade0c02 and flags&2 and hs==32 and ht==2 and limit==off
assert cd[ident:].split(b'\0')[0].decode()==plistlib.loads((p/'Info.plist').read_bytes())['CFBundleIdentifier']
page=1<<ps
assert slots==math.ceil(limit/page)
def check(i,data):
 start=hashoff+i*hs
 assert cd[start:start+hs]==hashlib.sha256(data).digest(), i
for i in range(slots):check(i,b[i*page:min(limit,(i+1)*page)])
check(-1,(p/'Info.plist').read_bytes())
check(-2,items[2])
cr=(p/'_CodeSignature/CodeResources').read_bytes()
check(-3,cr)
res=plistlib.loads(cr)['files2']
assert res and set(res)==set(str(f.relative_to(p)) for f in (p/'Resources').rglob('*') if f.is_file())
for k,h in res.items():assert hashlib.sha256((p/k).read_bytes()).digest()==h['hash2']
print(f'Ad-hoc signature integrity OK: {slots} SHA256 code pages, identifier, plist, requirements and resources. No Developer ID or notarization.')
