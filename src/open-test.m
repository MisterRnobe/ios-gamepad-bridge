#import <Foundation/Foundation.h>
@interface Workspace : NSObject
+ (instancetype)defaultWorkspace;
- (BOOL)openApplicationWithBundleID:(NSString *)identifier;
- (BOOL)registerApplication:(NSURL *)url;
- (BOOL)applicationIsInstalled:(NSString *)identifier;
@end
int main(void) {
    @autoreleasepool {
        Workspace *ws=[NSClassFromString(@"LSApplicationWorkspace") defaultWorkspace];
        NSString *identifier=@"local.u2.padtest";
        if ([ws respondsToSelector:@selector(applicationIsInstalled:)]) {
            BOOL found=[ws applicationIsInstalled:identifier];
            printf("registered=%d\n",found);
            if (!found && [ws respondsToSelector:@selector(registerApplication:)])
                printf("registration=%d\n",[ws registerApplication:[NSURL fileURLWithPath:@"/Applications/PadTest.app" isDirectory:YES]]);
        }
        return ![ws openApplicationWithBundleID:identifier];
    }
}
