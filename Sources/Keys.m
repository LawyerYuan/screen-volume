#import "Keys.h"

@implementation Keys {
    CFMachPortRef _port;
    CFRunLoopSourceRef _source;
    EventHotKeyRef _registered[3];
    EventHandlerRef _handler;
}
static CGEventRef volumeKey(CGEventTapProxy proxy,CGEventType type,CGEventRef event,void *ctx) {
    Keys *keys=(__bridge Keys*)ctx;
    if (type==kCGEventTapDisabledByTimeout || type==kCGEventTapDisabledByUserInput) {
        if (keys->_port) CGEventTapEnable(keys->_port,true);
        return event;
    }
    if (type!=(CGEventType)NSEventTypeSystemDefined) return event;
    @autoreleasepool {
        NSEvent *ev=[NSEvent eventWithCGEvent:event];
        if (ev.subtype!=8) return event;
        Action a=mediaAction((int)ev.data1,ev.modifierFlags);
        if (a==KeyIgnore || !keys.acceptsInput || !keys.acceptsInput()) return event;
        if (a!=KeySwallow && keys.change) keys.change(a);
        return NULL;
    }
}
static OSStatus shortcut(EventHandlerCallRef call, EventRef event, void *ctx) {
    EventHotKeyID idn={0};
    if (GetEventParameter(event,kEventParamDirectObject,typeEventHotKeyID,NULL,sizeof(idn),NULL,&idn) ||
        idn.signature!='ScVl' || idn.id<1 || idn.id>3) return eventNotHandledErr;
    Keys *keys=(__bridge Keys*)ctx;
    if (keys.change) keys.change((Action)idn.id);
    return noErr;
}
- (BOOL)hasMedia { return _port && CGEventTapIsEnabled(_port); }
- (BOOL)hasFallback { return _registered[0] && _registered[1] && _registered[2]; }
- (void)enable {
    if (!_handler) {
        EventTypeSpec type={kEventClassKeyboard,kEventHotKeyPressed};
        if (!InstallApplicationEventHandler(shortcut,1,&type,(__bridge void*)self,&_handler)) {
            UInt32 codes[]={kVK_DownArrow,kVK_UpArrow,kVK_ANSI_M};
            for (int i=0;i<3;i++) {
                EventHotKeyID idn={'ScVl',i+1};
                RegisterEventHotKey(codes[i],cmdKey|optionKey|controlKey,idn,GetApplicationEventTarget(),0,&_registered[i]);
            }
        }
    }
    if (_port || !AXIsProcessTrusted()) return;
    // Only subscribe to system-defined media events, never to ordinary typing.
    _port=CGEventTapCreate(kCGSessionEventTap,kCGHeadInsertEventTap,kCGEventTapOptionDefault,
        CGEventMaskBit(NSEventTypeSystemDefined),volumeKey,(__bridge void*)self);
    if (_port) {
        _source=CFMachPortCreateRunLoopSource(NULL,_port,0);
        CFRunLoopAddSource(CFRunLoopGetMain(),_source,kCFRunLoopCommonModes);
        CGEventTapEnable(_port,true);
    }
}
- (void)disable {
    if (_source) { CFRunLoopRemoveSource(CFRunLoopGetMain(),_source,kCFRunLoopCommonModes); CFRelease(_source); _source=NULL; }
    if (_port) { CFMachPortInvalidate(_port); CFRelease(_port); _port=NULL; }
    for (int i=0;i<3;i++) if (_registered[i]) { UnregisterEventHotKey(_registered[i]); _registered[i]=NULL; }
    if (_handler) { RemoveEventHandler(_handler); _handler=NULL; }
}
- (void)dealloc { [self disable]; }
@end
