#import "FoldLayoutProbe.h"

// UIKit owns region instances. Supply just their public frame in fixture queries.
@interface FrameFixture : NSObject
@property(nonatomic) CGRect frame;
@end
@implementation FrameFixture
@end

@interface HingeFixture : NSObject
@property(nonatomic) UIHingeStatus status;
@property(nonatomic) CGFloat angle;
@end
@implementation HingeFixture
@end

@interface PostureFixture : FoldLayoutProbe
@property(nonatomic) BOOL folded;
@property(nonatomic) BOOL cameraActive;
@property(nonatomic) CGRect inactiveFold;
@end
@implementation PostureFixture
- (NSArray *)reservedRegionsOfKind:(UIViewReservedRegionKind *)kind {
  FrameFixture *region = [FrameFixture new];
  if ([kind isEqual:UIViewReservedRegionKind.divisionRegionKind]) {
    if (!self.folded) return @[];
    region.frame = CGRectMake(90, 0, 20, 300);
  } else {
    if (!self.cameraActive) return @[];
    region.frame = CGRectMake(-8, -6, 44, 30);
  }
  return @[region];
}
- (NSArray *)reservedRegionsOfKind:(UIViewReservedRegionKind *)kind
                           options:(UIViewReservedRegionQueryOptions)options {
  FrameFixture *region = [FrameFixture new];
  region.frame = self.inactiveFold;
  BOOL listed = options == UIViewReservedRegionQueryOptionsIncludeInactive;
  return listed && !CGRectIsEmpty(region.frame) ? @[region] : @[];
}
@end

int main(void) {
  @autoreleasepool {
    CGRect frame = CGRectMake(0, 0, 200, 300);
    NSMutableArray<NSDictionary *> *events = [NSMutableArray array];
    NSMutableArray *angles = [NSMutableArray array];
    void (^record)(id) = ^(id event) {
      BOOL layout = [event isKindOfClass:NSDictionary.class];
      [layout ? events : angles addObject:event ?: NSNull.null];
    };

    FoldLayoutProbe *ordinary = [[FoldLayoutProbe alloc] initWithFrame:frame];
    ordinary.sink = record;
    [ordinary publishLayout];
    NSCAssert([events.lastObject[@"divisions"] count] == 0, @"Mac has no hinge");
    NSCAssert([events.lastObject[@"barEdge"] isEqual:@"bottom"], @"Default bar");
    NSCAssert([events.lastObject[@"hingeStatus"] isEqual:@"unknown"], @"No hinge on Mac");

    PostureFixture *fixture = [[PostureFixture alloc] initWithFrame:frame];
    fixture.sink = record;
    fixture.folded = YES;
    fixture.cameraActive = YES;
    [fixture setNeedsUpdateConstraints];
    [fixture updateConstraintsIfNeeded];
    NSArray *division = @[@[@90, @0, @20, @300]];
    NSArray *camera = @[@[@(-8), @(-6), @44, @30]];
    NSCAssert([events.lastObject[@"divisions"] isEqual:division], @"Fold frame");
    NSCAssert([events.lastObject[@"occlusions"] isEqual:camera], @"View-local camera frame");
    NSUInteger count = events.count;
    [fixture publishLayout];
    NSCAssert(events.count == count, @"Repeated layout should be silent");

    fixture.folded = NO;
    [fixture setNeedsUpdateConstraints];
    [fixture updateConstraintsIfNeeded];
    NSCAssert([events.lastObject[@"divisions"] count] == 0, @"Unfold at fixed bounds");
    NSCAssert([events.lastObject[@"occlusions"] isEqual:camera], @"Camera stays active while flat");
    fixture.cameraActive = NO;
    [fixture setNeedsUpdateConstraints];
    [fixture updateConstraintsIfNeeded];
    NSCAssert([events.lastObject[@"occlusions"] count] == 0, @"Camera deactivated at fixed bounds");

    NSCAssert(angles.count == 0, @"No angle before the hinge reports one");
    HingeFixture *hinge = [HingeFixture new];
    hinge.status = UIHingeStatusPartiallyOpen;
    void (^bend)(CGFloat) = ^(CGFloat angle) {
      hinge.angle = angle;
      [fixture hingeDidChange:(UIHinge *)hinge];
      [fixture updateConstraintsIfNeeded];
    };
    CGRect inside = CGRectMake(90, 0, 20, 300);
    fixture.inactiveFold = inside;
    bend(M_PI_2);
    NSCAssert([events.lastObject[@"hingeStatus"] isEqual:@"partiallyOpen"], @"Hinge status");
    NSCAssert([events.lastObject[@"divisions"] count] == 0, @"The layout waits for an active fold");
    count = events.count;
    bend(M_PI_4);
    bend(M_PI_4);
    NSCAssert(events.count == count, @"An angle alone is no new layout");
    NSCAssert([angles isEqual:(@[@90, @45])], @"The angle does not wait, and repeats are silent");
    fixture.inactiveFold = CGRectMake(200, 0, 20, 300);
    [fixture publishLayout];
    NSCAssert(angles.lastObject == NSNull.null, @"No angle where the fold passes outside");
    fixture.inactiveFold = inside;
    [fixture publishLayout];
    NSCAssert([angles.lastObject isEqual:@45], @"The angle is back before the hinge moves again");
    [fixture hingeDidChange:nil];
    [fixture updateConstraintsIfNeeded];
    NSCAssert(angles.lastObject == NSNull.null, @"No angle without a hinge");
    NSCAssert([events.lastObject[@"hingeStatus"] isEqual:@"unknown"], @"No status without a hinge");

    // iOS 27.3 beta 2 reports a shut hinge on phones without one.
    NSUInteger angleCount = angles.count;
    hinge.angle = 0;
    [ordinary hingeDidChange:(UIHinge *)hinge];
    NSCAssert(angles.count == angleCount, @"No angle on a phone without a fold");

    fixture.sink = nil;
    count = events.count;
    fixture.folded = YES;
    bend(M_PI_2);
    [fixture publishLayout];
    NSCAssert(events.count == count && angles.count == angleCount, @"Detached observer should be silent");

    UIUserInterfaceLayoutDirection ltr = UIUserInterfaceLayoutDirectionLeftToRight;
    UIUserInterfaceLayoutDirection rtl = UIUserInterfaceLayoutDirectionRightToLeft;
    NSCAssert([FoldPhysicalBarEdge(UIVerticalBarEdgeTrailing, ltr) isEqual:@"right"], @"Trailing LTR");
    NSCAssert([FoldPhysicalBarEdge(UIVerticalBarEdgeTrailing, rtl) isEqual:@"left"], @"Trailing RTL");
    NSCAssert([FoldPhysicalBarEdge(UIVerticalBarEdgeLeading, rtl) isEqual:@"right"], @"Leading RTL");
    NSCAssert([FoldPhysicalBarEdge(UIVerticalBarEdgeLeading, ltr) isEqual:@"left"], @"Leading LTR");
  }
  return 0;
}
