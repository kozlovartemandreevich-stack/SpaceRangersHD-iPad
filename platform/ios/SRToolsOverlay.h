#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Collapsible touch toolbar in the top-left corner matching MobileControlsInset.
@interface SRToolsOverlayView : UIView

- (void)setToolsHidden:(BOOL)hidden;
- (void)releaseControls;

@end

NS_ASSUME_NONNULL_END
