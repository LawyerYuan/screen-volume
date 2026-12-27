// Read only. No taps, audio permissions or output changes.
#import "../Sources/Output.h"
int main(void) {
    @autoreleasepool {
        ScreenOutput *s=currentOutput();
        if (!s.eligible || !stillSelected(s)) {
            NSLog(@"%@",s.standby?:@"输出已切换");
            return 1;
        }
        printf("%s · %s · %.0f Hz · stereo PCM\n",s.name.UTF8String?:"Display",s.connection.UTF8String,s.rate);
        return 0;
    }
}
