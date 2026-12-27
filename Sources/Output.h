#pragma once
#import <Foundation/Foundation.h>
#import <CoreAudio/CoreAudio.h>

// A snapshot of the system's selected audio output. Its label is for display
// only. A Core Audio ID can be reused, and different screens can have one name.
@interface ScreenOutput : NSObject
@property(nonatomic) AudioDeviceID device;
@property(nonatomic) AudioStreamID stream;
@property(nonatomic) UInt32 transport;
@property(nonatomic) Float64 rate;
@property(nonatomic,copy) NSString *uid;
@property(nonatomic,copy) NSString *name;
@property(nonatomic,copy) NSString *standby;
@property(nonatomic,readonly) BOOL eligible;
@property(nonatomic,readonly) NSString *connection;
- (BOOL)sameRoute:(ScreenOutput *)other;
@end

ScreenOutput *currentOutput(void);
BOOL stillSelected(ScreenOutput *output);
BOOL isScreenOutput(UInt32 transport, NSString *audioName, NSArray<NSString *> *externalNames);
BOOL isStereoFloat(AudioStreamBasicDescription f);
NSString *standbyReason(BOOL display, BOOL writable, BOOL outputOnly,
                        AudioStreamBasicDescription client, AudioStreamBasicDescription hardware);

typedef struct { int level; BOOL muted; } ScreenLevel;
ScreenLevel savedLevel(NSUserDefaults *prefs, NSString *uid);
void saveLevel(NSUserDefaults *prefs, NSString *uid, ScreenLevel value);
