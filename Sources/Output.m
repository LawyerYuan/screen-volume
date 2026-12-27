#import "Output.h"
#import "Level.h"
#import <Cocoa/Cocoa.h>

@implementation ScreenOutput
- (BOOL)eligible { return _device && _uid.length && !_standby; }
- (NSString *)connection {
    switch (_transport) {
        case kAudioDeviceTransportTypeDisplayPort: return @"DisplayPort";
        case kAudioDeviceTransportTypeHDMI: return @"HDMI";
        case kAudioDeviceTransportTypeUSB: return @"USB";
        case kAudioDeviceTransportTypeThunderbolt: return @"Thunderbolt";
        default: return @"外接显示器";
    }
}
- (BOOL)sameRoute:(ScreenOutput *)other {
    return other && self.device==other.device && self.stream==other.stream &&
           self.transport==other.transport && self.rate==other.rate &&
           (self.uid==other.uid || [self.uid isEqualToString:other.uid]) &&
           (self.standby==other.standby || [self.standby isEqualToString:other.standby]);
}
@end

static NSString *normalized(NSString *s) {
    NSString *lower=[s lowercaseStringWithLocale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]];
    return [[lower componentsSeparatedByCharactersInSet:NSCharacterSet.alphanumericCharacterSet.invertedSet]
            componentsJoinedByString:@""];
}
BOOL isScreenOutput(UInt32 transport, NSString *audioName, NSArray<NSString *> *externalNames) {
    if (transport==kAudioDeviceTransportTypeDisplayPort || transport==kAudioDeviceTransportTypeHDMI) return YES;
    if (transport!=kAudioDeviceTransportTypeUSB && transport!=kAudioDeviceTransportTypeThunderbolt) return NO;
    // A USB audio endpoint alone is not proof of a monitor. Require an
    // unambiguous screen-name match. Never use substring or brand matching.
    NSString *audio=normalized(audioName);
    if (!audio.length) return NO;
    NSUInteger matches=0;
    for (NSString *name in externalNames) {
        NSString *base=normalized(name);
        if (base.length<3) continue;
        if ([audio isEqualToString:base] || [audio isEqualToString:[base stringByAppendingString:@"audio"]] ||
            [audio isEqualToString:[base stringByAppendingString:@"usbaudio"]]) matches++;
    }
    return matches==1;
}
BOOL isStereoFloat(AudioStreamBasicDescription f) {
    return f.mFormatID==kAudioFormatLinearPCM && f.mBitsPerChannel==32 &&
        (f.mFormatFlags & kAudioFormatFlagIsFloat) && f.mChannelsPerFrame==2 &&
        f.mSampleRate>0 && f.mBytesPerFrame==((f.mFormatFlags & kAudioFormatFlagIsNonInterleaved)?4:8);
}
NSString *standbyReason(BOOL display, BOOL writable, BOOL outputOnly,
                        AudioStreamBasicDescription client, AudioStreamBasicDescription hardware) {
    if (!display) return @"待机 · 当前输出未识别为外屏";
    if (writable) return @"待机 · 请用系统音量键直接调节";
    if (!outputOnly) return @"待机 · 仅接管没有输入通道的单流设备";
    if (!isStereoFloat(client) || hardware.mFormatID!=kAudioFormatLinearPCM ||
        hardware.mChannelsPerFrame!=2) return @"待机 · 仅支持双声道 PCM";
    return nil;
}

static OSStatus readValue(AudioObjectID obj, UInt32 selector, UInt32 scope, void *dst, UInt32 n) {
    AudioObjectPropertyAddress address={selector,scope,kAudioObjectPropertyElementMain};
    return AudioObjectGetPropertyData(obj,&address,0,NULL,&n,dst);
}
static NSString *stringValue(AudioObjectID d, UInt32 selector) {
    CFStringRef value=NULL;
    if (readValue(d,selector,kAudioObjectPropertyScopeGlobal,&value,sizeof value)) return nil;
    return CFBridgingRelease(value);
}
static AudioDeviceID defaultOutput(void) {
    AudioDeviceID d=0;
    if (readValue(kAudioObjectSystemObject,kAudioHardwarePropertyDefaultOutputDevice,
                  kAudioObjectPropertyScopeGlobal,&d,sizeof d)) return 0;
    return d;
}
BOOL stillSelected(ScreenOutput *out) {
    return out.eligible && defaultOutput()==out.device &&
           [out.uid isEqualToString:stringValue(out.device,kAudioDevicePropertyDeviceUID)];
}
static BOOL canAdjust(AudioDeviceID d,UInt32 channel) {
    AudioObjectPropertyAddress a={kAudioDevicePropertyVolumeScalar,kAudioObjectPropertyScopeOutput,channel};
    Boolean writable=false;
    return AudioObjectHasProperty(d,&a) && !AudioObjectIsPropertySettable(d,&a,&writable) && writable;
}
static BOOL streamCountIs(AudioDeviceID d,UInt32 scope,UInt32 count) {
    AudioObjectPropertyAddress a={kAudioDevicePropertyStreams,scope,kAudioObjectPropertyElementMain};
    UInt32 bytes=0;
    return !AudioObjectGetPropertyDataSize(d,&a,0,NULL,&bytes) && bytes==count*sizeof(AudioStreamID);
}
static NSArray<NSString *> *externalNames(void) {
    NSMutableArray *names=[NSMutableArray array];
    for (NSScreen *s in NSScreen.screens) {
        NSNumber *number=s.deviceDescription[@"NSScreenNumber"];
        if (number && !CGDisplayIsBuiltin(number.unsignedIntValue) && s.localizedName.length)
            [names addObject:s.localizedName];
    }
    return names;
}
ScreenOutput *currentOutput(void) {
    ScreenOutput *out=[ScreenOutput new];
    AudioDeviceID d=defaultOutput();
    out.device=d;
    out.standby=@"待机 · 等待可用的音频输出";
    if (!d) return out;
    out.name=stringValue(d,kAudioObjectPropertyName);
    out.uid=stringValue(d,kAudioDevicePropertyDeviceUID);
    UInt32 transport=0, alive=0;
    const UInt32 global=kAudioObjectPropertyScopeGlobal, output=kAudioObjectPropertyScopeOutput;
    if (!out.uid.length || readValue(d,kAudioDevicePropertyTransportType,global,&transport,sizeof transport) ||
        readValue(d,kAudioDevicePropertyDeviceIsAlive,global,&alive,sizeof alive) || !alive) return out;
    out.transport=transport;
    BOOL usb=transport==kAudioDeviceTransportTypeUSB || transport==kAudioDeviceTransportTypeThunderbolt;
    BOOL display=isScreenOutput(transport,out.name,usb?externalNames():@[]);
    BOOL writable=display && (canAdjust(d,0) || (canAdjust(d,1) && canAdjust(d,2)));
    BOOL single=display && !writable && streamCountIs(d,kAudioDevicePropertyScopeInput,0) && streamCountIs(d,output,1);
    AudioStreamBasicDescription client={0}, hardware={0};
    if (single) {
        AudioStreamID stream=0;
        if (readValue(d,kAudioDevicePropertyStreams,output,&stream,sizeof stream) || !stream ||
            readValue(stream,kAudioStreamPropertyVirtualFormat,global,&client,sizeof client) ||
            readValue(stream,kAudioStreamPropertyPhysicalFormat,global,&hardware,sizeof hardware)) return out;
        out.stream=stream;
        out.rate=client.mSampleRate;
    }
    out.standby=standbyReason(display,writable,single,client,hardware);
    return out;
}

// The UID stays local. Two monitors with identical labels can have different levels.
ScreenLevel savedLevel(NSUserDefaults *prefs, NSString *uid) {
    NSDictionary *saved=[prefs dictionaryForKey:@"ScreenLevels"][uid];
    if (saved) return (ScreenLevel){bounded([saved[@"level"] intValue]),[saved[@"muted"] boolValue]};
    // v1.0 had just one output. Seed only the first successfully connected
    // screen after upgrading and never copy these settings across devices.
    if (![prefs objectForKey:@"ScreenLevels"] && [prefs objectForKey:@"Level"])
        return (ScreenLevel){bounded((int)[prefs integerForKey:@"Level"]),[prefs boolForKey:@"Muted"]};
    return (ScreenLevel){60,NO};
}
void saveLevel(NSUserDefaults *prefs, NSString *uid, ScreenLevel value) {
    if (!uid.length) return;
    NSMutableDictionary *all=[[prefs dictionaryForKey:@"ScreenLevels"] mutableCopy]?:[NSMutableDictionary dictionary];
    all[uid]=@{@"level":@(bounded(value.level)),@"muted":@(value.muted)};
    [prefs setObject:all forKey:@"ScreenLevels"];
}
