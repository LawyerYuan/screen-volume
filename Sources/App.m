#import "Keys.h"
#import "Route.h"
#import <os/log.h>

static NSTextField *label(NSView *view,NSRect frame,CGFloat size,BOOL bold) {
    NSTextField *t=[NSTextField labelWithString:@""];
    t.frame=frame;
    t.font=[NSFont systemFontOfSize:size weight:bold?NSFontWeightSemibold:NSFontWeightRegular];
    t.textColor=bold?NSColor.labelColor:NSColor.secondaryLabelColor;
    t.lineBreakMode=NSLineBreakByTruncatingTail;
    [view addSubview:t]; return t;
}
static NSButton *button(NSView *view,NSRect frame,NSString *title,id target,SEL action) {
    NSButton *b=[NSButton buttonWithTitle:title target:target action:action];
    b.frame=frame; b.bezelStyle=NSBezelStyleRounded; [view addSubview:b]; return b;
}
static const AudioObjectPropertyAddress defaultAddress={
    kAudioHardwarePropertyDefaultOutputDevice,kAudioObjectPropertyScopeGlobal,kAudioObjectPropertyElementMain
};
@interface App : NSObject<NSApplicationDelegate>
@end
@implementation App {
    NSStatusItem *_item;
    NSPopover *_pop;
    NSTextField *_device,*_state,*_percent,*_tip;
    NSButton *_mute,*_grant,*_retry;
    NSSlider *_slider;
    Route *_route;
    Keys *_keys;
    NSString *_failure;
    ScreenOutput *_selected;
    AudioObjectPropertyListenerBlock _listener;
    int _level;
    BOOL _muted,_sleeping,_busy,_active,_signal;
    int _stalled;
    unsigned _lastCount;
    NSTimer *_timer;
}
- (void)buildPanel {
    _item=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    _item.button.target=self; _item.button.action=@selector(toggle:);
    _item.button.font=[NSFont monospacedDigitSystemFontOfSize:12 weight:NSFontWeightMedium];
    _item.button.imagePosition=NSImageLeading;
    _item.button.toolTip=@"外屏音量";
    _pop=[NSPopover new]; _pop.behavior=NSPopoverBehaviorTransient;
    NSViewController *content=[NSViewController new];
    NSView *v=[[NSView alloc] initWithFrame:NSMakeRect(0,0,326,230)];
    content.view=v; _pop.contentViewController=content;
    _device=label(v,NSMakeRect(18,190,200,23),16,YES);
    _device.lineBreakMode=NSLineBreakByTruncatingMiddle;
    _percent=label(v,NSMakeRect(218,187,90,28),21,YES);
    _percent.font=[NSFont monospacedDigitSystemFontOfSize:21 weight:NSFontWeightSemibold];
    _percent.alignment=NSTextAlignmentRight;
    _state=label(v,NSMakeRect(18,166,292,19),12,NO);
    _mute=button(v,NSMakeRect(11,123,43,34),@"",self,@selector(mute:));
    _mute.bordered=NO; _mute.imagePosition=NSImageOnly;
    _slider=[NSSlider sliderWithValue:_level minValue:0 maxValue:100 target:self action:@selector(slide:)];
    _slider.frame=NSMakeRect(58,128,250,24); _slider.continuous=YES;
    [_slider setAccessibilityLabel:@"外屏音量"]; [v addSubview:_slider];
    _tip=label(v,NSMakeRect(18,99,298,20),12,NO);
    _grant=button(v,NSMakeRect(11,59,154,32),@"启用键盘音量键",self,@selector(permission:));
    _retry=button(v,NSMakeRect(165,59,83,32),@"重连",self,@selector(retry:));
    button(v,NSMakeRect(248,59,67,32),@"退出",self,@selector(quit:));
    NSBox *line=[[NSBox alloc] initWithFrame:NSMakeRect(18,50,290,1)]; line.boxType=NSBoxSeparator; [v addSubview:line];
    label(v,NSMakeRect(18,15,298,22),11,NO).stringValue=@"切换输出时自动跟随。退出前请先调低音响音量。";
}
- (void)toggle:(id)sender {
    if (_pop.shown) [_pop close]; else [_pop showRelativeToRect:_item.button.bounds ofView:_item.button preferredEdge:NSRectEdgeMinY];
}
- (BOOL)applicationShouldHandleReopen:(NSApplication*)app hasVisibleWindows:(BOOL)visible {
    if (!_pop.shown) [self toggle:nil];
    return NO;
}
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    if ([NSRunningApplication runningApplicationsWithBundleIdentifier:NSBundle.mainBundle.bundleIdentifier].count>1) {
        [NSApp terminate:nil]; return;
    }
    NSUserDefaults *p=NSUserDefaults.standardUserDefaults;
    _route=[Route new]; _keys=[Keys new];
    __weak App *weakSelf=self;
    _keys.acceptsInput=^BOOL{ return [weakSelf controlsCurrentOutput]; };
    _keys.change=^(Action a){ [weakSelf act:a]; };
    [self buildPanel]; [self redraw];
    _listener=^(UInt32 count,const AudioObjectPropertyAddress *addresses){ [weakSelf tick]; };
    AudioObjectAddPropertyListenerBlock(kAudioObjectSystemObject,&defaultAddress,dispatch_get_main_queue(),_listener);
    NSNotificationCenter *nc=NSWorkspace.sharedWorkspace.notificationCenter;
    [nc addObserver:self selector:@selector(sleep:) name:NSWorkspaceWillSleepNotification object:nil];
    [nc addObserver:self selector:@selector(wake:) name:NSWorkspaceDidWakeNotification object:nil];
    [self tick];
    _timer=[NSTimer timerWithTimeInterval:.5 target:self selector:@selector(timerFired:) userInfo:nil repeats:YES];
    _timer.tolerance=.08;
    [NSRunLoop.mainRunLoop addTimer:_timer forMode:NSRunLoopCommonModes];
    if (![p boolForKey:@"FirstShow"]) { [p setBool:YES forKey:@"FirstShow"]; [self toggle:nil]; }
}
- (void)timerFired:(NSTimer*)timer { [self tick]; }
- (void)stop {
    [_keys disable]; [_route stop]; _active=NO; _signal=NO; _lastCount=0; _stalled=0;
}
- (void)sleep:(NSNotification*)note { _sleeping=YES; [self stop]; _selected=nil; [self redraw]; }
- (void)wake:(NSNotification*)note { _sleeping=NO; [self retry:nil]; }
- (ScreenOutput *)output { return currentOutput(); }
- (NSUserDefaults *)preferences { return NSUserDefaults.standardUserDefaults; }
- (BOOL)controlsCurrentOutput {
    return _active && !_busy && _route.device==_selected.device && stillSelected(_selected);
}
- (void)tick {
    if (_busy || _sleeping) return;
    ScreenOutput *next=[self output];
    if (![next sameRoute:_selected]) {
        _busy=YES;
        [self stop];
        _selected=next;
        _failure=nil;
        if (next.eligible) {
            ScreenLevel saved=savedLevel(self.preferences,next.uid);
            _level=saved.level;
            _muted=saved.muted;
            _route->gain.target=gainFor(_level,_muted);
            _failure=[_route start:next];
            if (!_failure) [self updateGain];
        }
        if (_failure) os_log_error(OS_LOG_DEFAULT,"ScreenVolume: %{public}@",_failure);
        _busy=NO; [self redraw];
    } else if (![_selected.name isEqualToString:next.name] && next.name.length) {
        _selected.name=next.name;
        [self redraw];
    }
    if (!_route.device) return;
    unsigned now=_route->gain.rendered;
    _stalled=(now==_lastCount)?_stalled+1:0; _lastCount=now;
    if (_route->gain.invalid || _stalled>10) {
        _failure=_route->gain.invalid?@"声道格式异常，已停止处理":@"无音频回调，请检查权限后重连";
        os_log_error(OS_LOG_DEFAULT,"ScreenVolume: %{public}@",_failure);
        [self stop]; [self redraw]; return;
    }
    BOOL hadMedia=_keys.hasMedia;
    if (now>0) [_keys enable];
    BOOL signal=_route->gain.nonzero>0;
    if (_active!=(now>0) || _signal!=signal || hadMedia!=_keys.hasMedia) {
        _active=now>0; _signal=signal;
        os_log(OS_LOG_DEFAULT,"ScreenVolume: active=%d signal=%d media=%d fallback=%d",_active,_signal,_keys.hasMedia,_keys.hasFallback);
        [self redraw];
    }
}
- (void)redraw {
    _device.stringValue=_selected.name.length?_selected.name:@"外屏音量";
    _device.toolTip=_device.stringValue;
    _item.button.toolTip=_selected.eligible?_device.stringValue:@"外屏音量 · 待机";
    BOOL silent=_muted||_level==0;
    NSString *glyph=!_active?@"display":silent?@"speaker.slash.fill":_level<35?@"speaker.wave.1.fill":_level<70?@"speaker.wave.2.fill":@"speaker.wave.3.fill";
    NSImage *img=[NSImage imageWithSystemSymbolName:glyph accessibilityDescription:@"外屏音量"];
    img.template=YES; _item.button.image=img;
    _item.button.title=_active?[NSString stringWithFormat:@" %d%%",silent?0:_level]:@"";
    _percent.stringValue=_active?(_muted?@"静音":[NSString stringWithFormat:@"%d%%",_level]):@"—";
    _slider.intValue=_active?_level:0; _slider.enabled=_active;
    _mute.image=[NSImage imageWithSystemSymbolName:silent?@"speaker.slash.fill":glyph accessibilityDescription:silent?@"取消静音":@"静音"];
    _mute.enabled=_active; _mute.toolTip=silent?@"取消静音":@"静音";
    _state.textColor=_failure?NSColor.systemOrangeColor:NSColor.secondaryLabelColor;
    _state.stringValue=_failure?:_selected.standby?:(!_selected?@"正在检测声音输出…":!_active?
        @"正在连接外屏…":[NSString stringWithFormat:@"%@ · %@",_selected.connection,
            _signal?@"已接收音频 · 立体声":@"已连接 · 等待播放"]);
    _state.toolTip=_state.stringValue;
    _tip.stringValue=_active?(_keys.hasFallback?@"⌃⌥⌘  +  ↑ / ↓ 调节音量，M 静音":@"菜单栏可调节音量，备用快捷键有冲突"):
        _selected.eligible?@"需允许系统音频访问，无需麦克风":@"在系统声音设置中选择外屏作为输出";
    _grant.enabled=_active&&!_keys.hasMedia;
    _grant.title=_keys.hasMedia?@"音量键已启用":@"启用键盘音量键";
    _retry.enabled=!_busy;
}
- (void)permission:(id)sender {
    NSDictionary *opts=@{(__bridge NSString *)kAXTrustedCheckOptionPrompt:@YES};
    AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)opts);
}
- (void)updateGain {
    _route->gain.target=gainFor(_level,_muted);
    saveLevel(self.preferences,_selected.uid,(ScreenLevel){_level,_muted});
}
- (void)act:(Action)a {
    if (![self controlsCurrentOutput]) return;
    if (a==KeyMute) {
        if (!_level) { _level=5; _muted=NO; } else _muted=!_muted;
    } else if (a==KeyDownLevel || a==KeyUpLevel) {
        if (_muted && a==KeyDownLevel) return;
        _level=bounded(_level+(a==KeyDownLevel?-5:5)); _muted=NO;
    } else return;
    [self updateGain]; [self redraw];
}
- (void)mute:(id)sender { [self act:KeyMute]; }
- (void)slide:(NSSlider*)slider {
    if (![self controlsCurrentOutput]) { [self redraw]; return; }
    _level=bounded(slider.intValue); _muted=NO; [self updateGain]; [self redraw];
}
- (void)retry:(id)sender { if (!_busy) { [self stop]; _selected=nil; _failure=nil; [self tick]; [self redraw]; } }
- (void)quit:(id)sender { [NSApp terminate:nil]; }
- (void)applicationWillTerminate:(NSNotification*)note {
    if (_listener) AudioObjectRemovePropertyListenerBlock(kAudioObjectSystemObject,&defaultAddress,dispatch_get_main_queue(),_listener);
    [_timer invalidate]; [self stop];
}
@end

int main(int argc,const char *argv[]) {
    @autoreleasepool {
        NSApplication *app=NSApplication.sharedApplication;
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        App *delegate=[App new]; app.delegate=delegate;
        [app run];
        (void)delegate;
    }
    return 0;
}
