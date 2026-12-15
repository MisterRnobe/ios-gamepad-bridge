#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include "report.h"

typedef void (*Report)(void *,int32_t,void *,uint32_t,uint32_t,uint8_t *,CFIndex);
typedef struct {
    unsigned index, count, changes;
    uint8_t bytes[1024], last[11];
    uint32_t mask;
    uint8_t low[6], high[6];
} Stream;
static Stream streams[4];

static void receive(void *context,int32_t error,void *sender,uint32_t type,
                    uint32_t rid,uint8_t *bytes,CFIndex length) {
    Stream *s = context;
    if (error || type || length <= 0 || length > (CFIndex)sizeof s->bytes) return;
    (void)sender;
    PadState state;
    if (rid != 1 || !decodePad(bytes,(size_t)length,&state)) return;
    s->mask |= state.buttons;
    for (int i=0;i<6;i++) {
        uint8_t v=bytes[2+i];
        if (!s->count || v<s->low[i]) s->low[i]=v;
        if (!s->count || v>s->high[i]) s->high[i]=v;
    }
    if (s->count++ && !memcmp(s->last,bytes,11)) return;
    bool edge=memcmp(s->last+8,bytes+8,3) || s->last[1]!=bytes[1];
    memcpy(s->last,bytes,11);
    ++s->changes;
    if (edge || s->changes % 20 == 1)
        printf("pad[%u] buttons=%06x hat=%u axes=%u,%u,%u,%u triggers=%u,%u\n",
               s->index,state.buttons,state.hat,state.axes[0],state.axes[1],state.axes[2],
               state.axes[3],state.triggers[0],state.triggers[1]);
}

int main(void) {
    @autoreleasepool {
        setbuf(stdout,NULL);
        void *lib = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit",RTLD_LAZY);
        if (!lib) return 1;
#define API(name, ret, ...) ret (*name)(__VA_ARGS__) = dlsym(lib,#name); if (!name) { puts(#name " missing"); return 1; }
        API(IOHIDManagerCreate,CFTypeRef,CFAllocatorRef,uint32_t)
        API(IOHIDManagerSetDeviceMatching,void,CFTypeRef,CFDictionaryRef)
        API(IOHIDManagerCopyDevices,CFSetRef,CFTypeRef)
        API(IOHIDManagerOpen,int32_t,CFTypeRef,uint32_t)
        API(IOHIDManagerClose,int32_t,CFTypeRef,uint32_t)
        API(IOHIDDeviceGetProperty,CFTypeRef,CFTypeRef,CFStringRef)
        API(IOHIDDeviceScheduleWithRunLoop,void,CFTypeRef,CFRunLoopRef,CFStringRef)
        API(IOHIDDeviceUnscheduleFromRunLoop,void,CFTypeRef,CFRunLoopRef,CFStringRef)
        API(IOHIDDeviceRegisterInputReportCallback,void,CFTypeRef,uint8_t *,CFIndex,Report,void *)
        CFTypeRef manager = IOHIDManagerCreate(NULL,0);
        if (!manager) return 1;
        NSDictionary *filter = @{@"VendorID":@0x2dc8,@"ProductID":@0x6012,@"DeviceUsagePage":@1,@"DeviceUsage":@5};
        IOHIDManagerSetDeviceMatching(manager,(__bridge CFDictionaryRef)filter);
        int32_t err = IOHIDManagerOpen(manager,0);
        if (err) { printf("open error %x\n",err); CFRelease(manager); return 1; }
        NSSet *devices = CFBridgingRelease(IOHIDManagerCopyDevices(manager));
        NSMutableArray *active = [NSMutableArray array];
        for (id item in devices) {
            CFTypeRef d = (__bridge CFTypeRef)item;
            NSString *product = (__bridge id)IOHIDDeviceGetProperty(d,CFSTR("Product"));
            if (![product isEqual:@"8BitDo Ultimate 2 Wireless"] || active.count >= 4) continue;
            Stream *s = &streams[active.count];
            s->index = (unsigned)active.count;
            NSLog(@"pad[%u] descriptor=%@",s->index,(__bridge id)IOHIDDeviceGetProperty(d,CFSTR("ReportDescriptor")));
            IOHIDDeviceScheduleWithRunLoop(d,CFRunLoopGetCurrent(),kCFRunLoopCommonModes);
            IOHIDDeviceRegisterInputReportCallback(d,s->bytes,sizeof s->bytes,receive,s);
            [active addObject:item];
        }
        printf("active=%lu\n",(unsigned long)active.count);
        unsigned total=0;
        for (int i=0; active.count && i<12; ++i) {
            @autoreleasepool {
                [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:5]];
                total=0;
                for (NSUInteger j=0;j<active.count;j++) {
                    total+=streams[j].count;
                    printf("%ds pad[%lu] reports=%u changes=%u\n",5*(i+1),(unsigned long)j,streams[j].count,streams[j].changes);
                }
            }
        }
        for (NSUInteger j=0;j<active.count;j++) {
            Stream *s=&streams[j];
            printf("pad[%u] buttons seen=%06x ranges",s->index,s->mask);
            for (int i=0;i<6;i++) printf(" %u..%u",s->low[i],s->high[i]);
            puts("");
        }
        for (id item in active)
            IOHIDDeviceUnscheduleFromRunLoop((__bridge CFTypeRef)item,CFRunLoopGetCurrent(),kCFRunLoopCommonModes);
        IOHIDManagerClose(manager,0);
        CFRelease(manager);
        return total ? 0 : (active.count ? 3 : 2);
    }
}
