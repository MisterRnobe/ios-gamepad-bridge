#import <UIKit/UIKit.h>
#import <GameController/GameController.h>
#include <dlfcn.h>

@interface PadApp : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@property(nonatomic,strong) UILabel *titleLabel,*values;
@property(nonatomic,strong) NSTimer *timer;
@property(nonatomic) BOOL loaded;
@property(nonatomic) NSUInteger seen;
@property(nonatomic,weak) GCController *current;
@end

@implementation PadApp
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    self.loaded=dlopen("/Library/MobileSubstrate/DynamicLibraries/U2Bridge.dylib",RTLD_NOW)!=NULL;
    self.window=[[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    UIViewController *vc=[UIViewController new];
    self.window.rootViewController=vc;
    UIView *v=vc.view;
    v.backgroundColor=[UIColor colorWithRed:.04 green:.08 blue:.14 alpha:1];
    self.titleLabel=[UILabel new]; self.values=[UILabel new];
    for (UILabel *l in @[self.titleLabel,self.values]) {
        l.translatesAutoresizingMaskIntoConstraints=NO;
        l.textAlignment=NSTextAlignmentCenter; l.numberOfLines=0;
        l.textColor=UIColor.whiteColor; [v addSubview:l];
        [l.centerXAnchor constraintEqualToAnchor:v.centerXAnchor].active=YES;
        [l.widthAnchor constraintEqualToAnchor:v.widthAnchor multiplier:.94].active=YES;
    }
    self.titleLabel.font=[UIFont boldSystemFontOfSize:30];
    self.titleLabel.textColor=[UIColor colorWithRed:.32 green:.91 blue:.78 alpha:1];
    self.values.font=[UIFont fontWithName:@"Menlo" size:24];
    [self.titleLabel.topAnchor constraintEqualToAnchor:v.topAnchor constant:75].active=YES;
    [self.values.centerYAnchor constraintEqualToAnchor:v.centerYAnchor].active=YES;
    [self.window makeKeyAndVisible];
    [self tick:nil];
    return YES;
}
- (void)applicationDidBecomeActive:(UIApplication *)app {
    self.timer=[NSTimer scheduledTimerWithTimeInterval:1./30 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
}
- (void)applicationWillResignActive:(UIApplication *)app { [self.timer invalidate]; self.timer=nil; }
- (void)tick:(NSTimer *)timer {
    GCController *pad=nil;
    for (GCController *c in [GCController controllers])
        if ([c.vendorName isEqual:@"8BitDo Ultimate 2 Wireless"]) { pad=c; break; }
    static unsigned ticks; if ((++ticks % 300)==0) NSLog(@"Pad Test active %u %@",ticks,pad.vendorName);
    if (pad!=self.current) { self.current=pad; self.seen=0; }
    GCExtendedGamepad *g=pad.extendedGamepad;
    self.titleLabel.text=g ? pad.vendorName : @"Gamepad Bridge";
    if (!g) {
        self.values.text=self.loaded ? @"Подключи 8BitDo по Bluetooth\nи нажми кнопку" : @"Не удалось загрузить U2Bridge";
        return;
    }
    NSArray *keys=@[@"A",@"B",@"X",@"Y",@"LB",@"RB",@"LT",@"RT",@"↑",@"↓",@"←",@"→"];
    NSArray *inputs=@[g.buttonA,g.buttonB,g.buttonX,g.buttonY,g.leftShoulder,g.rightShoulder,
                      g.leftTrigger,g.rightTrigger,g.dpad.up,g.dpad.down,g.dpad.left,g.dpad.right];
    NSMutableString *now=[NSMutableString string], *history=[NSMutableString string];
    for (NSUInteger i=0;i<keys.count;i++) {
        if ([(GCControllerButtonInput *)inputs[i] value] > .2f) { self.seen |= 1u<<i; [now appendFormat:@"%@ ",keys[i]]; }
        if (self.seen & (1u<<i)) [history appendFormat:@"%@ ",keys[i]];
    }
    static NSUInteger reported; if (reported!=self.seen) { reported=self.seen; NSLog(@"Pad Test buttons %@",history); }
    self.values.text=[NSString stringWithFormat:@"GameController  /  Extended Gamepad\n\nНажато   %@\n\nL   %+.2f  %+.2f     R   %+.2f  %+.2f\n\nLT   %.2f        RT   %.2f\n\nПроверено   %@",
        now.length ? now : @"—",g.leftThumbstick.xAxis.value,g.leftThumbstick.yAxis.value,
        g.rightThumbstick.xAxis.value,g.rightThumbstick.yAxis.value,g.leftTrigger.value,g.rightTrigger.value,history];
}
@end
int main(int argc,char **argv) {
    @autoreleasepool {
        freopen([[NSTemporaryDirectory() stringByAppendingPathComponent:@"bridge.log"] fileSystemRepresentation],"w",stderr);
        return UIApplicationMain(argc,argv,nil,NSStringFromClass(PadApp.class));
    }
}
