// Linked only into the optional Studio target. AppKit keeps its Swift delegate.
#import <AppKit/AppKit.h>
#import <Sparkle/Sparkle.h>

static NSString *const BetaKey = @"StudioIncludeBeta";

@interface StudioUpdates : NSObject <SPUUpdaterDelegate, NSMenuItemValidation>
@property(nonatomic, strong) SPUStandardUpdaterController *controller;
@end

@implementation StudioUpdates
- (NSSet<NSString *> *)allowedChannelsForUpdater:(SPUUpdater *)updater {
    return [NSUserDefaults.standardUserDefaults boolForKey:BetaKey] ?
        [NSSet setWithObject:@"beta"] : [NSSet set];
}
- (void)toggleBeta:(NSMenuItem *)item {
    NSUserDefaults *settings = NSUserDefaults.standardUserDefaults;
    [settings setBool:![settings boolForKey:BetaKey] forKey:BetaKey];
    if (self.controller.updater.automaticallyChecksForUpdates)
        [self.controller.updater resetUpdateCycleAfterShortDelay];
}
- (void)toggleAutomatic:(NSMenuItem *)item {
    SPUUpdater *updater = self.controller.updater;
    updater.automaticallyChecksForUpdates = !updater.automaticallyChecksForUpdates;
}
- (BOOL)validateMenuItem:(NSMenuItem *)item {
    if (item.action == @selector(toggleBeta:)) {
        item.state = [NSUserDefaults.standardUserDefaults boolForKey:BetaKey] ?
            NSControlStateValueOn : NSControlStateValueOff;
    } else if (item.action == @selector(toggleAutomatic:)) {
        item.state = self.controller.updater.automaticallyChecksForUpdates ?
            NSControlStateValueOn : NSControlStateValueOff;
    }
    return self.controller.updater.canCheckForUpdates;
}

// The Swift entry point creates the application menu during launch.
// Register once, without starting AppKit or making a window active.
+ (void)load {
    @autoreleasepool {
        [NSNotificationCenter.defaultCenter addObserver:self
            selector:@selector(install:) name:NSApplicationDidBecomeActiveNotification object:nil];
    }
}
+ (void)install:(NSNotification *)note {
    static StudioUpdates *updates;
    if (updates || note.object != NSApp) return;
    NSArray<NSString *> *args = NSProcessInfo.processInfo.arguments;
    if ([args containsObject:@"--render"] || [args containsObject:@"--check"]) return;
    NSMenu *menu = NSApp.mainMenu.itemArray.firstObject.submenu;
    if (!menu || ![NSBundle.mainBundle objectForInfoDictionaryKey:@"SUFeedURL"]) return;
    [NSNotificationCenter.defaultCenter removeObserver:self
        name:NSApplicationDidBecomeActiveNotification object:nil];
    updates = [StudioUpdates new];
    updates.controller = [[SPUStandardUpdaterController alloc]
        initWithStartingUpdater:YES updaterDelegate:updates userDriverDelegate:nil];
    [menu insertItemWithTitle:@"Procurar atualizações do Studio…" action:@selector(checkForUpdates:)
                keyEquivalent:@"u" atIndex:0].target = updates.controller;
    [menu insertItemWithTitle:@"Procurar automaticamente" action:@selector(toggleAutomatic:)
                keyEquivalent:@"" atIndex:1].target = updates;
    [menu insertItemWithTitle:@"Incluir versões beta" action:@selector(toggleBeta:)
                keyEquivalent:@"" atIndex:2].target = updates;
    [menu insertItem:NSMenuItem.separatorItem atIndex:3];
}
@end
