#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <QuartzCore/QuartzCore.h>

// 偏好域与上游一致：com.azzou.rounderls
static NSString *const kRounderLSDefaultsDomain = @"com.azzou.rounderls";
static const CGFloat kRounderLSDefaultRadius = 39.0;
static CGFloat cornerRadius = kRounderLSDefaultRadius;

// Substrate / libhooker 的挂钩函数运行时从已加载进程解析，不硬链接标准框架：
// roothide 环境标准 /Library/Frameworks/CydiaSubstrate 路径不可见，硬链接会导致
// dylib 缺库路径而整体加载失败（挂钩与初始化都不会执行）。
typedef void (*RLMSHookMessageExFn)(Class _class, SEL _selector, IMP _replacement, IMP *_result);

static RLMSHookMessageExFn RLMSHook(void) {
	static RLMSHookMessageExFn fn;
	static dispatch_once_t once;
	dispatch_once(&once, ^{
		fn = (RLMSHookMessageExFn)dlsym(RTLD_DEFAULT, "MSHookMessageEx");
		if (fn) return;
		// 全局命名空间未导出时，按候选路径载入 substrate/libhooker 兼容库再取符号
		const char *paths[] = {
			"@loader_path/.jbroot/usr/lib/libsubstrate.dylib",
			"/usr/lib/libsubstrate.dylib",
			"/Library/Frameworks/CydiaSubstrate.framework/CydiaSubstrate",
		};
		for (size_t i = 0; i < sizeof(paths) / sizeof(paths[0]) && !fn; i++) {
			void *handle = dlopen(paths[i], RTLD_NOW | RTLD_GLOBAL);
			if (handle) fn = (RLMSHookMessageExFn)dlsym(handle, "MSHookMessageEx");
		}
	});
	return fn;
}

// 原始 IMP 缓存
static void (*orig_viewDidLoad)(id self, SEL _cmd);
static void (*orig_viewDidAppear)(id self, SEL _cmd, BOOL animated);
static void (*orig_viewWillDisappear)(id self, SEL _cmd, BOOL animated);

// 锁屏两张背景视图：root = self.view.subviews[0]，child = self.childViewControllers[0].view
static UIView *RLRootView(UIViewController *vc) {
	return [vc.view.subviews firstObject];
}

static UIView *RLChildView(UIViewController *vc) {
	return [vc.childViewControllers firstObject].view;
}

// 首次布局：贴连续圆角并裁剪
static void RLStyleRound(UIViewController *vc) {
	for (UIView *v in @[RLRootView(vc), RLChildView(vc)]) {
		if (!v) continue;
		v.clipsToBounds = YES;
		v.layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
		v.layer.cornerCurve = kCACornerCurveContinuous;
		v.layer.cornerRadius = cornerRadius;
	}
}

// 后续只复位半径，不重设裁剪/遮罩属性（与上游等价）
static void RLSetRadius(UIViewController *vc, CGFloat radius) {
	RLRootView(vc).layer.cornerRadius = radius;
	RLChildView(vc).layer.cornerRadius = radius;
}

static void repl_viewDidLoad(UIViewController *self, SEL _cmd) {
	orig_viewDidLoad(self, _cmd);
	RLStyleRound(self);
}

static void repl_viewDidAppear(UIViewController *self, SEL _cmd, BOOL animated) {
	RLSetRadius(self, 0.0);
	orig_viewDidAppear(self, _cmd, animated);
}

static void repl_viewWillDisappear(UIViewController *self, SEL _cmd, BOOL animated) {
	RLSetRadius(self, cornerRadius);
	orig_viewWillDisappear(self, _cmd, animated);
}

__attribute__((constructor))
static void RounderLSConstructor(void) {
	NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:kRounderLSDefaultsDomain];
	id stored = [defaults objectForKey:@"cornerRadius"];
	cornerRadius = stored ? [stored floatValue] : kRounderLSDefaultRadius;

	Class cls = objc_getClass("SBCoverSheetPrimarySlidingViewController");
	if (!cls) return;

	RLMSHookMessageExFn hook = RLMSHook();
	if (!hook) return;

	hook(cls, @selector(viewDidLoad),        (IMP)repl_viewDidLoad,        (IMP *)&orig_viewDidLoad);
	hook(cls, @selector(viewDidAppear:),     (IMP)repl_viewDidAppear,     (IMP *)&orig_viewDidAppear);
	hook(cls, @selector(viewWillDisappear:), (IMP)repl_viewWillDisappear, (IMP *)&orig_viewWillDisappear);
}
