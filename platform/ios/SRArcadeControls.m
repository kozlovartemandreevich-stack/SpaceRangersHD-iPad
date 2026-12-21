#import "SRArcadeControls.h"
#import "SRInputBridge.h"
#import <math.h>

@interface SRArcadeControlItem : UIView
@property (nonatomic, assign) int fireGroup; // -1 = stick, 0/1 = fire group
@property (nonatomic, assign) CGFloat radius;
@property (nonatomic, assign) CGFloat unit;
@property (nonatomic, assign) CGFloat axisX;
@property (nonatomic, assign) CGFloat axisY;
@property (nonatomic, assign) BOOL pressed;
@property (nonatomic, assign) BOOL showGroupLabel;
@property (nonatomic, strong, nullable) UITouch *activeTouch;
@property (nonatomic, copy, nullable) void (^onChange)(void);
- (void)releaseControl;
@end

@implementation SRArcadeControlItem

- (instancetype)initWithFireGroup:(int)fireGroup {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _fireGroup = fireGroup;
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.multipleTouchEnabled = YES;
        self.exclusiveTouch = NO;
        self.hidden = YES;
    }
    return self;
}

- (void)releaseControl {
    self.activeTouch = nil;
    self.pressed = NO;
    if (self.fireGroup < 0) {
        self.axisX = 0;
        self.axisY = 0;
    }
    [self setNeedsDisplay];
}

- (BOOL)isPoint:(CGPoint)point insideExtent:(CGFloat)extent {
    CGFloat dx = point.x - CGRectGetMidX(self.bounds);
    CGFloat dy = point.y - CGRectGetMidY(self.bounds);
    return (dx * dx + dy * dy) <= (extent * extent);
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.hidden) {
        return NO;
    }
    return [self isPoint:point insideExtent:self.radius * 1.15];
}

- (void)updateForPoint:(CGPoint)point {
    if (self.fireGroup < 0) {
        self.axisX = 0;
        self.axisY = 0;
        if (self.radius > 0) {
            CGFloat x = (point.x - CGRectGetMidX(self.bounds)) / (self.radius * 0.6);
            CGFloat y = (CGRectGetMidY(self.bounds) - point.y) / (self.radius * 0.6);
            CGFloat length = hypot(x, y);
            if (length > 0.18) {
                CGFloat magnitude = fmin(1.0, (length - 0.18) / 0.82);
                self.axisX = (x / length) * magnitude;
                self.axisY = (y / length) * magnitude;
            }
        }
        self.pressed = YES;
    } else {
        self.pressed = [self isPoint:point insideExtent:self.radius * 1.25];
    }
    [self setNeedsDisplay];
    if (self.onChange) {
        self.onChange();
    }
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (self.activeTouch != nil) {
        return;
    }
    for (UITouch *touch in touches) {
        CGPoint p = [touch locationInView:self];
        if ([self isPoint:p insideExtent:self.radius * 1.15]) {
            self.activeTouch = touch;
            [self updateForPoint:p];
            break;
        }
    }
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (self.activeTouch && [touches containsObject:self.activeTouch]) {
        CGPoint p = [self.activeTouch locationInView:self];
        [self updateForPoint:p];
    }
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (self.activeTouch && [touches containsObject:self.activeTouch]) {
        [self releaseControl];
        if (self.onChange) {
            self.onChange();
        }
    }
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (self.activeTouch && [touches containsObject:self.activeTouch]) {
        [self releaseControl];
        if (self.onChange) {
            self.onChange();
        }
    }
}

- (void)drawCircleInContext:(CGContextRef)ctx center:(CGPoint)c radius:(CGFloat)r {
    CGRect rect = CGRectMake(c.x - r, c.y - r, r * 2.0, r * 2.0);
    if (self.pressed) {
        CGContextSetRGBFillColor(ctx, 0.278, 0.439, 0.553, 0.75);
        CGContextSetRGBStrokeColor(ctx, 0.835, 0.925, 1.0, 1.0);
    } else {
        CGContextSetRGBFillColor(ctx, 0.125, 0.173, 0.220, 0.50);
        CGContextSetRGBStrokeColor(ctx, 0.616, 0.776, 0.867, 0.69);
    }
    CGContextFillEllipseInRect(ctx, rect);
    CGContextStrokeEllipseInRect(ctx, rect);
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx || self.radius <= 0) {
        return;
    }
    CGPoint c = CGPointMake(CGRectGetMidX(self.bounds), CGRectGetMidY(self.bounds));
    CGFloat r = self.radius;
    CGFloat u = MAX(self.unit, 1.0);
    CGContextSetLineWidth(ctx, 2.0 * u);

    [self drawCircleInContext:ctx center:c radius:r];

    if (self.fireGroup < 0) {
        CGContextSetRGBStrokeColor(ctx, 0.616, 0.776, 0.867, 0.44);
        CGContextMoveToPoint(ctx, c.x - r * 0.65, c.y);
        CGContextAddLineToPoint(ctx, c.x + r * 0.65, c.y);
        CGContextMoveToPoint(ctx, c.x, c.y - r * 0.65);
        CGContextAddLineToPoint(ctx, c.x, c.y + r * 0.65);
        CGContextStrokePath(ctx);

        CGPoint knob = CGPointMake(c.x + self.axisX * r * 0.6, c.y - self.axisY * r * 0.6);
        [self drawCircleInContext:ctx center:knob radius:r * 0.36];
    } else {
        CGContextSetRGBStrokeColor(ctx, 0.925, 0.965, 1.0, 1.0);
        CGFloat inner = r * 0.34;
        CGContextStrokeEllipseInRect(
            ctx, CGRectMake(c.x - inner, c.y - inner, inner * 2.0, inner * 2.0));
        CGContextMoveToPoint(ctx, c.x - r * 0.6, c.y);
        CGContextAddLineToPoint(ctx, c.x - r * 0.18, c.y);
        CGContextMoveToPoint(ctx, c.x + r * 0.18, c.y);
        CGContextAddLineToPoint(ctx, c.x + r * 0.6, c.y);
        CGContextMoveToPoint(ctx, c.x, c.y - r * 0.6);
        CGContextAddLineToPoint(ctx, c.x, c.y - r * 0.18);
        CGContextMoveToPoint(ctx, c.x, c.y + r * 0.18);
        CGContextAddLineToPoint(ctx, c.x, c.y + r * 0.6);
        CGContextStrokePath(ctx);

        if (self.showGroupLabel) {
            NSString *label = self.fireGroup == 0 ? @"1" : @"2";
            NSDictionary *attrs = @{
                NSFontAttributeName : [UIFont boldSystemFontOfSize:14.0 * u],
                NSForegroundColorAttributeName : [UIColor colorWithRed:0.925
                                                                 green:0.965
                                                                  blue:1.0
                                                                 alpha:1.0],
            };
            CGSize sz = [label sizeWithAttributes:attrs];
            [label drawAtPoint:CGPointMake(c.x + r * 0.55 - sz.width * 0.5,
                                           c.y + r * 0.65 - sz.height * 0.75)
                withAttributes:attrs];
        }
    }
}

@end

@implementation SRArcadeControlsView {
    SRArcadeControlItem *_stick;
    SRArcadeControlItem *_fire[2];
    int _controls;
    int _lastControls;
    int _lastAxes;
    int _lastButtons;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _lastControls = -1;
        self.backgroundColor = UIColor.clearColor;
        self.opaque = NO;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.multipleTouchEnabled = YES;

        __weak typeof(self) weakSelf = self;
        _stick = [[SRArcadeControlItem alloc] initWithFireGroup:-1];
        _stick.onChange = ^{
            [weakSelf sendInput];
        };
        [self addSubview:_stick];

        for (int i = 0; i < 2; i++) {
            _fire[i] = [[SRArcadeControlItem alloc] initWithFireGroup:i];
            _fire[i].onChange = ^{
                [weakSelf sendInput];
            };
            [self addSubview:_fire[i]];
        }
    }
    return self;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *hit = [super hitTest:point withEvent:event];
    // Pass touches outside the stick/buttons through to the SDL game view.
    return (hit == self) ? nil : hit;
}

- (void)setControls:(int)value {
    if (_controls == value) {
        return;
    }
    _controls = value;
    [self cancelInput];
    BOOL visible = (value & 1) != 0;
    BOOL bothGroups = (value & 6) == 6;
    _stick.hidden = !visible;
    for (int i = 0; i < 2; i++) {
        _fire[i].hidden = !(visible && ((value & (2 << i)) != 0));
        _fire[i].showGroupLabel = bothGroups;
        [_fire[i] setNeedsDisplay];
    }
    [self setNeedsLayout];
}

- (void)cancelInput {
    [_stick releaseControl];
    for (int i = 0; i < 2; i++) {
        [_fire[i] releaseControl];
    }
    [self sendInput];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.bounds);
    CGFloat height = CGRectGetHeight(self.bounds);
    if (width <= 0 || height <= 0) {
        return;
    }
    UIEdgeInsets safe = self.safeAreaInsets;
    CGFloat usableW = width - safe.left - safe.right;
    CGFloat usableH = height - safe.top - safe.bottom;
    // On iPad, points are 1:1 logical units; scale gently so controls feel great on 10"-13" screens.
    CGFloat maxScale = (UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad) ? 1.25 : 1.0;
    CGFloat unit = fmin(maxScale, fmin(usableH / 400.0, usableW / 360.0));
    CGFloat stickRadius = 82.0 * unit;
    CGFloat buttonRadius = 38.0 * unit;

    CGFloat margin = 16.0 * unit;
    [self placeItem:_stick
                  x:safe.left + margin + stickRadius
                  y:height - safe.bottom - margin - stickRadius
             radius:stickRadius
               unit:unit];

    CGFloat rightX = width - safe.right - margin - buttonRadius;
    CGFloat bottomY = height - safe.bottom - margin - buttonRadius;
    CGFloat offset0 = ((_controls & 6) == 6) ? (88.0 * unit) : 0.0;
    [self placeItem:_fire[0] x:(rightX - offset0) y:bottomY radius:buttonRadius unit:unit];
    [self placeItem:_fire[1] x:rightX y:bottomY radius:buttonRadius unit:unit];
}

- (void)placeItem:(SRArcadeControlItem *)item
                x:(CGFloat)x
                y:(CGFloat)y
           radius:(CGFloat)radius
             unit:(CGFloat)unit {
    CGFloat size = ceil(2.0 * (radius + unit * 2.0));
    item.radius = radius;
    item.unit = unit;
    item.frame = CGRectMake(round(x - size * 0.5), round(y - size * 0.5), size, size);
    [item setNeedsDisplay];
}

- (void)sendInput {
    int ax = (int)llround(_stick.axisX * 100.0);
    int ay = (int)llround(_stick.axisY * 100.0);
    int axes = (ax & 0xffff) | ((ay & 0xffff) << 16);
    int buttons = 0;
    for (int i = 0; i < 2; i++) {
        if (_fire[i].pressed) {
            buttons |= (1 << i);
        }
    }
    if (_controls != _lastControls || axes != _lastAxes || buttons != _lastButtons) {
        SRPostArcadeInput(_controls, axes, buttons);
        _lastControls = _controls;
        _lastAxes = axes;
        _lastButtons = buttons;
    }
}

@end
