#import "../Sources/Output.h"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        NSArray *screens=@[@"Desk QHD-27",@"Studio Wide"];
        assert(isScreenOutput(kAudioDeviceTransportTypeDisplayPort,@"Unknown 123",@[]));
        assert(isScreenOutput(kAudioDeviceTransportTypeHDMI,nil,@[]));
        assert(isScreenOutput(kAudioDeviceTransportTypeUSB,@"Desk QHD 27 USB Audio",screens));
        assert(isScreenOutput(kAudioDeviceTransportTypeThunderbolt,@"STUDIO WIDE",screens));
        assert(!isScreenOutput(kAudioDeviceTransportTypeUSB,@"USB Audio",screens));
        assert(!isScreenOutput(kAudioDeviceTransportTypeUSB,@"Desk",screens));
        assert(!isScreenOutput(kAudioDeviceTransportTypeUSB,@"Desk QHD-27",@[]));
        assert(!isScreenOutput(kAudioDeviceTransportTypeUSB,@"Twin",@[@"Twin",@"Twin"]));
        assert(!isScreenOutput(kAudioDeviceTransportTypeUSB,@"Desk QHD-27 Headphones",screens));
        const UInt32 ignore[]={kAudioDeviceTransportTypeBuiltIn,kAudioDeviceTransportTypeAggregate,
            kAudioDeviceTransportTypeVirtual,kAudioDeviceTransportTypeBluetooth,
            kAudioDeviceTransportTypeBluetoothLE,kAudioDeviceTransportTypeAirPlay,kAudioDeviceTransportTypeUnknown};
        for (unsigned i=0; i<sizeof(ignore)/sizeof(*ignore); i++)
            assert(!isScreenOutput(ignore[i],@"Studio Wide",screens));
        AudioStreamBasicDescription client={.mSampleRate=48000,.mFormatID=kAudioFormatLinearPCM,
            .mFormatFlags=kAudioFormatFlagIsFloat,.mBytesPerFrame=8,.mChannelsPerFrame=2,.mBitsPerChannel=32};
        AudioStreamBasicDescription hw=client;
        hw.mFormatFlags=kAudioFormatFlagIsSignedInteger; hw.mBitsPerChannel=24;
        assert(!standbyReason(YES,NO,YES,client,hw));
        assert(standbyReason(NO,NO,YES,client,hw));
        assert(standbyReason(YES,YES,YES,client,hw));
        assert(standbyReason(YES,NO,NO,client,hw));
        client.mFormatFlags|=kAudioFormatFlagIsNonInterleaved; client.mBytesPerFrame=4;
        assert(!standbyReason(YES,NO,YES,client,hw));
        hw.mFormatID=kAudioFormat60958AC3;
        assert(standbyReason(YES,NO,YES,client,hw));
        hw.mFormatID=kAudioFormatLinearPCM; hw.mChannelsPerFrame=6;
        assert(standbyReason(YES,NO,YES,client,hw));
        hw.mChannelsPerFrame=2; client.mChannelsPerFrame=8;
        assert(standbyReason(YES,NO,YES,client,hw));
        NSString *suite=[@"test.screenvolume." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *prefs=[[NSUserDefaults alloc] initWithSuiteName:suite];
        assert(savedLevel(prefs,@"new").level==60);
        saveLevel(prefs,@"new",(ScreenLevel){180,YES});
        assert(savedLevel(prefs,@"new").level==100 && savedLevel(prefs,@"new").muted);
        assert(!savedLevel(prefs,@"other").muted && savedLevel(prefs,@"other").level==60);
        [prefs removePersistentDomainForName:suite];
        puts("PASS: HDMI/DP, verified USB/TB, other transports, hardware volume, mic, format and per-UID defaults");
    }
    return 0;
}
