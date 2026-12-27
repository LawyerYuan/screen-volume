#import "../Sources/Level.h"
#import "../Sources/Keys.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    assert(gainFor(-1,false)==0 && gainFor(110,false)==1 && gainFor(50,false)==.25f && gainFor(90,true)==0);
    assert(mediaAction((NX_KEYTYPE_SOUND_UP<<16)|0x0a00,0)==KeyUpLevel);
    assert(mediaAction((NX_KEYTYPE_SOUND_DOWN<<16)|0x0a01,0)==KeyDownLevel);
    assert(mediaAction((NX_KEYTYPE_MUTE<<16)|0x0a00,0)==KeyMute);
    assert(mediaAction((NX_KEYTYPE_MUTE<<16)|0x0a01,0)==KeySwallow);
    assert(mediaAction((NX_KEYTYPE_SOUND_DOWN<<16)|0x0b00,0)==KeySwallow);
    assert(mediaAction((NX_KEYTYPE_PLAY<<16)|0x0a00,0)==KeyIgnore);
    assert(mediaAction(0x0a00,NSEventModifierFlagOption)==KeyIgnore);
    enum { n=512 };
    float l[n], r[n], interleaved[2*n], outL[n], outR[n];
    AudioBufferList *src=calloc(1,sizeof(AudioBufferList)+sizeof(AudioBuffer));
    AudioBufferList *dst=calloc(1,sizeof(AudioBufferList)+sizeof(AudioBuffer));
    AudioBufferList mid={1,{{2,sizeof interleaved,interleaved}}};
    src->mNumberBuffers=dst->mNumberBuffers=2;
    src->mBuffers[0]=(AudioBuffer){1,sizeof l,l}; src->mBuffers[1]=(AudioBuffer){1,sizeof r,r};
    dst->mBuffers[0]=(AudioBuffer){1,sizeof l,outL}; dst->mBuffers[1]=(AudioBuffer){1,sizeof r,outR};
    for (int i=0;i<n;i++) { l[i]=sinf(.05*i); r[i]=-.25f*l[i]; }
    GainState state={0};
    state.last=state.target=gainFor(50,false);
    applyLevel(&state,src,&mid);
    state.target=1;
    applyLevel(&state,&mid,dst);
    applyLevel(&state,&mid,dst);
    for (int i=0;i<n;i++) assert(outL[i]==l[i]*.25f && outR[i]==r[i]*.25f);
    assert(state.rendered==3 && state.nonzero==3 && !state.invalid);
    state.target=0;
    applyLevel(&state,src,dst);
    assert(outL[n-1]==0 && fabsf(outL[10])>0);
    applyLevel(&state,src,dst);
    for (int i=0;i<n;i++) assert(outL[i]==0 && outR[i]==0);
    src->mBuffers[0].mDataByteSize-=4;
    applyLevel(&state,src,dst);
    assert(state.invalid);
    free(src);free(dst);
    puts("PASS: stereo packed/planar, level limits, fade, mute, invalid format, media keys");
}
