#import <GameController/GameController.h>
#import <objc/runtime.h>
#include "report.h"
#import "profile.h"

extern CFTypeRef IOHIDManagerCreate(CFAllocatorRef,uint32_t);
extern void IOHIDManagerSetDeviceMatching(CFTypeRef,CFDictionaryRef);
extern void IOHIDManagerScheduleWithRunLoop(CFTypeRef,CFRunLoopRef,CFStringRef);
extern int32_t IOHIDManagerOpen(CFTypeRef,uint32_t);
extern CFTypeRef IOHIDDeviceGetProperty(CFTypeRef,CFStringRef);
typedef void (*Match)(void *,int32_t,void *,CFTypeRef);
extern void IOHIDManagerRegisterDeviceMatchingCallback(CFTypeRef,Match,void *);
extern void IOHIDManagerRegisterDeviceRemovalCallback(CFTypeRef,Match,void *);
typedef void (*Report)(void *,int32_t,void *,uint32_t,uint32_t,uint8_t *,CFIndex);
extern void IOHIDDeviceRegisterInputReportCallback(CFTypeRef,uint8_t *,CFIndex,Report,void *);

@interface U2Controller : GCController
@property(nonatomic,strong) U2Profile *profile;
@property(atomic) GCControllerPlayerIndex seat;
@property(atomic,copy) void (^pauseBlock)(GCController *);
@end
@implementation U2Controller
- (NSString *)vendorName { return @"8BitDo Ultimate 2 Wireless"; }
- (BOOL)isAttachedToDevice { return NO; }
- (GCControllerPlayerIndex)playerIndex { return self.seat; }
- (void)setPlayerIndex:(GCControllerPlayerIndex)i { self.seat=i; }
- (GCExtendedGamepad *)extendedGamepad { return (id)self.profile; }
- (GCGamepad *)gamepad { return nil; }
- (GCMotion *)motion { return nil; }
- (GCMicroGamepad *)microGamepad { return nil; }
- (void)setControllerPausedHandler:(void (^)(GCController *))block { self.pauseBlock=block; }
- (void (^)(GCController *))controllerPausedHandler { return self.pauseBlock; }
@end

static CFTypeRef manager, device;
static U2Controller *pad;
static uint8_t input[1024], last[11];
static NSArray *(*original)(id,SEL);
static NSArray *controllers(id cls, SEL cmd) {
    NSArray *native=original(cls,cmd) ?: @[];
    @synchronized([U2Controller class]) {
        return pad ? [native arrayByAddingObject:pad] : native;
    }
}
static void receive(void *ctx,int32_t err,void *sender,uint32_t type,uint32_t rid,uint8_t *b,CFIndex n) {
    PadState s;
    if (err || type || ctx!=device || rid!=1 || !decodePad(b,n,&s)) return;
    // Expose full reports only to our local calibration UI on the main run loop.
    static int diagnostic=-1;
    if (diagnostic<0) diagnostic=[NSBundle.mainBundle.bundleIdentifier isEqual:@"local.u2.padtest"];
    if (diagnostic) {
        @autoreleasepool {
            [[NSNotificationCenter defaultCenter] postNotificationName:@"U2PadReport"
                object:[NSData dataWithBytes:b length:n]];
        }
    }
    if (pad && !memcmp(last,b,sizeof last)) return;
    BOOL pause=padPauseEdge(pad!=nil,pad.profile.u2Buttons,s.buttons);
    memcpy(last,b,sizeof last);
    @autoreleasepool {
        if (!pad) {
            U2Controller *c=[U2Controller new];
            c.seat=GCControllerPlayerIndexUnset;
            c.profile=[U2Profile new]; c.profile.controller=c; [c.profile apply:s];
            if (!c.profile) return;
            @synchronized([U2Controller class]) { pad=c; }
            NSLog(@"U2Bridge connected %@",c.vendorName);
            [[NSNotificationCenter defaultCenter] postNotificationName:GCControllerDidConnectNotification object:c];
        } else [pad.profile apply:s];
        if (pause) {
            void (^handler)(GCController *)=pad.pauseBlock;
            if (handler) handler(pad);
            if (!handler) NSLog(@"U2Bridge: missing pause handler");
        }
    }
}
static void attached(void *ctx,int32_t err,void *sender,CFTypeRef d) {
    if (err || device) return;
    NSString *name=(__bridge id)IOHIDDeviceGetProperty(d,CFSTR("Product"));
    if (![name isEqual:@"8BitDo Ultimate 2 Wireless"]) return;
    device=CFRetain(d);
    memset(last,0,sizeof last);
    IOHIDDeviceRegisterInputReportCallback(d,input,sizeof input,receive,(void *)device);
}
static void removed(void *ctx,int32_t err,void *sender,CFTypeRef d) {
    if (d!=device) return;
    U2Controller *old=pad;
    @synchronized([U2Controller class]) { pad=nil; }
    CFRelease(device); device=NULL;
    if (old) {
        old.pauseBlock=nil;
        [old.profile apply:(PadState){.hat=15,.axes={127,127,127,127}}];
    }
    if (old) [[NSNotificationCenter defaultCenter] postNotificationName:GCControllerDidDisconnectNotification object:old];
}
// All manager callbacks and retry attempts run on the main run loop.
static void openManager(unsigned attempt) {
    int32_t result=IOHIDManagerOpen(manager,0);
    NSLog(@"U2Bridge open %x (attempt %u)",(unsigned)result,attempt);
    if (result && attempt == 1) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,2*NSEC_PER_SEC),dispatch_get_main_queue(), ^{
            openManager(2);
        });
    }
}
__attribute__((constructor)) static void startBridge(void) {
    @autoreleasepool {
        // Adapted from the SDL mapping database (see NOTICE).
        // Both SDL2 and SDL3 map the legacy MFi pause callback to Guide (b6).
        // Supply the mapping before SDL initializes its environment. Restrict
        // it to the Ultimate 2 name CRC and retain explicit user overrides.
        const char *key="SDL_GAMECONTROLLERCONFIG";
        const char *old=getenv(key);
        NSString *mapping=@"05006042ac050000010000004f066d01,*,a:b0,b:b1,x:b2,y:b3,"
            "leftshoulder:b4,rightshoulder:b5,start:b6,dpup:h0.1,dpright:h0.2,"
            "dpdown:h0.4,dpleft:h0.8,leftx:a0,lefty:a1,lefttrigger:a2,"
            "rightx:a3,righty:a4,righttrigger:a5,platform:iOS,";
        if (old && *old) mapping=[mapping stringByAppendingFormat:@"\n%s",old];
        if (setenv(key,mapping.UTF8String,1)) NSLog(@"U2Bridge SDL mapping failed");
        Method method=class_getClassMethod([GCController class],@selector(controllers));
        if (!method) return;
        original=(void *)method_getImplementation(method);
        method_setImplementation(method,(IMP)controllers);
        dispatch_async(dispatch_get_main_queue(), ^{
            manager=IOHIDManagerCreate(NULL,0);
            if (!manager) { NSLog(@"U2Bridge: HID manager unavailable"); return; }
            NSDictionary *filter=@{@"VendorID":@0x2dc8,@"ProductID":@0x6012,@"DeviceUsagePage":@1,@"DeviceUsage":@5};
            IOHIDManagerSetDeviceMatching(manager,(__bridge CFDictionaryRef)filter);
            IOHIDManagerRegisterDeviceMatchingCallback(manager,attached,NULL);
            IOHIDManagerRegisterDeviceRemovalCallback(manager,removed,NULL);
            IOHIDManagerScheduleWithRunLoop(manager,CFRunLoopGetMain(),kCFRunLoopCommonModes);
            openManager(1);
        });
    }
}
