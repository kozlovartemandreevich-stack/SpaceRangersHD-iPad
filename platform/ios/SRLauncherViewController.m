#import "SRLauncherViewController.h"
#import "SRInputBridge.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

BOOL SRHasValidGameFiles(NSString *gameDir) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSArray<NSString *> *items = [fm contentsOfDirectoryAtPath:gameDir error:nil];
    if (items.count == 0) {
        return NO;
    }
    BOOL hasInstall = NO;
    BOOL hasData = NO;
    BOOL hasCfg = NO;
    for (NSString *name in items) {
        if ([name caseInsensitiveCompare:@"INSTALL.TXT"] == NSOrderedSame) {
            hasInstall = YES;
        } else if ([name caseInsensitiveCompare:@"DATA"] == NSOrderedSame) {
            hasData = YES;
        } else if ([name caseInsensitiveCompare:@"CFG"] == NSOrderedSame) {
            hasCfg = YES;
        }
    }
    return hasInstall || (hasData && hasCfg);
}

@interface SRLauncherViewController : UIViewController <UIDocumentPickerDelegate>
@property (nonatomic, copy) NSString *gameDir;
@property (nonatomic, copy) NSString *profileDir;
@property (nonatomic, copy) void (^onReady)(void);
@end

@implementation SRLauncherViewController {
    UILabel *_titleLabel;
    UILabel *_descLabel;
    UILabel *_statusLabel;
    UIProgressView *_progressView;
    UISegmentedControl *_langControl;
    UIButton *_importButton;
    UIButton *_checkButton;
    UIButton *_exportButton;
    BOOL _busy;
}

- (BOOL)isRussian {
    return _langControl ? (_langControl.selectedSegmentIndex == 0) : SRIsRussianPreferred();
}

- (NSString *)trRu:(NSString *)ru en:(NSString *)en {
    return [self isRussian] ? ru : en;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.055 green:0.075 blue:0.105 alpha:1.0];

    UIView *card = [[UIView alloc] initWithFrame:CGRectZero];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.backgroundColor = [UIColor colorWithRed:0.095 green:0.125 blue:0.170 alpha:1.0];
    card.layer.cornerRadius = 16.0;
    card.layer.borderWidth = 1.0;
    card.layer.borderColor = [UIColor colorWithRed:0.45 green:0.65 blue:0.80 alpha:0.35].CGColor;
    [self.view addSubview:card];

    UIStackView *stack = [[UIStackView alloc] initWithFrame:CGRectZero];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14.0;
    stack.alignment = UIStackViewAlignmentFill;
    [card addSubview:stack];

    _titleLabel = [[UILabel alloc] init];
    _titleLabel.font = [UIFont boldSystemFontOfSize:26.0];
    _titleLabel.textColor = [UIColor colorWithRed:0.90 green:0.96 blue:1.0 alpha:1.0];
    _titleLabel.textAlignment = NSTextAlignmentCenter;
    _titleLabel.text = @"Space Rangers HD";
    [stack addArrangedSubview:_titleLabel];

    _langControl = [[UISegmentedControl alloc] initWithItems:@[ @"Русский", @"English" ]];
    _langControl.selectedSegmentIndex = SRIsRussianPreferred() ? 0 : 1;
    [_langControl addTarget:self
                     action:@selector(languageChanged)
           forControlEvents:UIControlEventValueChanged];
    [stack addArrangedSubview:_langControl];

    _descLabel = [[UILabel alloc] init];
    _descLabel.numberOfLines = 0;
    _descLabel.font = [UIFont systemFontOfSize:15.0];
    _descLabel.textColor = [UIColor colorWithRed:0.78 green:0.86 blue:0.92 alpha:1.0];
    _descLabel.textAlignment = NSTextAlignmentLeft;
    [stack addArrangedSubview:_descLabel];

    _importButton = [self makePrimaryButton];
    [_importButton addTarget:self
                      action:@selector(pickGameFolder)
            forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:_importButton];

    _checkButton = [self makeSecondaryButton];
    [_checkButton addTarget:self
                     action:@selector(checkGameFolder)
           forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:_checkButton];

    _exportButton = [self makeSecondaryButton];
    [_exportButton addTarget:self
                      action:@selector(exportDiagnostics)
            forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:_exportButton];

    _progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    _progressView.hidden = YES;
    [stack addArrangedSubview:_progressView];

    _statusLabel = [[UILabel alloc] init];
    _statusLabel.numberOfLines = 0;
    _statusLabel.font = [UIFont systemFontOfSize:13.0];
    _statusLabel.textColor = [UIColor colorWithRed:0.65 green:0.82 blue:0.95 alpha:1.0];
    _statusLabel.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:_statusLabel];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [card.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [card.centerYAnchor constraintEqualToAnchor:safe.centerYAnchor],
        [card.widthAnchor constraintLessThanOrEqualToConstant:520.0],
        [card.leadingAnchor constraintGreaterThanOrEqualToAnchor:safe.leadingAnchor constant:24.0],
        [card.trailingAnchor constraintLessThanOrEqualToAnchor:safe.trailingAnchor constant:-24.0],
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:24.0],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-24.0],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:24.0],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-24.0],
    ]];

    [self refreshTexts];
}

- (UIButton *)makePrimaryButton {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.backgroundColor = [UIColor colorWithRed:0.18 green:0.46 blue:0.72 alpha:1.0];
    [btn setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont boldSystemFontOfSize:16.0];
    btn.layer.cornerRadius = 10.0;
    btn.contentEdgeInsets = UIEdgeInsetsMake(12.0, 16.0, 12.0, 16.0);
    return btn;
}

- (UIButton *)makeSecondaryButton {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem];
    btn.backgroundColor = [UIColor colorWithRed:0.14 green:0.20 blue:0.27 alpha:1.0];
    [btn setTitleColor:[UIColor colorWithRed:0.88 green:0.94 blue:1.0 alpha:1.0]
              forState:UIControlStateNormal];
    btn.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightMedium];
    btn.layer.cornerRadius = 10.0;
    btn.layer.borderWidth = 1.0;
    btn.layer.borderColor = [UIColor colorWithRed:0.45 green:0.65 blue:0.80 alpha:0.35].CGColor;
    btn.contentEdgeInsets = UIEdgeInsetsMake(10.0, 16.0, 10.0, 16.0);
    return btn;
}

- (void)refreshTexts {
    _descLabel.text = [self
        trRu:@"Для запуска нужны оригинальные файлы ПК-версии «Космические рейнджеры HD: Революция» "
             @"(папка с DATA, CFG и INSTALL.TXT).\n\n"
             @"Вы можете выбрать папку с игрой прямо сейчас (из «Файлов», iCloud Drive или флешки) "
             @"либо скопировать файлы вручную в:\nФайлы → На моём iPad → Space Rangers HD → Game."
          en:@"Original PC files of Space Rangers HD: A War Apart are required (the folder "
             @"containing DATA, CFG and INSTALL.TXT).\n\n"
             @"Select the game folder now from Files / iCloud / USB, or copy the files manually "
             @"into:\nFiles → On My iPad → Space Rangers HD → Game."];

    [_importButton setTitle:[self trRu:@"Выбрать папку с игрой…" en:@"Select Game Folder…"]
                   forState:UIControlStateNormal];
    [_checkButton setTitle:[self trRu:@"Проверить папку Game и запустить" en:@"Check Game Folder & Play"]
                  forState:UIControlStateNormal];
    [_exportButton setTitle:[self trRu:@"Экспорт логов / сохранений" en:@"Export Logs / Saves"]
                   forState:UIControlStateNormal];

    BOOL hasLogs = [NSFileManager.defaultManager
        fileExistsAtPath:[self.profileDir stringByAppendingPathComponent:@"rangers-fpc.log"]];
    _exportButton.hidden = !hasLogs;
}

- (void)languageChanged {
    NSString *lang = (_langControl.selectedSegmentIndex == 0) ? @"russian" : @"english";
    [[NSUserDefaults standardUserDefaults] setObject:lang forKey:@"SRHDLanguage"];
    [self refreshTexts];
}

- (void)setBusy:(BOOL)busy status:(NSString *)status {
    _busy = busy;
    _importButton.enabled = !busy;
    _checkButton.enabled = !busy;
    _langControl.enabled = !busy;
    _progressView.hidden = !busy;
    _statusLabel.text = status;
}

- (void)pickGameFolder {
    if (_busy) {
        return;
    }
    UIDocumentPickerViewController *picker =
        [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[ UTTypeFolder ]];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)checkGameFolder {
    if (_busy) {
        return;
    }
    if (SRHasValidGameFiles(self.gameDir)) {
        if (self.onReady) {
            self.onReady();
        }
    } else {
        _statusLabel.text = [self
            trRu:@"Файлы игры пока не найдены в папке Game (нужны DATA и CFG / INSTALL.TXT)."
              en:@"Game files not found in Documents/Game yet (DATA and CFG / INSTALL.TXT required)."];
    }
}

- (void)exportDiagnostics {
    NSString *logPath = [self.profileDir stringByAppendingPathComponent:@"rangers-fpc.log"];
    if (![NSFileManager.defaultManager fileExistsAtPath:logPath]) {
        return;
    }
    NSURL *url = [NSURL fileURLWithPath:logPath];
    UIActivityViewController *vc =
        [[UIActivityViewController alloc] initWithActivityItems:@[ url ] applicationActivities:nil];
    vc.popoverPresentationController.sourceView = _exportButton;
    vc.popoverPresentationController.sourceRect = _exportButton.bounds;
    [self presentViewController:vc animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller
    didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *sourceURL = urls.firstObject;
    if (!sourceURL) {
        return;
    }
    [self setBusy:YES status:[self trRu:@"Проверка выбранной папки…" en:@"Checking selected folder…"]];
    _progressView.progress = 0.0;

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL scoped = [sourceURL startAccessingSecurityScopedResource];
        NSFileManager *fm = NSFileManager.defaultManager;
        NSString *sourcePath = sourceURL.path;

        if (!SRHasValidGameFiles(sourcePath)) {
            if (scoped) {
                [sourceURL stopAccessingSecurityScopedResource];
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                [self setBusy:NO
                       status:[self trRu:@"В выбранной папке нет DATA/CFG или INSTALL.TXT. "
                                         @"Выберите корневую папку установленной игры."
                                      en:@"Selected folder does not contain DATA/CFG or INSTALL.TXT. "
                                         @"Pick the root folder of the installed game."]];
            });
            return;
        }

        // Enumerate all files to copy with progress feedback.
        NSMutableArray<NSString *> *relativeFiles = [NSMutableArray array];
        NSDirectoryEnumerator<NSString *> *enumerator = [fm enumeratorAtPath:sourcePath];
        NSString *rel = nil;
        while ((rel = [enumerator nextObject]) != nil) {
            NSString *full = [sourcePath stringByAppendingPathComponent:rel];
            BOOL isDir = NO;
            if ([fm fileExistsAtPath:full isDirectory:&isDir] && !isDir) {
                [relativeFiles addObject:rel];
            }
        }

        NSUInteger total = MAX(relativeFiles.count, (NSUInteger)1);
        NSUInteger copied = 0;
        NSError *copyError = nil;

        for (NSString *relPath in relativeFiles) {
            NSString *src = [sourcePath stringByAppendingPathComponent:relPath];
            NSString *dst = [self.gameDir stringByAppendingPathComponent:relPath];
            NSString *dstParent = [dst stringByDeletingLastPathComponent];
            [fm createDirectoryAtPath:dstParent
                withIntermediateDirectories:YES
                                 attributes:nil
                                      error:nil];
            if ([fm fileExistsAtPath:dst]) {
                [fm removeItemAtPath:dst error:nil];
            }
            if (![fm copyItemAtPath:src toPath:dst error:&copyError]) {
                break;
            }
            copied++;
            if (copied % 10 == 0 || copied == total) {
                float progress = (float)copied / (float)total;
                NSUInteger current = copied;
                dispatch_async(dispatch_get_main_queue(), ^{
                    self->_progressView.progress = progress;
                    self->_statusLabel.text = [NSString
                        stringWithFormat:[self trRu:@"Копирование файлов: %lu / %lu…"
                                                 en:@"Copying files: %lu / %lu…"],
                                         (unsigned long)current, (unsigned long)total];
                });
            }
        }

        if (scoped) {
            [sourceURL stopAccessingSecurityScopedResource];
        }

        dispatch_async(dispatch_get_main_queue(), ^{
            if (copyError) {
                [self setBusy:NO
                       status:[NSString stringWithFormat:@"%@: %@",
                                                         [self trRu:@"Ошибка копирования"
                                                                 en:@"Copy error"],
                                                         copyError.localizedDescription]];
            } else {
                [self setBusy:NO status:[self trRu:@"Готово! Запуск игры…" en:@"Done! Launching…"]];
                if (self.onReady) {
                    self.onReady();
                }
            }
        });
    });
}

@end

BOOL SRRunSetupLauncherIfNeeded(NSString *gameDir, NSString *profileDir) {
    if (SRHasValidGameFiles(gameDir)) {
        return YES;
    }

    UIWindowScene *activeScene = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]] &&
            (scene.activationState == UISceneActivationStateForegroundActive ||
             scene.activationState == UISceneActivationStateForegroundInactive)) {
            activeScene = (UIWindowScene *)scene;
            break;
        }
    }

    UIWindow *window = activeScene
                           ? [[UIWindow alloc] initWithWindowScene:activeScene]
                           : [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    window.windowLevel = UIWindowLevelAlert + 1.0;

    __block BOOL done = NO;
    SRLauncherViewController *vc = [[SRLauncherViewController alloc] init];
    vc.gameDir = gameDir;
    vc.profileDir = profileDir;
    vc.onReady = ^{
        done = YES;
    };
    window.rootViewController = vc;
    [window makeKeyAndVisible];

    while (!done) {
        [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                                 beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
    }

    window.hidden = YES;
    window.rootViewController = nil;
    return SRHasValidGameFiles(gameDir);
}
