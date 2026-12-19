#import "RounderLS.h"

// 偏好域与上游一致：com.azzou.rounderls
static NSString *const kRounderLSDefaultsDomain = @"com.azzou.rounderls";
static const CGFloat kRounderLSDefaultRadius = 39.0;

static NSUserDefaults *RounderLSPrefs(void) {
	static NSUserDefaults *defaults;
	static dispatch_once_t once;
	dispatch_once(&once, ^{
		defaults = [[NSUserDefaults alloc] initWithSuiteName:kRounderLSDefaultsDomain];
	});
	return defaults;
}

%group RounderLS

%hook SBCoverSheetPrimarySlidingViewController

- (void)viewDidLoad {

	%orig;

	/*
	//	SBCoverSheetPanelBackgroundContainerView
	//	Set the radius to every subviews of the CoverSheet
	*/
	self.view.subviews[0].clipsToBounds = YES;
	self.view.subviews[0].layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
	self.view.subviews[0].layer.cornerCurve = kCACornerCurveContinuous;
	self.view.subviews[0].layer.cornerRadius = cornerRadius;

	/*
	//	CSCoverSheetView
	//	Needed to avoid notifications to overlap the radius
	*/
	self.childViewControllers[0].view.clipsToBounds = YES;
	self.childViewControllers[0].view.layer.maskedCorners = kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
	self.childViewControllers[0].view.layer.cornerCurve = kCACornerCurveContinuous;
	self.childViewControllers[0].view.layer.cornerRadius = cornerRadius;
}

- (void)viewDidAppear:(BOOL)animated {

	self.view.subviews[0].layer.cornerRadius = 0;
	self.childViewControllers[0].view.layer.cornerRadius = 0;

	%orig;
}

- (void)viewWillDisappear:(BOOL)animated {

	self.view.subviews[0].layer.cornerRadius = cornerRadius;
	self.childViewControllers[0].view.layer.cornerRadius = cornerRadius;

	%orig;
}

%end

%end

%ctor {

	NSUserDefaults *defaults = RounderLSPrefs();
	id stored = [defaults objectForKey:@"cornerRadius"];
	cornerRadius = stored ? [stored floatValue] : kRounderLSDefaultRadius;

	%init(RounderLS);
}
