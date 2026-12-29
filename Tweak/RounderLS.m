#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <QuartzCore/QuartzCore.h>

// 纯功能版：锁屏圆角半径固定为上游默认值，不提供设置面板与可调选项。
static const CGFloat kRounderLSCornerRadius = 39.0;

// Substrate / libhooker 挂钩函数运行时解析，不硬链接标准框架：
// roothide 环境标准 CydiaSubstrate 路径不可见，硬链接会导致 dylib 缺库路径整体加载失败。
typedef void (*RLMSHookMessageExFn)(Class, SEL, IMP, IMP *);

static RLMSHookMessageExFn RLMSHook(void) {
	static RLMSHookMessageExFn cached;
	if (cached) return cached; // 只缓存成功结果，失败留待补装时重试

	RLMSHookMessageExFn fn = (RLMSHookMessageExFn)dlsym(RTLD_DEFAULT, "MSHookMessageEx");
	if (!fn) {
		// 全局命名空间未导出时，按候选路径载入 substrate/libhooker 兼容库再取符号
		const char *paths[] = {
			"@loader_path/.jbroot/usr/lib/libsubstrate.dylib",
			"/usr/lib/libsubstrate.dylib",
			"/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate",
		};
		for (size_t i = 0; i < sizeof(paths) / sizeof(paths[0]); i++) {
			void *handle = dlopen(paths[i], RTLD_NOW | RTLD_GLOBAL);
			if (handle) {
				fn = (RLMSHookMessageExFn)dlsym(handle, "MSHookMessageEx");
				if (fn) break;
			}
		}
	}
	cached = fn;
	return cached;
}

// 原始 IMP 缓存
static void (*orig_viewDidLoad)(UIViewController *, SEL);
static void (*orig_viewDidAppear)(UIViewController *, SEL, BOOL);
static void (*orig_viewWillDisappear)(UIViewController *, SEL, BOOL);

// 锁屏两张背景视图：root = self.view.subviews[0]，child = self.childViewControllers[0].view
static void RLBackgroundViews(UIViewController *vc, UIView **outRoot, UIView **outChild) {
	*outRoot = [vc.view.subviews firstObject];
	*outChild = [vc.childViewControllers firstObject].view;
}

// 首次布局：贴连续圆角并裁剪
static void RLStyleRound(UIViewController *vc) {
	UIView *root, *child;
	RLBackgroundViews(vc, &root, &child);
	if (root) {
		root.clipsToBounds = YES;
		root.layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
		root.layer.cornerCurve = kCACornerCurveContinuous;
		root.layer.cornerRadius = kRounderLSCornerRadius;
	}
	if (child) {
		child.clipsToBounds = YES;
		child.layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
		child.layer.cornerCurve = kCACornerCurveContinuous;
		child.layer.cornerRadius = kRounderLSCornerRadius;
	}
}

// 后续只复位半径，不重设裁剪/遮罩属性（与上游等价）
static void RLSetRadius(UIViewController *vc, CGFloat radius) {
	UIView *root, *child;
	RLBackgroundViews(vc, &root, &child);
	if (root) root.layer.cornerRadius = radius;
	if (child) child.layer.cornerRadius = radius;
}

static void repl_viewDidLoad(UIViewController *self, SEL _cmd) {
	if (orig_viewDidLoad) orig_viewDidLoad(self, _cmd);
	RLStyleRound(self);
}

static void repl_viewDidAppear(UIViewController *self, SEL _cmd, BOOL animated) {
	RLSetRadius(self, 0.0);
	if (orig_viewDidAppear) orig_viewDidAppear(self, _cmd, animated);
}

static void repl_viewWillDisappear(UIViewController *self, SEL _cmd, BOOL animated) {
	RLSetRadius(self, kRounderLSCornerRadius);
	if (orig_viewWillDisappear) orig_viewWillDisappear(self, _cmd, animated);
}

// 补装：目标类/hook 符号在构造时未就绪就永久失效。安装幂等化，
// 构造时先试，失败等 bundle 加载与应用启动完成通知再补装。
static BOOL rl_installed = NO;

static BOOL RounderLSTryInstall(void) {
	if (rl_installed) return YES;
	Class cls = objc_getClass("SBCoverSheetPrimarySlidingViewController");
	if (!cls) return NO;

	RLMSHookMessageExFn hook = RLMSHook();
	if (!hook) return NO;

	hook(cls, @selector(viewDidLoad),        (IMP)repl_viewDidLoad,        (IMP *)&orig_viewDidLoad);
	hook(cls, @selector(viewDidAppear:),     (IMP)repl_viewDidAppear,     (IMP *)&orig_viewDidAppear);
	hook(cls, @selector(viewWillDisappear:), (IMP)repl_viewWillDisappear, (IMP *)&orig_viewWillDisappear);
	if (!orig_viewDidLoad || !orig_viewDidAppear || !orig_viewWillDisappear) return NO;
	rl_installed = YES;
	return YES;
}

__attribute__((constructor))
static void RounderLSConstructor(void) {
	if (RounderLSTryInstall()) return;
	NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
	[center addObserverForName:NSBundleDidLoadNotification object:nil
	                     queue:[NSOperationQueue mainQueue]
	                usingBlock:^(__unused NSNotification *note) { RounderLSTryInstall(); }];
	[center addObserverForName:UIApplicationDidFinishLaunchingNotification object:nil
	                     queue:[NSOperationQueue mainQueue]
	                usingBlock:^(__unused NSNotification *note) { RounderLSTryInstall(); }];
}
