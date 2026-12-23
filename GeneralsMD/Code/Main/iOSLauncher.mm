/*
 * Native iPadOS setup screen for Zero Hour Reforged.
 *
 * The two game folders stay where the user keeps them in Files. Directory
 * bookmarks retain access across launches; no game data is copied.
 */
#import <UIKit/UIKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <CoreFoundation/CoreFoundation.h>
#import <dispatch/dispatch.h>

#include <cstdio>
#include <cstring>
static NSString * const kGeneralsBookmark = @"ZHGeneralsFolderBookmark";
static NSString * const kZeroHourBookmark = @"ZHZeroHourFolderBookmark";
static NSMutableArray<NSURL *> *gSecurityScopedURLs;

static BOOL ZHHasFile(NSString *folder, NSString *name)
{
    NSURL *directoryURL = [NSURL fileURLWithPath:folder isDirectory:YES];
    NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
    __block BOOL found = NO;
    NSError *coordinationError = nil;
    [coordinator coordinateReadingItemAtURL:directoryURL options:0 error:&coordinationError
                                byAccessor:^(NSURL *coordinatedURL) {
        NSString *file = [[coordinatedURL URLByAppendingPathComponent:name] path];
        found = [[NSFileManager defaultManager] fileExistsAtPath:file];
    }];
    return found && coordinationError == nil;
}

static BOOL ZHValidGeneralsFolder(NSURL *url)
{
    NSString *path = url.path;
    if (ZHHasFile(path, @"Textures.big"))
        return YES;
    return ZHHasFile([path stringByAppendingPathComponent:@"Command & Conquer(tm) Generals"], @"Textures.big");
}

static BOOL ZHValidZeroHourFolder(NSURL *url)
{
    return ZHHasFile(url.path, @"INIZH.big");
}

@interface ZHLauncherController : UIViewController <UIDocumentPickerDelegate>
@property(nonatomic, strong) UILabel *generalsStatus;
@property(nonatomic, strong) UILabel *zeroHourStatus;
@property(nonatomic, strong) UIButton *playButton;
@property(nonatomic, strong) UIButton *generalsChooseButton;
@property(nonatomic, strong) UIButton *zeroHourChooseButton;
@property(nonatomic, strong) NSURL *generalsURL;
@property(nonatomic, strong) NSURL *zeroHourURL;
@property(nonatomic, assign) NSInteger pickingKind;
@property(nonatomic, copy) void (^completion)(BOOL, NSString *, NSString *);
@end

@implementation ZHLauncherController

- (void)viewDidLoad
{
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor colorWithRed:0.035 green:0.055 blue:0.09 alpha:1.0];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentFill;
    stack.spacing = 18;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];

    UILabel *eyebrow = [[UILabel alloc] init];
    eyebrow.text = @"COMMAND & CONQUER";
    eyebrow.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    eyebrow.textColor = [UIColor colorWithRed:0.35 green:0.68 blue:0.96 alpha:1];
    eyebrow.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:eyebrow];

    UILabel *title = [[UILabel alloc] init];
    title.text = @"ZERO HOUR REFORGED";
    title.font = [UIFont systemFontOfSize:30 weight:UIFontWeightHeavy];
    title.textColor = UIColor.whiteColor;
    title.textAlignment = NSTextAlignmentCenter;
    title.adjustsFontSizeToFitWidth = YES;
    title.minimumScaleFactor = 0.7;
    [stack addArrangedSubview:title];

    UILabel *subtitle = [[UILabel alloc] init];
    subtitle.text = @"Pilih folder game kanggo nyiapake permainan.";
    subtitle.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
    subtitle.textColor = [UIColor colorWithWhite:0.72 alpha:1];
    subtitle.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:subtitle];

    [stack addArrangedSubview:[self folderCard:@"BASE GAME · GENERALS"
                                        detail:@"Folder asli Command & Conquer Generals"
                                          kind:1]];

    [stack addArrangedSubview:[self folderCard:@"EXPANSION · ZERO HOUR"
                                        detail:@"Folder game Zero Hour Reforged"
                                          kind:2]];

    UIButton *play = [UIButton buttonWithType:UIButtonTypeSystem];
    if (@available(iOS 15.0, *)) {
        UIButtonConfiguration *configuration = [UIButtonConfiguration filledButtonConfiguration];
        configuration.title = @"PLAY";
        configuration.baseBackgroundColor = [UIColor colorWithRed:0.08 green:0.42 blue:0.82 alpha:1];
        configuration.baseForegroundColor = UIColor.whiteColor;
        configuration.cornerStyle = UIButtonConfigurationCornerStyleLarge;
        configuration.buttonSize = UIButtonConfigurationSizeLarge;
        play.configuration = configuration;
    } else {
        [play setTitle:@"PLAY" forState:UIControlStateNormal];
    }
    play.titleLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightHeavy];
    play.enabled = NO;
    play.alpha = 0.38;
    [play addTarget:self action:@selector(playPressed) forControlEvents:UIControlEventTouchUpInside];
    self.playButton = play;
    [stack addArrangedSubview:play];

    UILabel *footnote = [[UILabel alloc] init];
    footnote.text = @"Folder game ora disalin. Reforged mung nggunakake akses folder sing sampeyan pilih.";
    footnote.font = [UIFont systemFontOfSize:12];
    footnote.textColor = [UIColor colorWithWhite:0.55 alpha:1];
    footnote.textAlignment = NSTextAlignmentCenter;
    footnote.numberOfLines = 2;
    [stack addArrangedSubview:footnote];

    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [stack.widthAnchor constraintLessThanOrEqualToConstant:620],
        [stack.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor constant:-56],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.view.leadingAnchor constant:28],
        [stack.trailingAnchor constraintLessThanOrEqualToAnchor:self.view.trailingAnchor constant:-28]
    ]];

    [self restoreFolderForKind:1];
    [self restoreFolderForKind:2];
    [self refreshPlayButton];
}

- (UIView *)folderCard:(NSString *)heading detail:(NSString *)detail kind:(NSInteger)kind
{
    UIView *card = [[UIView alloc] init];
    card.backgroundColor = [UIColor colorWithRed:0.075 green:0.105 blue:0.16 alpha:1];
    card.layer.cornerRadius = 15;
    card.layer.borderWidth = 1;
    card.layer.borderColor = [UIColor colorWithWhite:0.25 alpha:1].CGColor;

    UIStackView *content = [[UIStackView alloc] init];
    content.axis = UILayoutConstraintAxisVertical;
    content.spacing = 8;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:content];

    UILabel *headingLabel = [[UILabel alloc] init];
    headingLabel.text = heading;
    headingLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightBold];
    headingLabel.textColor = [UIColor colorWithRed:0.52 green:0.75 blue:0.98 alpha:1];
    [content addArrangedSubview:headingLabel];

    UILabel *detailLabel = [[UILabel alloc] init];
    detailLabel.text = detail;
    detailLabel.font = [UIFont systemFontOfSize:14];
    detailLabel.textColor = UIColor.whiteColor;
    [content addArrangedSubview:detailLabel];

    UILabel *status = [[UILabel alloc] init];
    status.text = @"⚠  Not selected";
    status.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    status.textColor = [UIColor colorWithRed:0.96 green:0.72 blue:0.25 alpha:1];
    if (kind == 1) self.generalsStatus = status;
    else self.zeroHourStatus = status;
    [content addArrangedSubview:status];

    UIButton *choose = [UIButton buttonWithType:UIButtonTypeSystem];
    [choose setTitle:(kind == 1 ? @"Choose Generals Folder" : @"Choose Zero Hour Folder") forState:UIControlStateNormal];
    choose.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    choose.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeading;
    choose.tintColor = [UIColor colorWithRed:0.32 green:0.68 blue:1 alpha:1];
    choose.tag = kind;
    [choose addTarget:self action:@selector(choosePressed:) forControlEvents:UIControlEventTouchUpInside];
    if (kind == 1) self.generalsChooseButton = choose;
    else self.zeroHourChooseButton = choose;
    [content addArrangedSubview:choose];

    [NSLayoutConstraint activateConstraints:@[
        [content.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18],
        [content.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18],
        [content.topAnchor constraintEqualToAnchor:card.topAnchor constant:15],
        [content.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-15]
    ]];
    return card;
}

- (void)restoreFolderForKind:(NSInteger)kind
{
    NSString *key = kind == 1 ? kGeneralsBookmark : kZeroHourBookmark;
    NSData *bookmark = [[NSUserDefaults standardUserDefaults] dataForKey:key];
    if (!bookmark) return;

    BOOL stale = NO;
    NSError *error = nil;
    NSURL *url = [NSURL URLByResolvingBookmarkData:bookmark
                                          options:0
                                    relativeToURL:nil
                              bookmarkDataIsStale:&stale
                                            error:&error];
    if (!url || error || stale) return;
    if (![url startAccessingSecurityScopedResource])
        return;

    BOOL valid = kind == 1 ? ZHValidGeneralsFolder(url) : ZHValidZeroHourFolder(url);
    if (!valid) {
        [url stopAccessingSecurityScopedResource];
        return;
    }
    if (!gSecurityScopedURLs) gSecurityScopedURLs = [NSMutableArray array];
    [gSecurityScopedURLs addObject:url];
    if (kind == 1) {
        self.generalsURL = url;
        [self setStatus:self.generalsStatus selected:YES];
    } else {
        self.zeroHourURL = url;
        [self setStatus:self.zeroHourStatus selected:YES];
    }
}

- (void)setStatus:(UILabel *)label selected:(BOOL)selected
{
    label.text = selected ? @"✓  Selected" : @"⚠  Not selected";
    label.textColor = selected
        ? [UIColor colorWithRed:0.28 green:0.86 blue:0.48 alpha:1]
        : [UIColor colorWithRed:0.96 green:0.72 blue:0.25 alpha:1];
}

- (void)refreshPlayButton
{
    BOOL ready = self.generalsURL != nil && self.zeroHourURL != nil;
    self.playButton.enabled = ready;
    self.playButton.alpha = ready ? 1.0 : 0.38;
    [self.generalsChooseButton setTitle:(self.generalsURL ? @"Change Generals Folder" : @"Choose Generals Folder")
                               forState:UIControlStateNormal];
    [self.zeroHourChooseButton setTitle:(self.zeroHourURL ? @"Change Zero Hour Folder" : @"Choose Zero Hour Folder")
                               forState:UIControlStateNormal];
}

- (void)choosePressed:(UIButton *)sender
{
    self.pickingKind = sender.tag;
    UIDocumentPickerViewController *picker =
        [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeFolder] asCopy:NO];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    picker.modalPresentationStyle = UIModalPresentationFormSheet;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls
{
    NSURL *url = urls.firstObject;
    if (!url) return;
    if (![url startAccessingSecurityScopedResource]) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Akses folder ditolak"
            message:@"iPadOS ora menehi akses menyang folder iki. Pilih folder maneh liwat Files."
            preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

    BOOL valid = self.pickingKind == 1 ? ZHValidGeneralsFolder(url) : ZHValidZeroHourFolder(url);
    if (!valid) {
        [url stopAccessingSecurityScopedResource];
        NSString *expected = self.pickingKind == 1 ? @"Textures.big" : @"INIZH.big";
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Folder ora valid"
            message:[NSString stringWithFormat:@"File %@ ora ditemokake ing folder sing dipilih.", expected]
            preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

    NSError *error = nil;
    NSData *bookmark = [url bookmarkDataWithOptions:NSURLBookmarkCreationMinimalBookmark
                     includingResourceValuesForKeys:nil
                                      relativeToURL:nil
                                              error:&error];
    if (!bookmark) {
        [url stopAccessingSecurityScopedResource];
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Ora bisa nyimpen pilihan folder"
            message:@"Coba pilih folder maneh. iPadOS ora bisa nggawe akses sing tetep kanggo folder iki."
            preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    NSString *key = self.pickingKind == 1 ? kGeneralsBookmark : kZeroHourBookmark;
    [[NSUserDefaults standardUserDefaults] setObject:bookmark forKey:key];
    if (!gSecurityScopedURLs) gSecurityScopedURLs = [NSMutableArray array];
    [gSecurityScopedURLs addObject:url];

    if (self.pickingKind == 1) {
        self.generalsURL = url;
        [self setStatus:self.generalsStatus selected:YES];
    } else {
        self.zeroHourURL = url;
        [self setStatus:self.zeroHourStatus selected:YES];
    }
    [self refreshPlayButton];
}

- (void)playPressed
{
    if (!self.generalsURL || !self.zeroHourURL) return;
    if (self.completion)
        self.completion(YES, self.zeroHourURL.path, self.generalsURL.path);
}

@end

static UIWindow *gLauncherWindow = nil;

static UIWindowScene *ZHForegroundWindowScene(void)
{
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]])
            continue;
        if (scene.activationState == UISceneActivationStateForegroundActive)
            return (UIWindowScene *)scene;
    }
    return nil;
}

static UIViewController *ZHTopViewController(void)
{
    UIWindowScene *scene = ZHForegroundWindowScene();
    if (!scene)
        return nil;

    UIWindow *keyWindow = nil;
    for (UIWindow *window in scene.windows) {
        if (window.isKeyWindow) {
            keyWindow = window;
            break;
        }
    }
    if (!keyWindow) {
        for (UIWindow *window in scene.windows) {
            if (!window.hidden && window.rootViewController) {
                keyWindow = window;
                break;
            }
        }
    }

    UIViewController *controller = keyWindow.rootViewController;
    while (controller.presentedViewController)
        controller = controller.presentedViewController;
    return controller;
}

extern "C" int ZH_iOSRunLauncher(char *zeroHourPath, size_t zeroHourPathSize,
                                  char *generalsPath, size_t generalsPathSize)
{
    __block ZHLauncherController *launcher = nil;
    __block BOOL finished = NO;
    __block BOOL accepted = NO;
    __block NSString *selectedZeroHour = nil;
    __block NSString *selectedGenerals = nil;
    dispatch_semaphore_t semaphore = dispatch_semaphore_create(0);

    void (^showLauncher)(void) = ^{

        UIViewController *presenter = ZHTopViewController();
        if (!presenter) {
            // SDL may not have created its UIWindow yet when PosixMain asks for the
            // folder picker. Create a temporary window in the active iPadOS scene.
            UIWindowScene *scene = ZHForegroundWindowScene();
            if (scene) {
                gLauncherWindow = [[UIWindow alloc] initWithWindowScene:scene];
                UIViewController *root = [[UIViewController alloc] init];
                root.view.backgroundColor = UIColor.blackColor;
                gLauncherWindow.rootViewController = root;
                [gLauncherWindow makeKeyAndVisible];
                presenter = root;
            }
        }
        if (!presenter) {
            finished = YES;
            dispatch_semaphore_signal(semaphore);
            return;
        }
        launcher = [[ZHLauncherController alloc] init];
        launcher.modalPresentationStyle = UIModalPresentationFullScreen;
        __weak ZHLauncherController *weakLauncher = launcher;
        launcher.completion = ^(BOOL play, NSString *zeroHour, NSString *generals) {
            accepted = play;
            selectedZeroHour = [zeroHour copy];
            selectedGenerals = [generals copy];
            [weakLauncher dismissViewControllerAnimated:NO completion:^{
                if (gLauncherWindow) {
                    gLauncherWindow.hidden = YES;
                    gLauncherWindow = nil;
                }
                finished = YES;
                dispatch_semaphore_signal(semaphore);
            }];
        };
        [presenter presentViewController:launcher animated:NO completion:nil];
    };

    if ([NSThread isMainThread]) {
        showLauncher();
        while (!finished)
            CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.02, true);
    } else {
        dispatch_async(dispatch_get_main_queue(), showLauncher);
        dispatch_semaphore_wait(semaphore, DISPATCH_TIME_FOREVER);
    }

    if (!accepted || !selectedZeroHour || !selectedGenerals)
        return 0;
    if (selectedZeroHour.length + 1 > zeroHourPathSize || selectedGenerals.length + 1 > generalsPathSize)
        return 0;
    std::snprintf(zeroHourPath, zeroHourPathSize, "%s", selectedZeroHour.fileSystemRepresentation);
    std::snprintf(generalsPath, generalsPathSize, "%s", selectedGenerals.fileSystemRepresentation);
    return 1;
}
