// A disposable older host exercises the installed Sparkle framework. Never
// relaunch the replacement, which would start the user's window manager.
#import <Cocoa/Cocoa.h>
#import <Sparkle/Sparkle.h>

@interface UpdateHost : NSObject <NSApplicationDelegate, SPUUserDriver, SPUUpdaterDelegate>
@property(strong) SPUUpdater *updater;
@end

@implementation UpdateHost
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    NSBundle *bundle = NSBundle.mainBundle;
    self.updater = [[SPUUpdater alloc] initWithHostBundle:bundle applicationBundle:bundle
                                             userDriver:self delegate:self];
    NSError *error = nil;
    if (![self.updater startUpdater:&error] || !self.updater.automaticallyChecksForUpdates ||
        !self.updater.automaticallyDownloadsUpdates) {
        NSLog(@"Automatic checks and downloads must both be enabled. %@", error);
        exit(1);
    }
    NSLog(@"Automatic update check started");
    [self.updater checkForUpdatesInBackground];
}
// Redirect only the local test download. Leave the signed feed bytes intact.
- (void)updater:(SPUUpdater *)updater willDownloadUpdate:(SUAppcastItem *)item
    withRequest:(NSMutableURLRequest *)request {
    NSURL *feed = updater.feedURL;
    if ([feed.host isEqualToString:@"127.0.0.1"]) {
        request.URL = [[feed URLByDeletingLastPathComponent] URLByAppendingPathComponent:request.URL.lastPathComponent];
    }
}
- (BOOL)updaterShouldRelaunchApplication:(SPUUpdater *)updater { return NO; }
- (BOOL)updater:(SPUUpdater *)updater willInstallUpdateOnQuit:(SUAppcastItem *)item
    immediateInstallationBlock:(void (^)(void))install {
    NSLog(@"Installing build %@ on quit", item.versionString);
    dispatch_async(dispatch_get_main_queue(), ^{ [NSApp terminate:nil]; });
    return YES;
}
- (void)updater:(SPUUpdater *)updater didAbortWithError:(NSError *)error {
    NSLog(@"Update aborted. %@", error);
    exit(1);
}
- (void)showUpdatePermissionRequest:(SPUUpdatePermissionRequest *)request
    reply:(void (^)(SUUpdatePermissionResponse *))reply { NSLog(@"Unexpected permission prompt"); exit(1); }
- (void)showUserInitiatedUpdateCheckWithCancellation:(void (^)(void))cancel {}
- (void)showUpdateFoundWithAppcastItem:(SUAppcastItem *)item state:(SPUUserUpdateState *)state
    reply:(void (^)(SPUUserUpdateChoice))reply { NSLog(@"Unexpected manual installation prompt"); exit(1); }
- (void)showUpdateReleaseNotesWithDownloadData:(SPUDownloadData *)data {}
- (void)showUpdateReleaseNotesFailedToDownloadWithError:(NSError *)error {}
- (void)showUpdateNotFoundWithError:(NSError *)error acknowledgement:(void (^)(void))ack {
    NSLog(@"No update found. %@", error);
    exit(1);
}
- (void)showUpdaterError:(NSError *)error acknowledgement:(void (^)(void))ack {
    NSLog(@"Update failed. %@", error);
    exit(1);
}
- (void)showDownloadInitiatedWithCancellation:(void (^)(void))cancel {}
- (void)showDownloadDidReceiveExpectedContentLength:(uint64_t)length {}
- (void)showDownloadDidReceiveDataOfLength:(uint64_t)length {}
- (void)showDownloadDidStartExtractingUpdate {}
- (void)showExtractionReceivedProgress:(double)progress {}
- (void)showReadyToInstallAndRelaunch:(void (^)(SPUUserUpdateChoice))reply {
    NSLog(@"Unexpected manual relaunch prompt");
    exit(1);
}
- (void)showInstallingUpdateWithApplicationTerminated:(BOOL)terminated
    retryTerminatingApplication:(void (^)(void))retry {}
- (void)showUpdateInstalledAndRelaunched:(BOOL)relaunched acknowledgement:(void (^)(void))ack { ack(); }
- (void)dismissUpdateInstallation {}
@end

int main(void) {
    @autoreleasepool {
        NSApplication *app = NSApplication.sharedApplication;
        UpdateHost *host = [UpdateHost new];
        app.delegate = host;
        [app run];
    }
    return 0;
}
