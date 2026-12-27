#import <Cocoa/Cocoa.h>
#import <Carbon/Carbon.h>
#import <IOKit/hidsystem/ev_keymap.h>
typedef NS_ENUM(NSInteger, Action){ KeyIgnore=0, KeyDownLevel=1, KeyUpLevel=2, KeyMute=3, KeySwallow=4 };
static inline Action mediaAction(int data, NSEventModifierFlags flags) {
    if (flags&(NSEventModifierFlagCommand|NSEventModifierFlagControl|NSEventModifierFlagOption)) return KeyIgnore;
    unsigned code=(unsigned)data>>16;
    if (code!=NX_KEYTYPE_SOUND_UP && code!=NX_KEYTYPE_SOUND_DOWN && code!=NX_KEYTYPE_MUTE) return KeyIgnore;
    if (((data>>8)&0xff)!=0x0a || (code==NX_KEYTYPE_MUTE && (data&1))) return KeySwallow;
    return code==NX_KEYTYPE_SOUND_UP ? KeyUpLevel : code==NX_KEYTYPE_SOUND_DOWN ? KeyDownLevel : KeyMute;
}
@interface Keys : NSObject
@property(nonatomic,copy) void (^change)(Action);
@property(nonatomic,copy) BOOL (^acceptsInput)(void);
@property(nonatomic,readonly) BOOL hasMedia, hasFallback;
- (void)enable;
- (void)disable;
@end
