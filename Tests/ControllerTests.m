// Exercise the installed controller logic in isolation. No device is opened, no
// OS keystrokes are posted, and the test does not use the app's preferences.
#define main unusedAppEntry
#define targetDevice fakeTarget
#import "../Sources/App.m"
#undef targetDevice
#undef main
#include <assert.h>

static AudioDeviceID current=99;
AudioDeviceID fakeTarget(void) { return current; }
@interface StubDevice : Route
@end
@implementation StubDevice
- (AudioObjectID)device { return 99; }
@end
@interface TestApp : App
@end
@implementation TestApp
- (void)redraw {}
- (void)updateGain {
    Route *r=[self valueForKey:@"route"];
    r->gain.target=gainFor([[self valueForKey:@"level"] intValue],[[self valueForKey:@"muted"] boolValue]);
}
@end
int main(void) {
    @autoreleasepool {
        TestApp *app=[TestApp new];
        StubDevice *device=[StubDevice new];
        [app setValue:device forKey:@"route"];
        [app setValue:@YES forKey:@"active"];
        [app setValue:@47 forKey:@"level"];
        [app act:mediaAction((NX_KEYTYPE_SOUND_DOWN<<16)|0x0a00,0)];
        assert(device->gain.target==gainFor(42,false));
        [app act:mediaAction((NX_KEYTYPE_SOUND_UP<<16)|0x0a00,0)];
        assert(device->gain.target==gainFor(47,false));
        [app act:KeyMute];
        assert(device->gain.target==0);
        [app act:KeyMute];
        assert(device->gain.target==gainFor(47,false));
        for (int i=0;i<25;++i) [app act:KeyUpLevel];
        assert(device->gain.target==1);
        for (int i=0;i<25;++i) [app act:KeyDownLevel];
        assert(device->gain.target==0);
        current=11;
        [app act:KeyUpLevel];
        assert(device->gain.target==0);
        current=99;
        [app setValue:@NO forKey:@"active"];
        [app act:KeyUpLevel];
        assert(device->gain.target==0);
        puts("PASS: media commands 47 -> 42 -> 47, mute/unmute, limits, route change, standby");
    }
    return 0;
}
