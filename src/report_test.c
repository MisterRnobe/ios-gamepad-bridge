#include "report.h"
#include <assert.h>

int main(void) {
    uint8_t b[34] = {1,15,127,127,127,127,0,0,2};
    PadState s;
    assert(decodePad(b,sizeof b,&s) && s.buttons==2 && s.hat==15);
    b[8]=0;
    b[12]=255;
    assert(decodePad(b,sizeof b,&s) && !s.buttons && s.axes[3]==127);
    b[8]=1;
    assert(decodePad(b,sizeof b,&s) && s.buttons==1);
    b[1]=0xf3; b[2]=0; b[5]=255; b[6]=37; b[7]=180; b[10]=128;
    assert(decodePad(b,sizeof b,&s) && s.buttons==0x800001 && s.hat==3);
    assert(s.axes[0]==0 && s.axes[3]==255 && s.triggers[0]==37 && s.triggers[1]==180);
    assert(!decodePad(b,33,&s) && !decodePad(b,35,&s));
    for (unsigned i=0;i<24;i++) {
        b[8]=b[9]=b[10]=0;
        b[8+i/8]=(uint8_t)(1u<<(i%8));
        assert(decodePad(b,sizeof b,&s) && s.buttons==(1u<<i));
    }
    b[0]=5;
    assert(!decodePad(b,sizeof b,&s));
}
