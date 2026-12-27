// Exercise the app's real routing and key logic without opening any audio
// device, registering hotkeys, sending keystrokes or touching user settings.
#define main unusedAppEntry
#define stillSelected fakeSelected
#import "../Sources/App.m"
#undef stillSelected
#undef main
#include <assert.h>

static ScreenOutput *current;
BOOL fakeSelected(ScreenOutput *s) { return s.eligible && [s sameRoute:current]; }
static ScreenOutput *screen(UInt32 identifier, NSString *uid) {
    ScreenOutput *out=[ScreenOutput new];
    out.device=identifier; out.uid=uid; out.name=@"Twin";
    out.transport=kAudioDeviceTransportTypeDisplayPort;
    out.stream=22; out.rate=48000;
    return out;
}

@interface StubDevice : Route
@property(nonatomic) AudioDeviceID connected;
@property(nonatomic) unsigned starts;
@property(nonatomic) BOOL failNext;
@end
@implementation StubDevice
- (AudioDeviceID)device { return _connected; }
- (void)stop { _connected=0; }
- (NSString *)start:(ScreenOutput *)selected {
    if (_failNext) { _failNext=NO; return @"test failure"; }
    _connected=selected.device; ++_starts; gain.rendered=1; gain.invalid=NO;
    return nil;
}
@end

@interface TestApp : App
@property(nonatomic,strong) NSUserDefaults *testPrefs;
@end
@implementation TestApp
- (void)redraw {}
- (ScreenOutput *)output { return current; }
- (NSUserDefaults *)preferences { return _testPrefs; }
@end

int main(void) {
    @autoreleasepool {
        NSString *suite=[@"test.screenvolume." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *prefs=[[NSUserDefaults alloc] initWithSuiteName:suite];
        [prefs setInteger:47 forKey:@"Level"];
        TestApp *app=[TestApp new];
        app.testPrefs=prefs;
        StubDevice *device=[StubDevice new];
        [app setValue:device forKey:@"route"];
        current=screen(99,@"first");
        [app tick];
        assert(device->gain.target==gainFor(47,false));
        [app act:mediaAction((NX_KEYTYPE_SOUND_DOWN<<16)|0x0a00,0)];
        assert(device->gain.target==gainFor(42,false));
        [app act:mediaAction((NX_KEYTYPE_SOUND_UP<<16)|0x0a00,0)];
        assert(device->gain.target==gainFor(47,false));
        [app act:KeyMute];
        assert(device->gain.target==0);
        assert(savedLevel(prefs,@"first").muted);
        // Same label, same numeric ID (reused by HAL), different persistent UID.
        current=screen(99,@"second");
        [app act:KeyMute]; // stale key in the handover window
        assert(device->gain.target==0);
        [app tick];
        assert(device.starts==2 && device->gain.target==gainFor(60,false));
        [app act:KeyDownLevel];
        assert(savedLevel(prefs,@"second").level==55);
        current=screen(21,@"first");
        [app tick];
        assert(device->gain.target==0);
        [app act:KeyMute];
        assert(device->gain.target==gainFor(47,false));
        for (int i=0;i<25;++i) [app act:KeyUpLevel];
        assert(device->gain.target==1);
        for (int i=0;i<25;++i) [app act:KeyDownLevel];
        assert(device->gain.target==0);
        current=screen(77,@"headphones");
        current.standby=@"not an external display";
        [app tick]; [app act:KeyUpLevel];
        assert(!device.connected && device->gain.target==0);
        assert(![prefs dictionaryForKey:@"ScreenLevels"][@"headphones"]);
        current=screen(100,@"second");
        [app tick];
        assert(device->gain.target==gainFor(55,false));
        unsigned starts=device.starts;
        current=screen(100,@"second"); current.name=@"Renamed";
        [app tick]; assert(device.starts==starts);
        current=screen(100,@"second"); current.rate=44100;
        [app tick]; assert(device.starts==starts+1);
        current=screen(100,@"second"); current.standby=@"passthrough";
        [app tick]; assert(!device.connected);
        current=screen(100,@"second"); [app tick];
        assert(device.connected && device->gain.target==gainFor(55,false));
        [app sleep:nil]; assert(!device.connected);
        [app wake:nil]; assert(device.connected && device->gain.target==gainFor(55,false));
        device.failNext=YES;
        current=screen(12,@"third"); [app tick];
        assert(!device.connected && ![prefs dictionaryForKey:@"ScreenLevels"][@"third"]);
        [app retry:nil]; assert(device.connected && device->gain.target==gainFor(60,false));
        [prefs removePersistentDomainForName:suite];
        puts("PASS: migration, level/mute, same-name screens, reused ID, stale keys, standby, reconnect, wake");
    }
    return 0;
}
