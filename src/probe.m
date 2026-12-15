#import <Foundation/Foundation.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import <GameController/GameController.h>

#include <dlfcn.h>

static NSString *const channel = @"00010203-0405-0607-0809-0A0B0C0D2B12";

static void inspectHID(void) {
    void *lib = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit",RTLD_LAZY);
    if (!lib) { puts("IOKit unavailable"); return; }
    CFTypeRef (*create)(CFAllocatorRef,uint32_t) = dlsym(lib,"IOHIDManagerCreate");
    void (*match)(CFTypeRef,CFArrayRef) = dlsym(lib,"IOHIDManagerSetDeviceMatchingMultiple");
    int32_t (*openManager)(CFTypeRef,uint32_t) = dlsym(lib,"IOHIDManagerOpen");
    int32_t (*closeManager)(CFTypeRef,uint32_t) = dlsym(lib,"IOHIDManagerClose");
    CFSetRef (*copyDevices)(CFTypeRef) = dlsym(lib,"IOHIDManagerCopyDevices");
    if (!create || !match || !openManager || !closeManager || !copyDevices) {
        puts("IOHIDManager API incomplete"); return;
    }
    CFTypeRef manager = create(NULL,0);
    if (!manager) { puts("IOHIDManager creation failed"); return; }
    NSArray *filters = @[@{@"DeviceUsagePage":@1,@"DeviceUsage":@4},
                         @{@"DeviceUsagePage":@1,@"DeviceUsage":@5},
                         @{@"VendorID":@0x2dc8}];
    match(manager,(__bridge CFArrayRef)filters);
    int32_t result = openManager(manager,0);
    if (!result) {
        NSSet *devices = CFBridgingRelease(copyDevices(manager));
        printf("IOHIDManager joystick/gamepad/8BitDo matches=%lu\n",(unsigned long)devices.count);
        CFTypeRef (*get)(CFTypeRef,CFStringRef) = dlsym(lib,"IOHIDDeviceGetProperty");
        if (get) for (id device in devices) {
            CFTypeRef d = (__bridge CFTypeRef)device;
            NSLog(@"HID %@ vid=%@ pid=%@ page=%@ usage=%@ transport=%@",
                  (__bridge id)get(d,CFSTR("Product")),(__bridge id)get(d,CFSTR("VendorID")),
                  (__bridge id)get(d,CFSTR("ProductID")),(__bridge id)get(d,CFSTR("PrimaryUsagePage")),
                  (__bridge id)get(d,CFSTR("PrimaryUsage")),(__bridge id)get(d,CFSTR("Transport")));
        }
        closeManager(manager,0);
    } else printf("IOHIDManager open error=%x\n",(unsigned)result);
    CFRelease(manager);
}

@interface Probe : NSObject <CBCentralManagerDelegate, CBPeripheralDelegate>
@property(nonatomic,strong) CBCentralManager *manager;
@property(nonatomic,strong) CBPeripheral *pad;
@property(nonatomic) BOOL hid;
@property(nonatomic,strong) CBCharacteristic *vendor;
@property(nonatomic) NSTimeInterval started;
@property(nonatomic) NSUInteger packets;
@property(nonatomic) BOOL disconnected;
@property(nonatomic) NSUInteger reports;
@end

@implementation Probe
- (void)centralManagerDidUpdateState:(CBCentralManager *)manager {
    printf("central state=%ld\n", (long)manager.state);
    if (manager.state != CBManagerStatePoweredOn || self.pad) return;
    NSArray *pads = [manager retrieveConnectedPeripheralsWithServices:@[[CBUUID UUIDWithString:@"1812"]]];
    for (CBPeripheral *p in pads) {
        if (![p.name.lowercaseString hasPrefix:@"8bitdo ultimate 2 wireless"]) continue;
        self.pad = p;
        p.delegate = self;
        printf("connected peripheral %s\n", p.name.UTF8String);
        [manager connectPeripheral:p options:nil];
        return;
    }
    puts("no connected Ultimate 2 Wireless advertising HID");
}
- (void)centralManager:(CBCentralManager *)m didConnectPeripheral:(CBPeripheral *)p {
    [p discoverServices:nil];
}
- (void)centralManager:(CBCentralManager *)m didFailToConnectPeripheral:(CBPeripheral *)p error:(NSError *)error {
    NSLog(@"connect failed %@",error);
}
- (void)centralManager:(CBCentralManager *)m didDisconnectPeripheral:(CBPeripheral *)p error:(NSError *)error {
    self.disconnected = YES;
    NSLog(@"disconnected %@",error);
}
- (void)peripheral:(CBPeripheral *)p didDiscoverServices:(NSError *)error {
    if (error) { NSLog(@"services %@",error); return; }
    for (CBService *s in p.services) {
        printf("service %s\n",s.UUID.UUIDString.UTF8String);
        if ([s.UUID isEqual:[CBUUID UUIDWithString:@"1812"]]) self.hid = YES;
        else if (![s.UUID.UUIDString isEqualToString:@"00010203-0405-0607-0809-0A0B0C0D1912"]) continue;
        [p discoverCharacteristics:nil forService:s];
    }
    if (!self.hid) puts("HID matched by retrieval but absent from discovery");
}
- (void)peripheral:(CBPeripheral *)p didDiscoverCharacteristicsForService:(CBService *)s error:(NSError *)error {
    if (error) { NSLog(@"characteristics %@",error); return; }
    for (CBCharacteristic *c in s.characteristics) {
        printf("characteristic %s properties=%lx\n",c.UUID.UUIDString.UTF8String,(unsigned long)c.properties);
        if (![s.UUID isEqual:[CBUUID UUIDWithString:@"1812"]]) {
            if ([c.UUID.UUIDString isEqualToString:channel] && (c.properties & CBCharacteristicPropertyNotify)) {
                self.vendor = c;
                [p setNotifyValue:YES forCharacteristic:c];
            }
            continue;
        }
        if ([c.UUID isEqual:[CBUUID UUIDWithString:@"2A4B"]] && (c.properties & CBCharacteristicPropertyRead))
            [p readValueForCharacteristic:c];
        if ([c.UUID isEqual:[CBUUID UUIDWithString:@"2A4D"]] && (c.properties & CBCharacteristicPropertyNotify))
            [p setNotifyValue:YES forCharacteristic:c];
    }
}
- (void)peripheral:(CBPeripheral *)p didUpdateNotificationStateForCharacteristic:(CBCharacteristic *)c error:(NSError *)error {
    if (c == self.vendor && !error && c.isNotifying)
        self.started = NSProcessInfo.processInfo.systemUptime;
    NSLog(@"notify %@ enabled=%d error=%@",c.UUID,c.isNotifying,error);
}
- (void)peripheral:(CBPeripheral *)p didUpdateValueForCharacteristic:(CBCharacteristic *)c error:(NSError *)error {
    if (error) { NSLog(@"read %@",error); return; }
    if (c == self.vendor) {
        ++_packets;
        if (_packets <= 32 || _packets % 200 == 0)
            NSLog(@"vendor +%.3fs #%lu %@",NSProcessInfo.processInfo.systemUptime-self.started,
                  (unsigned long)_packets,c.value);
        return;
    }
    if ([c.UUID isEqual:[CBUUID UUIDWithString:@"2A4D"]] && ++_reports > 32) return;
    NSLog(@"%@ %@",c.UUID,c.value);
}
@end

int main(void) {
    @autoreleasepool {
        setbuf(stdout,NULL);
        Probe *probe = [Probe new];
        probe.manager = [[CBCentralManager alloc] initWithDelegate:probe queue:nil
                     options:@{CBCentralManagerOptionShowPowerAlertKey:@NO}];
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:12];
        while (!probe.started && !probe.disconnected && deadline.timeIntervalSinceNow > 0)
            [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.2]];
        inspectHID();
        if (probe.started) {
            for (int i=0; i<12 && !probe.disconnected; ++i) {
                [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:5]];
                printf("%ds vendor packets=%lu\n",5*(i+1),(unsigned long)probe.packets);
            }
            if (probe.vendor.isNotifying && !probe.disconnected) {
                [probe.pad setNotifyValue:NO forCharacteristic:probe.vendor];
                [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.5]];
            }
        }
        printf("GameController=%lu HID=%d reports=%lu\n",(unsigned long)[GCController controllers].count,
               probe.hid,(unsigned long)probe.reports);
        if (probe.pad) [probe.manager cancelPeripheralConnection:probe.pad];
        if (probe.disconnected) return 4;
        return probe.reports ? 0 : (probe.hid ? 3 : (probe.pad ? 2 : 1));
    }
}
