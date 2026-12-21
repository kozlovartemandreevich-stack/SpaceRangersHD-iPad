#define SDL_MAIN_HANDLED
#include "SDL.h"
#import "SRArcadeControls.h"
#import "SRInputBridge.h"
#import "SRLauncherViewController.h"
#import "SRToolsOverlay.h"
#import <AVFoundation/AVFoundation.h>
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

extern int SRGameMain(int argc, char **argv, char **envp);
extern char **environ;

@interface SRiPadOverlayCoordinator : NSObject
@property (nonatomic, strong, nullable) SRToolsOverlayView *toolsOverlay;
@property (nonatomic, strong, nullable) SRArcadeControlsView *arcadeOverlay;
@property (nonatomic, weak, nullable) UIWindow *attachedWindow;
@property (nonatomic, assign) int pendingArcadeControls;
@property (nonatomic, assign) BOOL pendingToolsHidden;
+ (instancetype)shared;
- (void)startObserving;
- (void)stopObserving;
- (void)applyArcadeControls:(int)value;
- (void)applyToolsHidden:(BOOL)hidden;
@end

@implementation SRiPadOverlayCoordinator

+ (instancetype)shared {
    static SRiPadOverlayCoordinator *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SRiPadOverlayCoordinator alloc] init];
    });
    return instance;
}

- (void)startObserving {
    NSNotificationCenter *nc = NSNotificationCenter.defaultCenter;
    [nc addObserver:self
           selector:@selector(windowDidBecomeKey:)
               name:UIWindowDidBecomeKeyNotification
             object:nil];
    [nc addObserver:self
           selector:@selector(applicationWillResignActive:)
               name:UIApplicationWillResignActiveNotification
             object:nil];
    [nc addObserver:self
           selector:@selector(applicationDidEnterBackground:)
               name:UIApplicationDidEnterBackgroundNotification
             object:nil];
    [self attachToCurrentWindow];
}

- (void)stopObserving {
    [NSNotificationCenter.defaultCenter removeObserver:self];
    [self.toolsOverlay removeFromSuperview];
    [self.arcadeOverlay removeFromSuperview];
    self.toolsOverlay = nil;
    self.arcadeOverlay = nil;
    self.attachedWindow = nil;
}

- (UIWindow *)findGameWindow {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) {
            continue;
        }
        UIWindowScene *ws = (UIWindowScene *)scene;
        for (UIWindow *w in ws.windows) {
            if (!w.hidden && w.windowLevel < UIWindowLevelAlert) {
                return w;
            }
        }
    }
    return nil;
}

- (void)attachToWindow:(UIWindow *)window {
    if (!window || window.windowLevel >= UIWindowLevelAlert) {
        return;
    }
    if (self.attachedWindow == window && self.toolsOverlay.superview == window) {
        [window bringSubviewToFront:self.arcadeOverlay];
        [window bringSubviewToFront:self.toolsOverlay];
        return;
    }
    self.attachedWindow = window;
    if (!self.arcadeOverlay) {
        self.arcadeOverlay = [[SRArcadeControlsView alloc] initWithFrame:window.bounds];
        [self.arcadeOverlay setControls:self.pendingArcadeControls];
    } else {
        self.arcadeOverlay.frame = window.bounds;
    }
    if (!self.toolsOverlay) {
        self.toolsOverlay = [[SRToolsOverlayView alloc] initWithFrame:window.bounds];
        [self.toolsOverlay setToolsHidden:self.pendingToolsHidden];
    } else {
        self.toolsOverlay.frame = window.bounds;
    }
    [window addSubview:self.arcadeOverlay];
    [window addSubview:self.toolsOverlay];
    [window bringSubviewToFront:self.arcadeOverlay];
    [window bringSubviewToFront:self.toolsOverlay];
}

- (void)attachToCurrentWindow {
    UIWindow *w = [self findGameWindow];
    if (w) {
        [self attachToWindow:w];
    }
}

- (void)windowDidBecomeKey:(NSNotification *)note {
    UIWindow *window = note.object;
    if ([window isKindOfClass:[UIWindow class]]) {
        [self attachToWindow:window];
    }
}

- (void)applicationWillResignActive:(NSNotification *)note {
    [self.arcadeOverlay cancelInput];
    [self.toolsOverlay releaseControls];
}

- (void)applicationDidEnterBackground:(NSNotification *)note {
    [self.arcadeOverlay cancelInput];
    [self.toolsOverlay releaseControls];
}

- (void)applyArcadeControls:(int)value {
    self.pendingArcadeControls = value;
    [self attachToCurrentWindow];
    [self.arcadeOverlay setControls:value];
}

- (void)applyToolsHidden:(BOOL)hidden {
    self.pendingToolsHidden = hidden;
    [self attachToCurrentWindow];
    [self.toolsOverlay setToolsHidden:hidden];
}

@end

static void SRControlsHintCallback(void *userdata, const char *name, const char *oldValue,
                                   const char *newValue) {
    (void)userdata;
    (void)oldValue;
    int val = newValue ? atoi(newValue) : 0;
    BOOL isHideTools = (strcmp(name, "SRHD_HIDE_TOOLS") == 0);
    dispatch_async(dispatch_get_main_queue(), ^{
        SRiPadOverlayCoordinator *coord = [SRiPadOverlayCoordinator shared];
        if (isHideTools) {
            [coord applyToolsHidden:(val != 0)];
        } else {
            [coord applyArcadeControls:val];
        }
    });
}

static void SRConfigureAudioSession(void) {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    // Playback ensures game audio works reliably on iPad even with Silent Mode enabled.
    [session setCategory:AVAudioSessionCategoryPlayback error:nil];
    [session setActive:YES error:nil];
}

static int RunGame(int argc, char **argv) {
    @autoreleasepool {
        NSFileManager *files = NSFileManager.defaultManager;
        NSString *documents =
            NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES)
                .firstObject;
        NSString *game = [documents stringByAppendingPathComponent:@"Game"];
        NSString *profile = [NSHomeDirectory()
            stringByAppendingPathComponent:@"Library/Application Support/SpaceRangersHD"];

        // Establish the sandbox paths before FPC initializes any game units.
        if (![files createDirectoryAtPath:game
                withIntermediateDirectories:YES
                                 attributes:nil
                                      error:nil] ||
            ![files createDirectoryAtPath:profile
                withIntermediateDirectories:YES
                                 attributes:nil
                                      error:nil]) {
            SDL_ShowSimpleMessageBox(SDL_MESSAGEBOX_ERROR, "Space Rangers HD",
                                     "Cannot prepare the game or save folder.", NULL);
            return 1;
        }

        // If game files are missing, present the native iPad folder picker & setup screen.
        if (!SRRunSetupLauncherIfNeeded(game, profile)) {
            return 0;
        }

        if (chdir(game.fileSystemRepresentation) != 0) {
            SDL_ShowSimpleMessageBox(SDL_MESSAGEBOX_ERROR, "Space Rangers HD",
                                     "Cannot open the game folder.", NULL);
            return 1;
        }

        if (!freopen(
                [[profile stringByAppendingPathComponent:@"launcher.log"] fileSystemRepresentation],
                "a", stderr)) {
            SDL_ShowSimpleMessageBox(SDL_MESSAGEBOX_ERROR, "Space Rangers HD",
                                     "Cannot open the startup log. Check available storage.", NULL);
            return 1;
        }

        // Keep iPad screen awake during gameplay and defer bottom swipe gestures.
        UIApplication.sharedApplication.idleTimerDisabled = YES;
        SRConfigureAudioSession();
        SDL_SetHint(SDL_HINT_IOS_HIDE_HOME_INDICATOR, "2");

        char density[32];
        snprintf(density, sizeof(density), "%.4g", UIScreen.mainScreen.scale);
        SDL_SetHint("SRHD_UI_DENSITY", density);
        char slop[32];
        snprintf(slop, sizeof(slop), "%d", (int)(8 * UIScreen.mainScreen.scale));
        SDL_SetHint("SRHD_TOUCH_SLOP", slop);

        [[SRiPadOverlayCoordinator shared] startObserving];
        SDL_AddHintCallback("SRHD_ARCADE_CONTROLS", SRControlsHintCallback, NULL);
        SDL_AddHintCallback("SRHD_HIDE_TOOLS", SRControlsHintCallback, NULL);

        // Pass selected language if user picked one in the setup launcher.
        NSString *savedLang = [[NSUserDefaults standardUserDefaults] stringForKey:@"SRHDLanguage"];
        int finalArgc = argc;
        char **finalArgv = argv;
        char **ownedArgv = NULL;
        if (savedLang.length > 0) {
            ownedArgv = (char **)calloc((size_t)argc + 3, sizeof(char *));
            if (ownedArgv) {
                for (int i = 0; i < argc; i++) {
                    ownedArgv[i] = argv[i];
                }
                ownedArgv[argc] = (char *)"--language";
                ownedArgv[argc + 1] = strdup(savedLang.UTF8String);
                finalArgc = argc + 2;
                finalArgv = ownedArgv;
            }
        }

        int result = SRGameMain(finalArgc, finalArgv, environ);

        SDL_DelHintCallback("SRHD_HIDE_TOOLS", SRControlsHintCallback, NULL);
        SDL_DelHintCallback("SRHD_ARCADE_CONTROLS", SRControlsHintCallback, NULL);
        [[SRiPadOverlayCoordinator shared] stopObserving];
        UIApplication.sharedApplication.idleTimerDisabled = NO;

        if (ownedArgv) {
            free(ownedArgv[argc + 1]);
            free(ownedArgv);
        }
        return result;
    }
}

int main(int argc, char **argv) { return SDL_UIKitRunApp(argc, argv, RunGame); }
