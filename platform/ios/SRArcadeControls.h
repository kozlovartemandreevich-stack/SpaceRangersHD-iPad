#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// On-screen analog stick and weapon fire buttons for black-hole arcade battles.
@interface SRArcadeControlsView : UIView

- (void)setControls:(int)value;
- (void)cancelInput;

@end

NS_ASSUME_NONNULL_END
