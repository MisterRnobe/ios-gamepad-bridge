#import <UIKit/UIKit.h>
#import <GameController/GameController.h>
#include <dlfcn.h>

@protocol RawPad
- (uint32_t)u2Buttons;
- (uint32_t)u2Seen;
@end

static NSString *names(uint32_t mask) {
    // Tentative Android HID mapping. Keep bit numbers visible for calibration.
    NSArray *labels=@[@"A",@"B",@"3",@"X",@"Y",@"6",@"LB",@"RB",@"9",@"10",
                      @"−",@"+",@"Home",@"L3",@"R3",@"16",@"17",@"18",@"19",@"20",@"21",@"22",@"23",@"24"];
    NSMutableArray *down=[NSMutableArray array];
    for (unsigned i=0;i<24;i++) if (mask&(1u<<i)) [down addObject:labels[i]];
    return down.count ? [down componentsJoinedByString:@" "] : @"—";
}

@interface PadApp : UIResponder <UIApplicationDelegate>
@property(nonatomic,strong) UIWindow *window;
@property(nonatomic,strong) UILabel *titleLabel,*values;
@property(nonatomic,strong) NSTimer *timer;
@property(nonatomic) BOOL loaded;
@property(nonatomic,strong) UIButton *test;
@property(nonatomic,strong) NSArray *steps;
@property(nonatomic) NSInteger step;
@property(nonatomic) NSTimeInterval deadline;
@property(nonatomic) uint32_t raw, pressed;
@property(nonatomic) NSUInteger packets;
@property(nonatomic,strong) NSData *previous;
@property(nonatomic,strong) NSMutableData *delta;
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
    self.values.font=[UIFont fontWithName:@"Menlo" size:21];
    [self.titleLabel.topAnchor constraintEqualToAnchor:v.topAnchor constant:75].active=YES;
    [self.values.centerYAnchor constraintEqualToAnchor:v.centerYAnchor].active=YES;
    self.steps=@[@"Отпусти все кнопки",@"L3 (левый стик)",@"R3 (правый стик)",@"+",@"−",
                 @"L4",@"R4",@"PL",@"PR",@"Квадрат",@"Звезда",@"Home (коротко)"];
    self.step=-1;
    self.test=[UIButton buttonWithType:UIButtonTypeSystem];
    self.test.translatesAutoresizingMaskIntoConstraints=NO;
    self.test.titleLabel.font=[UIFont boldSystemFontOfSize:24];
    self.test.tintColor=self.titleLabel.textColor;
    [self.test setTitle:@"Проверить доп. кнопки" forState:UIControlStateNormal];
    [self.test addTarget:self action:@selector(toggle) forControlEvents:UIControlEventTouchUpInside];
    [v addSubview:self.test];
    [self.test.centerXAnchor constraintEqualToAnchor:v.centerXAnchor].active=YES;
    [self.test.bottomAnchor constraintEqualToAnchor:v.bottomAnchor constant:-42].active=YES;
    [self.test.heightAnchor constraintEqualToConstant:62].active=YES;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(report:) name:@"U2PadReport" object:nil];
    [self.window makeKeyAndVisible];
    [self tick:nil];
    return YES;
}
- (void)applicationDidBecomeActive:(UIApplication *)app {
    self.timer=[NSTimer scheduledTimerWithTimeInterval:1./30 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
}
- (void)report:(NSNotification *)note {
    NSData *data=note.object;
    if (data.length!=34) return;
    const uint8_t *b=data.bytes;
    uint32_t mask=b[8]|(b[9]<<8)|(b[10]<<16);
    if (self.raw!=mask) NSLog(@"pad mask=%06x %@",mask,names(mask));
    if (self.step>=0) {
        self.packets++;
        self.pressed |= mask & ~self.raw;
        if (self.previous) {
            uint8_t *delta=self.delta.mutableBytes;
            const uint8_t *old=self.previous.bytes;
            for (int i=0;i<34;i++) delta[i]|=b[i]^old[i];
        }
    }
    self.raw=mask;
    self.previous=data;
}
- (void)advance {
    if (self.step>=0) NSLog(@"calibration %@ packets=%lu pressed=%06x delta=%@",
        self.steps[self.step],(unsigned long)self.packets,self.pressed,self.delta);
    self.step++;
    if (self.step>=(NSInteger)self.steps.count) { [self toggle]; return; }
    self.delta=[NSMutableData dataWithLength:34];
    self.packets=0; self.pressed=0;
    self.deadline=NSProcessInfo.processInfo.systemUptime+3;
}
- (void)toggle {
    if (self.step>=0) {
        self.step=-1;
        [self.test setTitle:@"Проверить доп. кнопки" forState:UIControlStateNormal];
    } else {
        [self.test setTitle:@"Остановить" forState:UIControlStateNormal];
        [self advance];
    }
}
- (void)applicationWillResignActive:(UIApplication *)app { if (self.step>=0) [self toggle]; [self.timer invalidate]; self.timer=nil; }
- (void)tick:(NSTimer *)timer {
    GCController *pad=nil;
    for (GCController *c in [GCController controllers])
        if ([c.vendorName isEqual:@"8BitDo Ultimate 2 Wireless"]) { pad=c; break; }
    static unsigned ticks; if ((++ticks % 300)==0) NSLog(@"Pad Test active %u %@",ticks,pad.vendorName);
    if (pad!=self.current) { self.current=pad; self.seen=0; }
    GCExtendedGamepad *g=pad.extendedGamepad;
    self.titleLabel.text=g ? pad.vendorName : @"Gamepad Bridge";
    self.test.hidden=!g;
    if (!g) {
        if (self.step>=0) [self toggle];
        self.values.text=self.loaded ? @"Подключи 8BitDo по Bluetooth\nи нажми кнопку" : @"Не удалось загрузить U2Bridge";
        return;
    }
    if (self.step>=0 && NSProcessInfo.processInfo.systemUptime>=self.deadline) [self advance];
    if (self.step>=0) {
        self.titleLabel.text=@"Проверка кнопок";
        self.values.text=[NSString stringWithFormat:@"%@  •  %ld / %lu\n\n%@\n\n%.1f с\n\nHID  %06X   %@",
             self.step ? @"Нажми и отпусти" : @"Подготовка",(long)self.step+1,(unsigned long)self.steps.count,
             self.steps[self.step],self.deadline-NSProcessInfo.processInfo.systemUptime,self.raw,names(self.raw)];
        return;
    }
    id<RawPad> raw=(id)g;
    uint32_t mask=[g respondsToSelector:@selector(u2Buttons)] ? raw.u2Buttons : 0;
    uint32_t seen=[g respondsToSelector:@selector(u2Seen)] ? raw.u2Seen : 0;
    NSArray *keys=@[@"A",@"B",@"X",@"Y",@"LB",@"RB",@"LT",@"RT",@"↑",@"↓",@"←",@"→"];
    NSArray *inputs=@[g.buttonA,g.buttonB,g.buttonX,g.buttonY,g.leftShoulder,g.rightShoulder,
                      g.leftTrigger,g.rightTrigger,g.dpad.up,g.dpad.down,g.dpad.left,g.dpad.right];
    NSMutableString *now=[NSMutableString string], *history=[NSMutableString string];
    for (NSUInteger i=0;i<keys.count;i++) {
        if ([(GCControllerButtonInput *)inputs[i] value] > .2f) { self.seen |= 1u<<i; [now appendFormat:@"%@ ",keys[i]]; }
        if (self.seen & (1u<<i)) [history appendFormat:@"%@ ",keys[i]];
    }
    static NSUInteger reported; if (reported!=self.seen) { reported=self.seen; NSLog(@"Pad Test buttons %@",history); }
    self.values.text=[NSString stringWithFormat:@"GameController  /  Extended Gamepad\n\nНажато   %@\n\nL   %+.2f  %+.2f     R   %+.2f  %+.2f\n\nLT   %.2f        RT   %.2f\n\nПроверено   %@\n\nHID %06X   %@\nВсе HID   %@",
        now.length ? now : @"—",g.leftThumbstick.xAxis.value,g.leftThumbstick.yAxis.value,
        g.rightThumbstick.xAxis.value,g.rightThumbstick.yAxis.value,g.leftTrigger.value,g.rightTrigger.value,history,mask,names(mask),names(seen)];
}
@end
int main(int argc,char **argv) {
    @autoreleasepool {
        freopen([[NSTemporaryDirectory() stringByAppendingPathComponent:@"bridge.log"] fileSystemRepresentation],"w",stderr);
        return UIApplicationMain(argc,argv,nil,NSStringFromClass(PadApp.class));
    }
}
