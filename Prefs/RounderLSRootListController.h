#import <Preferences/PSSpecifier.h>
#import <Preferences/PSListController.h>

@interface RounderLSRootListController : PSListController

@property (nonatomic, retain) UILabel *titleLabel;
@property (nonatomic, retain) UIView *bannerView;
@property (nonatomic, retain) UIImageView *bannerImage;

- (void)reset;
- (void)respring;

@end
