#import "SRToolsOverlay.h"
#import "SRInputBridge.h"

@interface SRKeyButton : UIButton
@property (nonatomic, assign) SDL_Scancode scancode;
@property (nonatomic, assign) SDL_Keycode keycode;
@property (nonatomic, assign) BOOL isHeld;
@end

@implementation SRKeyButton
@end

@implementation SRToolsOverlayView {
    UIButton *_toggleButton;
    UIScrollView *_panelScroll;
    UIStackView *_panelStack;
    UIButton *_rightButton;
    UIButton *_hoverButton;
    NSMutableArray<SRKeyButton *> *_keyButtons;
    BOOL _rightMode;
    BOOL _hoverMode;
    BOOL _expanded;
    BOOL _toolsHidden;
    BOOL _russian;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _russian = SRIsRussianPreferred();
        _keyButtons = [NSMutableArray array];
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [self buildUI];
    }
    return self;
}

- (NSString *)trRu:(NSString *)ru en:(NSString *)en {
    return _russian ? ru : en;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    // Never block touches outside the toggle button or expanded toolbar.
    return (hit == self) ? nil : hit;
}

- (void)buildUI {
    _toggleButton = [UIButton buttonWithType:UIButtonTypeSystem];
    _toggleButton.backgroundColor = [UIColor colorWithRed:0.094 green:0.125 blue:0.165 alpha:0.65];
    _toggleButton.tintColor = [UIColor colorWithRed:0.84 green:0.93 blue:1.0 alpha:1.0];
    _toggleButton.layer.cornerRadius = 8.0;
    _toggleButton.layer.borderWidth = 1.0;
    _toggleButton.layer.borderColor = [UIColor colorWithRed:0.62 green:0.78 blue:0.87 alpha:0.55].CGColor;
    if (@available(iOS 15.0, *)) {
        UIImageSymbolConfiguration *cfg =
            [UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:UIImageSymbolWeightMedium];
        UIImage *img = [UIImage systemImageNamed:@"gamecontroller.fill" withConfiguration:cfg];
        if (img) {
            [_toggleButton setImage:img forState:UIControlStateNormal];
        } else {
            [_toggleButton setTitle:@"☰" forState:UIControlStateNormal];
        }
    } else {
        [_toggleButton setTitle:@"☰" forState:UIControlStateNormal];
    }
    _toggleButton.accessibilityLabel = [self trRu:@"Управление" en:@"Controls"];
    [_toggleButton addTarget:self
                      action:@selector(toggleExpanded)
            forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:_toggleButton];

    _panelScroll = [[UIScrollView alloc] initWithFrame:CGRectZero];
    _panelScroll.backgroundColor = [UIColor colorWithRed:0.094 green:0.125 blue:0.165 alpha:0.92];
    _panelScroll.layer.cornerRadius = 10.0;
    _panelScroll.layer.borderWidth = 1.0;
    _panelScroll.layer.borderColor = [UIColor colorWithRed:0.62 green:0.78 blue:0.87 alpha:0.45].CGColor;
    _panelScroll.hidden = YES;
    _panelScroll.alwaysBounceVertical = NO;
    [self addSubview:_panelScroll];

    _panelStack = [[UIStackView alloc] initWithFrame:CGRectZero];
    _panelStack.axis = UILayoutConstraintAxisVertical;
    _panelStack.spacing = 6.0;
    _panelStack.alignment = UIStackViewAlignmentFill;
    _panelStack.layoutMargins = UIEdgeInsetsMake(8.0, 8.0, 8.0, 8.0);
    _panelStack.layoutMarginsRelativeArrangement = YES;
    [_panelScroll addSubview:_panelStack];

    // Row 1: Right click + Keyboard
    UIStackView *row = [self makeRow];
    _rightButton = [self makeActionButton:[self trRu:@"ПКМ" en:@"Right click"]
                                   action:@selector(toggleRightClick)];
    [row addArrangedSubview:_rightButton];
    [row addArrangedSubview:[self makeActionButton:[self trRu:@"Клавиатура" en:@"Keyboard"]
                                            action:@selector(toggleKeyboard)]];

    // Row 2: Hover / Inspect
    row = [self makeRow];
    _hoverButton = [self makeActionButton:[self trRu:@"Осмотр" en:@"Hover"]
                                   action:@selector(toggleHover)];
    [row addArrangedSubview:_hoverButton];

    // Row 3: Esc, Enter, Space
    row = [self makeRow];
    [row addArrangedSubview:[self makeKeyButton:@"Esc"
                                       scancode:SDL_SCANCODE_ESCAPE
                                        keycode:SDLK_ESCAPE]];
    [row addArrangedSubview:[self makeKeyButton:@"Enter"
                                       scancode:SDL_SCANCODE_RETURN
                                        keycode:SDLK_RETURN]];
    [row addArrangedSubview:[self makeKeyButton:[self trRu:@"Пробел" en:@"Space"]
                                       scancode:SDL_SCANCODE_SPACE
                                        keycode:SDLK_SPACE]];

    // Row 4: Quick Save (F2) / Quick Load (F3)
    row = [self makeRow];
    [row addArrangedSubview:[self makeKeyButton:[self trRu:@"Сохр. (F2)" en:@"Save (F2)"]
                                       scancode:SDL_SCANCODE_F2
                                        keycode:SDLK_F2]];
    [row addArrangedSubview:[self makeKeyButton:[self trRu:@"Загр. (F3)" en:@"Load (F3)"]
                                       scancode:SDL_SCANCODE_F3
                                        keycode:SDLK_F3]];

    // Row 5: Scroll Up / Down
    row = [self makeRow];
    [row addArrangedSubview:[self makeActionButton:[self trRu:@"Скролл ↑" en:@"Scroll ↑"]
                                            action:@selector(scrollUp)]];
    [row addArrangedSubview:[self makeActionButton:[self trRu:@"Скролл ↓" en:@"Scroll ↓"]
                                            action:@selector(scrollDown)]];

    // Row 6: Arrow keys
    row = [self makeRow];
    [row addArrangedSubview:[self makeKeyButton:@"←"
                                       scancode:SDL_SCANCODE_LEFT
                                        keycode:SDLK_LEFT]];
    [row addArrangedSubview:[self makeKeyButton:@"↑"
                                       scancode:SDL_SCANCODE_UP
                                        keycode:SDLK_UP]];
    [row addArrangedSubview:[self makeKeyButton:@"↓"
                                       scancode:SDL_SCANCODE_DOWN
                                        keycode:SDLK_DOWN]];
    [row addArrangedSubview:[self makeKeyButton:@"→"
                                       scancode:SDL_SCANCODE_RIGHT
                                        keycode:SDLK_RIGHT]];

    // Row 7: Z / X
    row = [self makeRow];
    [row addArrangedSubview:[self makeKeyButton:@"Z"
                                       scancode:SDL_SCANCODE_Z
                                        keycode:SDLK_z]];
    [row addArrangedSubview:[self makeKeyButton:@"X"
                                       scancode:SDL_SCANCODE_X
                                        keycode:SDLK_x]];
}

- (UIStackView *)makeRow {
    UIStackView *row = [[UIStackView alloc] initWithFrame:CGRectZero];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 6.0;
    row.distribution = UIStackViewDistributionFillEqually;
    [_panelStack addArrangedSubview:row];
    return row;
}

- (void)styleButton:(UIButton *)button active:(BOOL)active {
    button.layer.cornerRadius = 6.0;
    button.layer.borderWidth = 1.0;
    button.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    button.contentEdgeInsets = UIEdgeInsetsMake(7.0, 10.0, 7.0, 10.0);
    if (active) {
        button.backgroundColor = [UIColor colorWithRed:0.24 green:0.46 blue:0.65 alpha:0.95];
        button.layer.borderColor = [UIColor colorWithRed:0.78 green:0.92 blue:1.0 alpha:0.95].CGColor;
        [button setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    } else {
        button.backgroundColor = [UIColor colorWithRed:0.15 green:0.21 blue:0.28 alpha:0.92];
        button.layer.borderColor = [UIColor colorWithRed:0.55 green:0.70 blue:0.80 alpha:0.45].CGColor;
        [button setTitleColor:[UIColor colorWithRed:0.90 green:0.95 blue:1.0 alpha:1.0]
                     forState:UIControlStateNormal];
    }
}

- (UIButton *)makeActionButton:(NSString *)title action:(SEL)action {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    [btn setTitle:title forState:UIControlStateNormal];
    [self styleButton:btn active:NO];
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (SRKeyButton *)makeKeyButton:(NSString *)title
                      scancode:(SDL_Scancode)scancode
                       keycode:(SDL_Keycode)keycode {
    SRKeyButton *btn = [SRKeyButton buttonWithType:UIButtonTypeCustom];
    btn.scancode = scancode;
    btn.keycode = keycode;
    [btn setTitle:title forState:UIControlStateNormal];
    [self styleButton:btn active:NO];
    [btn addTarget:self action:@selector(keyButtonDown:) forControlEvents:UIControlEventTouchDown];
    [btn addTarget:self
            action:@selector(keyButtonUp:)
  forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside |
                   UIControlEventTouchCancel];
    [_keyButtons addObject:btn];
    return btn;
}

- (void)toggleExpanded {
    SRPostCancelTouch();
    _expanded = !_expanded;
    _panelScroll.hidden = !_expanded || _toolsHidden;
    [self setNeedsLayout];
}

- (void)toggleRightClick {
    _rightMode = !_rightMode;
    SRPostInputMode((_rightMode ? 1 : 0) | (_hoverMode ? 2 : 0));
    [_rightButton setTitle:_rightMode ? [self trRu:@"ПКМ ✓" en:@"Right ✓"]
                                      : [self trRu:@"ПКМ" en:@"Right click"]
                  forState:UIControlStateNormal];
    [self styleButton:_rightButton active:_rightMode];
}

- (void)toggleHover {
    _hoverMode = !_hoverMode;
    SRPostInputMode((_rightMode ? 1 : 0) | (_hoverMode ? 2 : 0));
    [_hoverButton setTitle:_hoverMode ? [self trRu:@"Осмотр ✓" en:@"Hover ✓"]
                                      : [self trRu:@"Осмотр" en:@"Hover"]
                  forState:UIControlStateNormal];
    [self styleButton:_hoverButton active:_hoverMode];
}

- (void)toggleKeyboard {
    SRPostToggleKeyboard();
}

- (void)scrollUp {
    SRPostScroll(1);
}

- (void)scrollDown {
    SRPostScroll(-1);
}

- (void)keyButtonDown:(SRKeyButton *)sender {
    if (!sender.isHeld) {
        sender.isHeld = YES;
        [self styleButton:sender active:YES];
        SRPostKey(sender.scancode, sender.keycode, YES);
    }
}

- (void)keyButtonUp:(SRKeyButton *)sender {
    if (sender.isHeld) {
        sender.isHeld = NO;
        [self styleButton:sender active:NO];
        SRPostKey(sender.scancode, sender.keycode, NO);
    }
}

- (void)setToolsHidden:(BOOL)hidden {
    _toolsHidden = hidden;
    if (hidden) {
        [self releaseControls];
    }
    _toggleButton.hidden = hidden;
    _panelScroll.hidden = hidden || !_expanded;
}

- (void)releaseControls {
    SRPostCancelTouch();
    for (SRKeyButton *btn in _keyButtons) {
        if (btn.isHeld) {
            btn.isHeld = NO;
            [self styleButton:btn active:NO];
            SRPostKey(btn.scancode, btn.keycode, NO);
        }
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    UIEdgeInsets safe = self.safeAreaInsets;
    CGFloat x = MAX(safe.left, 4.0);
    CGFloat y = MAX(safe.top, 4.0);
    CGFloat toggleSize = 44.0;
    _toggleButton.frame = CGRectMake(x, y, toggleSize, toggleSize);

    CGFloat panelWidth = 236.0;
    CGSize fitting = [_panelStack systemLayoutSizeFittingSize:CGSizeMake(panelWidth, 0)
                                withHorizontalFittingPriority:UILayoutPriorityRequired
                                      verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    CGFloat contentHeight = MAX(fitting.height, 240.0);
    CGFloat maxHeight = MAX(80.0, CGRectGetHeight(self.bounds) - (y + toggleSize + 8.0) - safe.bottom - 8.0);
    CGFloat panelHeight = MIN(contentHeight, maxHeight);
    _panelScroll.frame = CGRectMake(x, y + toggleSize + 6.0, panelWidth, panelHeight);
    _panelStack.frame = CGRectMake(0, 0, panelWidth, contentHeight);
    _panelScroll.contentSize = CGSizeMake(panelWidth, contentHeight);
}

@end
