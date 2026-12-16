#import <Foundation/Foundation.h>
#include <assert.h>
#include "../src/report.h"
@class GCController;
#import "../src/profile.h"

int main(void) {
    @autoreleasepool {
        U2Profile *p=[U2Profile new];
        PadState neutral={.hat=15,.axes={127,127,127,127}};
        PadState pressed={.hat=7,.axes={0,255,255,0},.triggers={255,0},
                          .buttons=(1u<<11)|(1u<<13)|1};
        [p apply:pressed];
        assert(p.buttonA.isPressed && p.buttonMenu.isPressed && p.leftThumbstickButton.isPressed);
        assert(!p.buttonB.isPressed && !p.buttonOptions.isPressed);
        assert(p.leftThumbstick.xAxis.value == -1 && p.leftThumbstick.yAxis.value == -1);
        assert(p.rightThumbstick.xAxis.value == 1 && p.rightThumbstick.yAxis.value == 1);
        assert(p.dpad.up.isPressed && p.dpad.left.isPressed && !p.dpad.right.isPressed);
        assert(p.rightTrigger.value==1 && p.leftTrigger.value==0);
        [p apply:neutral];
        assert(!p.buttonA.isPressed && !p.buttonMenu.isPressed && !p.leftThumbstickButton.isPressed);
        assert(!p.dpad.up.isPressed && !p.dpad.left.isPressed && !p.rightTrigger.isPressed);
        assert(p.leftThumbstick.xAxis.value==0 && p.rightThumbstick.yAxis.value==0);
        assert(p.u2Buttons==0 && p.u2Seen==pressed.buttons);
    }
}
