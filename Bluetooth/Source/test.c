#include <assert.h>
#include <stdio.h>
#include "rome.h"
int main(void) {
    assert(is_target(0xcf3,0xe500,1));
    assert(!is_target(0xcf3,0xe300,1) && !is_target(0xcf3,0xe500,2) && !is_target(0x8087,0xe500,1));
    Version v={0};
    uint8_t b[20]={2,3,0,0,0xcd,0xab,0x44,0x88,1,2,3,4,5,6,0x80,0x20};
    for (size_t i=0;i<20;i++) assert(!decode(b,i,&v));
    assert(!decode(b,21,&v) && !decode(NULL,20,&v) && decode(b,20,&v));
    assert(v.rom==0x302 && v.patch==0x8844abcd && v.ram==0x04030201);
    assert(v.chip==5 && v.platform==6 && v.flags==0x2080);
    b[0]=b[1]=0;
    assert(!decode(b,20,&v));
    b[0]=b[1]=b[2]=b[3]=255;
    assert(!decode(b,20,&v));
    for(int i=0;i<256;i++) {
        assert(patch_bit(i)==(i>=128));
        assert(config_bit(i)==(i%128>=64));
    }
    puts("ID, revision, short replies, ROM decoding and 256 status combinations passed.");
}
