// Polling interface for SDL and Pad Test. Avoid iOS 10's snapshot dispatch
// path, which assumes a native controller event queue on non-neutral input.
@interface U2Value : NSObject
@property(atomic) float value;
@property(nonatomic,copy) id valueChangedHandler;
@property(nonatomic,copy) id pressedChangedHandler;
@end
@implementation U2Value
- (BOOL)isPressed { return self.value > .5f; }
- (BOOL)isAnalog { return YES; }
@end

@interface U2Stick : NSObject
@property(nonatomic,strong) U2Value *xAxis,*yAxis,*up,*down,*left,*right;
@property(nonatomic,copy) id valueChangedHandler;
@end
@implementation U2Stick
- (instancetype)init {
    if ((self=[super init])) {
        _xAxis=[U2Value new]; _yAxis=[U2Value new];
        _up=[U2Value new]; _down=[U2Value new]; _left=[U2Value new]; _right=[U2Value new];
    }
    return self;
}
- (void)setX:(float)x y:(float)y {
    _xAxis.value=x; _yAxis.value=y;
    _left.value=MAX(-x,0); _right.value=MAX(x,0);
    _up.value=MAX(y,0); _down.value=MAX(-y,0);
}
@end

@interface U2Profile : NSObject
@property(nonatomic,weak) GCController *controller;
@property(atomic) uint32_t u2Buttons, u2Seen;
@property(nonatomic,strong) U2Value *leftThumbstickButton,*rightThumbstickButton;
@property(nonatomic,strong) U2Value *buttonMenu,*buttonOptions,*buttonHome;
@property(nonatomic,strong) U2Value *buttonA,*buttonB,*buttonX,*buttonY;
@property(nonatomic,strong) U2Value *leftShoulder,*rightShoulder,*leftTrigger,*rightTrigger;
@property(nonatomic,strong) U2Stick *dpad,*leftThumbstick,*rightThumbstick;
@property(nonatomic,copy) id valueChangedHandler;
@end
@implementation U2Profile
- (instancetype)init {
    if ((self=[super init])) {
        _leftThumbstickButton=[U2Value new]; _rightThumbstickButton=[U2Value new];
        _buttonMenu=[U2Value new]; _buttonOptions=[U2Value new]; _buttonHome=[U2Value new];
        _buttonA=[U2Value new]; _buttonB=[U2Value new]; _buttonX=[U2Value new]; _buttonY=[U2Value new];
        _leftShoulder=[U2Value new]; _rightShoulder=[U2Value new];
        _leftTrigger=[U2Value new]; _rightTrigger=[U2Value new];
        _dpad=[U2Stick new]; _leftThumbstick=[U2Stick new]; _rightThumbstick=[U2Stick new];
    }
    return self;
}
static float axis(int v) { return (v-127)/(v>127 ? 128.f : 127.f); }
- (void)apply:(PadState)s {
    static const int x[]={0,1,1,1,0,-1,-1,-1};
    static const int y[]={1,1,0,-1,-1,-1,0,1};
    [_dpad setX:s.hat<8 ? x[s.hat] : 0 y:s.hat<8 ? y[s.hat] : 0];
    self.u2Buttons=s.buttons;
    self.u2Seen|=s.buttons;
    _buttonOptions.value=!!(s.buttons&(1u<<10));
    _buttonMenu.value=!!(s.buttons&(1u<<11));
    _buttonHome.value=!!(s.buttons&(1u<<12));
    _leftThumbstickButton.value=!!(s.buttons&(1u<<13));
    _rightThumbstickButton.value=!!(s.buttons&(1u<<14));
    _buttonA.value=!!(s.buttons&1); _buttonB.value=!!(s.buttons&2);
    _buttonX.value=!!(s.buttons&8); _buttonY.value=!!(s.buttons&16);
    _leftShoulder.value=!!(s.buttons&64); _rightShoulder.value=!!(s.buttons&128);
    [_leftThumbstick setX:axis(s.axes[0]) y:-axis(s.axes[1])];
    [_rightThumbstick setX:axis(s.axes[2]) y:-axis(s.axes[3])];
    _leftTrigger.value=s.triggers[1]/255.f; _rightTrigger.value=s.triggers[0]/255.f;
}
@end
