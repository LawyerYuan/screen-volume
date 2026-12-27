#import <CoreAudio/CATapDescription.h>
#import <CoreAudio/AudioHardwareTapping.h>
#import "Route.h"
#import <unistd.h>

static OSStatus get(AudioObjectID obj, UInt32 sel, UInt32 scope, void *dst, UInt32 n) {
    AudioObjectPropertyAddress a={sel,scope,kAudioObjectPropertyElementMain};
    return AudioObjectGetPropertyData(obj,&a,0,NULL,&n,dst);
}
static NSString *strprop(AudioObjectID obj, UInt32 sel) {
    CFStringRef s=NULL;
    if (get(obj,sel,kAudioObjectPropertyScopeGlobal,&s,sizeof s)) return nil;
    return CFBridgingRelease(s);
}
AudioDeviceID targetDevice(void) {
    AudioDeviceID d=0;
    if (get(kAudioObjectSystemObject,kAudioHardwarePropertyDefaultOutputDevice,
            kAudioObjectPropertyScopeGlobal,&d,sizeof d) || !d) return 0;
    if (![strprop(d,kAudioObjectPropertyName) isEqualToString:DISPLAY_NAME]) return 0;
    UInt32 transport=0;
    if (get(d,kAudioDevicePropertyTransportType,kAudioObjectPropertyScopeGlobal,&transport,sizeof transport)) return 0;
    return (transport==kAudioDeviceTransportTypeDisplayPort || transport==kAudioDeviceTransportTypeHDMI) ? d : 0;
}
static bool playable(AudioStreamBasicDescription f) {
    return f.mFormatID==kAudioFormatLinearPCM && f.mBitsPerChannel==32 &&
        (f.mFormatFlags & kAudioFormatFlagIsFloat) && f.mChannelsPerFrame==2 &&
        f.mSampleRate>0 && (f.mBytesPerFrame==4 || f.mBytesPerFrame==8);
}
static OSStatus render(AudioDeviceID device, const AudioTimeStamp *now,
                       const AudioBufferList *input, const AudioTimeStamp *inTime,
                       AudioBufferList *output, const AudioTimeStamp *outTime, void *context) {
    applyLevel((GainState*)context,input,output);
    return noErr;
}

@implementation Route {
    AudioObjectID _tap, _aggregate;
    AudioDeviceIOProcID _proc;
    BOOL _running;
}
- (void)stop {
    if (_running) AudioDeviceStop(_aggregate,_proc);
    if (_proc) AudioDeviceDestroyIOProcID(_aggregate,_proc);
    if (_aggregate) AudioHardwareDestroyAggregateDevice(_aggregate);
    if (_tap) AudioHardwareDestroyProcessTap(_tap);
    _running=NO; _proc=NULL; _aggregate=0; _tap=0; _device=0;
}
- (void)dealloc { [self stop]; }
- (NSString *)fail:(NSString *)stage code:(OSStatus)e {
    [self stop];
    return [NSString stringWithFormat:@"%@（%d）",stage,(int)e];
}
- (NSString *)start:(AudioDeviceID)d {
    [self stop];
    if (!d || d!=targetDevice()) return @"请先选择外屏输出";
    NSString *uid=strprop(d,kAudioDevicePropertyDeviceUID);
    if (!uid.length) return @"未找到外屏音频设备";
    // Never capture the app's own re-rendered output. Fail closed if PID lookup fails.
    pid_t pid=getpid();
    AudioObjectID me=0;
    UInt32 size=sizeof me;
    AudioObjectPropertyAddress addr={kAudioHardwarePropertyTranslatePIDToProcessObject,
                                     kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain};
    OSStatus e=AudioObjectGetPropertyData(kAudioObjectSystemObject,&addr,sizeof pid,&pid,&size,&me);
    if (e || !me) return [self fail:@"无法排除自身音频" code:e];
    CATapDescription *spec=[[CATapDescription alloc] initExcludingProcesses:@[@(me)] andDeviceUID:uid withStream:0];
    spec.name=@"外屏音量 · 仅此输出";
    spec.privateTap=YES;
    spec.muteBehavior=CATapMutedWhenTapped;
    e=AudioHardwareCreateProcessTap(spec,&_tap);
    if (e || !_tap) return [self fail:@"未能接入系统音频" code:e];
    NSString *tapUID=strprop(_tap,kAudioTapPropertyUID);
    AudioStreamBasicDescription format={0};
    e=get(_tap,kAudioTapPropertyFormat,kAudioObjectPropertyScopeGlobal,&format,sizeof format);
    if (!tapUID.length || e || !playable(format)) return [self fail:@"外屏需要双声道 PCM" code:e];
    NSDictionary *config=@{
        @kAudioAggregateDeviceNameKey:@"外屏音量 · 本机",
        @kAudioAggregateDeviceUIDKey:[@"local.screenvolume." stringByAppendingString:NSUUID.UUID.UUIDString],
        @kAudioAggregateDeviceIsPrivateKey:@YES,
        @kAudioAggregateDeviceIsStackedKey:@NO,
        @kAudioAggregateDeviceMainSubDeviceKey:uid,
        @kAudioAggregateDeviceSubDeviceListKey:@[@{@kAudioSubDeviceUIDKey:uid}],
        @kAudioAggregateDeviceTapAutoStartKey:@NO,
        @kAudioAggregateDeviceTapListKey:@[@{@kAudioSubTapUIDKey:tapUID,@kAudioSubTapDriftCompensationKey:@YES}]
    };
    e=AudioHardwareCreateAggregateDevice((__bridge CFDictionaryRef)config,&_aggregate);
    if (e || !_aggregate) return [self fail:@"无法连接外屏" code:e];
    AudioStreamBasicDescription input={0}, output={0};
    // The display has no input stream. The only input on this private aggregate must be the tap.
    for (int k=0;k<12;k++) {
        e=get(_aggregate,kAudioDevicePropertyStreamFormat,kAudioObjectPropertyScopeInput,&input,sizeof input);
        if (!e) e=get(_aggregate,kAudioDevicePropertyStreamFormat,kAudioObjectPropertyScopeOutput,&output,sizeof output);
        if (!e && playable(input) && playable(output) && input.mSampleRate==output.mSampleRate) break;
        usleep(20000);
    }
    if (e || !playable(input) || !playable(output) || input.mSampleRate!=output.mSampleRate)
        return [self fail:@"输入和输出格式不匹配" code:e];
    if (targetDevice()!=d) return [self fail:@"输出已切换" code:0];
    gain.invalid=false; gain.rendered=0; gain.nonzero=0; gain.last=0;
    e=AudioDeviceCreateIOProcID(_aggregate,render,&gain,&_proc);
    if (e) return [self fail:@"无法准备播放" code:e];
    e=AudioDeviceStart(_aggregate,_proc);
    if (e) return [self fail:@"请检查系统音频权限" code:e];
    _running=YES; _device=d;
    return nil;
}
@end
