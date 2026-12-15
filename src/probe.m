#import <Foundation/Foundation.h>
#import <CoreBluetooth/CoreBluetooth.h>
#import <GameController/GameController.h>

@interface Probe : NSObject <CBCentralManagerDelegate, CBPeripheralDelegate>
@property(nonatomic,strong) CBCentralManager *manager;
@property(nonatomic,strong) CBPeripheral *pad;
@property(nonatomic) BOOL hid;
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
        if (![s.UUID isEqual:[CBUUID UUIDWithString:@"1812"]]) continue;
        if ([c.UUID isEqual:[CBUUID UUIDWithString:@"2A4B"]] && (c.properties & CBCharacteristicPropertyRead))
            [p readValueForCharacteristic:c];
        if ([c.UUID isEqual:[CBUUID UUIDWithString:@"2A4D"]] && (c.properties & CBCharacteristicPropertyNotify))
            [p setNotifyValue:YES forCharacteristic:c];
    }
}
- (void)peripheral:(CBPeripheral *)p didUpdateNotificationStateForCharacteristic:(CBCharacteristic *)c error:(NSError *)error {
    NSLog(@"notify %@ enabled=%d error=%@",c.UUID,c.isNotifying,error);
}
- (void)peripheral:(CBPeripheral *)p didUpdateValueForCharacteristic:(CBCharacteristic *)c error:(NSError *)error {
    if (error) { NSLog(@"read %@",error); return; }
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
        [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:12]];
        printf("GameController=%lu HID=%d reports=%lu\n",(unsigned long)[GCController controllers].count,
               probe.hid,(unsigned long)probe.reports);
        if (probe.pad) [probe.manager cancelPeripheralConnection:probe.pad];
        return probe.reports ? 0 : (probe.hid ? 3 : (probe.pad ? 2 : 1));
    }
}
