#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Checks whether a directory contains a valid Space Rangers HD installation.
BOOL SRHasValidGameFiles(NSString *gameDir);

/// Runs a native iPad/iOS setup screen until valid game files are present in `gameDir`.
/// Returns YES when the user is ready to launch the game.
BOOL SRRunSetupLauncherIfNeeded(NSString *gameDir, NSString *profileDir);

NS_ASSUME_NONNULL_END
