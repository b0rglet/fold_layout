#import <UIKit/UIKit.h>

#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 270100
NSString *_Nonnull FoldPhysicalBarEdge(UIVerticalBarEdge preference,
                                     UIUserInterfaceLayoutDirection direction) API_AVAILABLE(ios(27.1));
#endif

@interface FoldLayoutProbe : UIView
/// Receives a dictionary for each layout. Receives the hinge angle in degrees
/// on its own, and nil once no fold crosses the view.
@property(nonatomic, copy, nullable) void (^sink)(id _Nullable event);
- (void)publishLayout;
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 270100
- (void)hingeDidChange:(nullable UIHinge *)hinge API_AVAILABLE(ios(27.1));
#endif
@end
