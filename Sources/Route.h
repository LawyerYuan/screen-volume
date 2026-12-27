#import <Foundation/Foundation.h>
#import <CoreAudio/CoreAudio.h>
#import "Level.h"

#import "Output.h"
@interface Route : NSObject {
@public GainState gain;
}
@property(readonly) AudioObjectID device;
- (NSString *)start:(ScreenOutput *)output;
- (void)stop;
@end
