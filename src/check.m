#import <GameController/GameController.h>
int main(void) {
    @autoreleasepool {
        [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:3]];
        for (GCController *c in [GCController controllers]) {
            GCExtendedGamepad *g=c.extendedGamepad;
            NSLog(@"GC %@ profile=%@ A=%f X=%f",c.vendorName,NSStringFromClass(g.class),g.buttonA.value,g.leftThumbstick.xAxis.value);
            if (g && [c.vendorName hasPrefix:@"8BitDo"]) return 0;
        }
        return 2;
    }
}
