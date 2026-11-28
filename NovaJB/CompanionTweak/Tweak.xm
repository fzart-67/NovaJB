#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

static NSString *const kPrefsPath = @"/var/jb/var/mobile/Library/Preferences/com.example.novajb.tweaks.plist";
static CFStringRef const kNotifyName = CFSTR("com.example.novajb.prefs.changed");

static NSDictionary *gPrefs = nil;

static BOOL prefBool(NSString *key, BOOL fallback) {
    id val = gPrefs[key];
    return val ? [val boolValue] : fallback;
}

static NSString *prefString(NSString *key, NSString *fallback) {
    id val = gPrefs[key];
    return [val isKindOfClass:[NSString class]] ? val : fallback;
}

static NSInteger prefInt(NSString *key, NSInteger fallback) {
    id val = gPrefs[key];
    return val ? [val integerValue] : fallback;
}

// MARK: - Пассивное окно-оверлей Dynamic Island для iPhone X

@interface NovaIslandWindow : UIWindow
@property (nonatomic, strong) UIView *pillView;
@property (nonatomic, strong) UILabel *timerLabel;
@property (nonatomic, strong) UIButton *toggleBtn;
@property (nonatomic, strong) NSTimer *countdownTimer;
@property (nonatomic, assign) BOOL expanded;
@property (nonatomic, assign) BOOL running;
@property (nonatomic, assign) NSInteger remainingSeconds;
- (void)applyPreferences;
@end

@implementation NovaIslandWindow

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.windowLevel = UIWindowLevelStatusBar + 2.0;
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = YES;
        self.rootViewController = [UIViewController new];
        self.rootViewController.view.backgroundColor = [UIColor clearColor];

        self.remainingSeconds = prefInt(@"islandDefaultTimerSeconds", 300);
        self.running = YES;

        self.pillView = [[UIView alloc] initWithFrame:CGRectZero];
        self.pillView.backgroundColor = [UIColor blackColor];
        self.pillView.layer.masksToBounds = YES;
        self.pillView.layer.borderWidth = 1.0;
        [self.rootViewController.view addSubview:self.pillView];

        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap)];
        [self.pillView addGestureRecognizer:tap];

        self.timerLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.timerLabel.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightSemibold];
        self.timerLabel.textColor = [UIColor colorWithRed:0.0 green:0.90 blue:1.0 alpha:1.0];
        [self.pillView addSubview:self.timerLabel];

        self.toggleBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        [self.toggleBtn setTitle:@"⏯" forState:UIControlStateNormal];
        [self.toggleBtn addTarget:self action:@selector(toggleTimer) forControlEvents:UIControlEventTouchUpInside];
        self.toggleBtn.hidden = YES;
        [self.pillView addSubview:self.toggleBtn];

        self.countdownTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                               target:self
                                                             selector:@selector(tick)
                                                             userInfo:nil
                                                              repeats:YES];
        [self applyPreferences];
    }
    return self;
}

// Пропускаем касания вне капсулы острова к обычным приложениям
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    CGPoint pt = [self convertPoint:point toView:self.pillView];
    if ([self.pillView pointInside:pt withEvent:event]) {
        return [super hitTest:point withEvent:event];
    }
    return nil;
}

- (void)tick {
    if (!self.running || self.hidden) return;
    if (self.remainingSeconds > 0) self.remainingSeconds -= 1;
    else self.remainingSeconds = prefInt(@"islandDefaultTimerSeconds", 300);
    [self updateTimerText];
}

- (void)updateTimerText {
    NSInteger m = self.remainingSeconds / 60;
    NSInteger s = self.remainingSeconds % 60;
    self.timerLabel.text = [NSString stringWithFormat:@"⏱ %02ld:%02ld", (long)m, (long)s];
}

- (void)toggleTimer {
    self.running = !self.running;
}

- (void)handleTap {
    self.expanded = !self.expanded;
    if (prefBool(@"islandHapticFeedback", YES)) {
        UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
        [gen impactOccurred];
    }
    [self layoutIslandAnimated:YES];
}

- (void)applyPreferences {
    BOOL enabled = prefBool(@"islandEnabled", YES);
    self.hidden = !enabled;
    BOOL glow = prefBool(@"islandShowGlowBorder", YES);
    self.pillView.layer.borderColor = glow
        ? [UIColor colorWithRed:0.0 green:0.90 blue:1.0 alpha:0.60].CGColor
        : [UIColor colorWithWhite:1.0 alpha:0.12].CGColor;
    [self updateTimerText];
    [self layoutIslandAnimated:NO];
}

- (void)layoutIslandAnimated:(BOOL)animated {
    CGFloat screenW = UIScreen.mainScreen.bounds.size.width;
    BOOL preserveStatusBar = prefBool(@"islandPreserveStatusBar", YES);
    BOOL isLeft = [prefString(@"islandTimerSide", @"right") isEqualToString:@"left"];

    // На iPhone X (375pt) стоковая чёлка занимает ~209pt по центру, высота ~30pt.
    // При preserveStatusBar=YES компактная полоска обтекает НИЖНИЙ край чёлки (y = 26..48),
    // а при раскрытии уходит вниз (y = 36), не закрывая часы слева и батарею справа!
    CGRect targetFrame;
    CGFloat radius;

    if (self.expanded) {
        CGFloat w = 310.0;
        CGFloat h = 92.0;
        CGFloat y = preserveStatusBar ? 38.0 : 8.0;
        targetFrame = CGRectMake((screenW - w) / 2.0, y, w, h);
        radius = 28.0;
    } else {
        CGFloat w = 176.0;
        CGFloat h = 22.0;
        CGFloat y = 26.0; // прямо под нижним краем чёлки — статус-бар по бокам полностью чистый
        targetFrame = CGRectMake((screenW - w) / 2.0, y, w, h);
        radius = 12.0;
    }

    void (^changes)(void) = ^{
        self.pillView.frame = targetFrame;
        self.pillView.layer.cornerRadius = radius;
        self.toggleBtn.hidden = !self.expanded;
        if (self.expanded) {
            self.timerLabel.font = [UIFont monospacedDigitSystemFontOfSize:24 weight:UIFontWeightBold];
            self.timerLabel.frame = CGRectMake(20, 28, 170, 36);
            self.toggleBtn.frame = CGRectMake(targetFrame.size.width - 64, 26, 44, 40);
        } else {
            self.timerLabel.font = [UIFont monospacedDigitSystemFontOfSize:11 weight:UIFontWeightSemibold];
            self.timerLabel.textAlignment = isLeft ? NSTextAlignmentLeft : NSTextAlignmentRight;
            self.timerLabel.frame = CGRectMake(12, 1, targetFrame.size.width - 24, 20);
        }
    };

    if (animated) {
        [UIView animateWithDuration:0.38
                              delay:0
             usingSpringWithDamping:0.78
              initialSpringVelocity:0.6
                            options:UIViewAnimationOptionAllowUserInteraction
                         animations:changes
                         completion:nil];
    } else {
        changes();
    }
}

@end

static NovaIslandWindow *gIslandWindow = nil;

static void reloadPrefs(void) {
    gPrefs = [NSDictionary dictionaryWithContentsOfFile:kPrefsPath] ?: @{};
    dispatch_async(dispatch_get_main_queue(), ^{
        [gIslandWindow applyPreferences];
    });
}

static void prefsChangedCallback(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    reloadPrefs();
}

// MARK: - Примеры базовых хуков SpringBoard для встроенных твиков

%hook SpringBoard
- (void)applicationDidFinishLaunching:(id)application {
    %orig;
    if (!gIslandWindow) {
        gIslandWindow = [[NovaIslandWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
        [gIslandWindow setHidden:!prefBool(@"islandEnabled", YES)];
    }
}
%end

// Твик №5: Скрыть Home Bar
%hook SBHomeGrabberView
- (void)setHidden:(BOOL)hidden {
    if (prefBool(@"tweak.hideHomeBar", YES)) {
        %orig(YES);
        return;
    }
    %orig;
}
%end

// Твик №8: Прозрачный док
%hook SBDockView
- (void)layoutSubviews {
    %orig;
    if (prefBool(@"tweak.transparentDock", YES)) {
        UIView *bg = [self valueForKey:@"_backgroundView"];
        bg.alpha = 0.0;
    }
}
%end

// Твик №9: Скрыть кнопки фонарика и камеры на экране блокировки
%hook CSQuickActionsView
- (void)layoutSubviews {
    %orig;
    self.hidden = prefBool(@"tweak.hideLockQuickActions", NO);
}
%end

%ctor {
    reloadPrefs();
    CFNotificationCenterAddObserver(
        CFNotificationCenterGetDarwinNotifyCenter(),
        NULL,
        prefsChangedCallback,
        kNotifyName,
        NULL,
        CFNotificationSuspensionBehaviorDeliverImmediately
    );
}
