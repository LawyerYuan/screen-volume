#import <Foundation/Foundation.h>
#import <CoreAudio/CoreAudio.h>
#import "Level.h"

#define DISPLAY_NAME @"P27QBD-RG"
AudioDeviceID targetDevice(void);
@interface Route : NSObject {
@public GainState gain;
}
@property(readonly) AudioObjectID device;
- (NSString *)start:(AudioDeviceID)device;
- (void)stop;
@end
