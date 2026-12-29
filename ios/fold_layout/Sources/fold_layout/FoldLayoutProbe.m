#import "FoldLayoutProbe.h"

@interface FoldLayoutProbe ()
@property(nonatomic, copy) NSDictionary *lastLayout;
@property(nonatomic, copy) NSString *hingeStatus;
@property(nonatomic, strong) NSNumber *hingeAngle, *lastAngle;
@end

#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 270100
NSString *FoldPhysicalBarEdge(UIVerticalBarEdge preference, UIUserInterfaceLayoutDirection direction) {
  BOOL rtl = direction == UIUserInterfaceLayoutDirectionRightToLeft;
  switch (preference) {
    case UIVerticalBarEdgeLeading: return rtl ? @"right" : @"left";
    case UIVerticalBarEdgeTrailing: return rtl ? @"left" : @"right";
    default: return @"bottom";
  }
}

static NSArray *Frames(UIView *view, UIViewReservedRegionKind *kind) API_AVAILABLE(ios(27.1)) {
  NSMutableArray *frames = [NSMutableArray array];
  for (UIViewReservedRegion *region in [view reservedRegionsOfKind:kind]) {
    CGRect rect = region.frame;
    [frames addObject:@[@(rect.origin.x), @(rect.origin.y),
                        @(rect.size.width), @(rect.size.height)]];
  }
  return frames;
}
#endif

@implementation FoldLayoutProbe

- (instancetype)initWithFrame:(CGRect)frame {
  self = [super initWithFrame:frame];
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 270100
  if (self) {
    if (@available(iOS 27.1, *)) {
      __weak FoldLayoutProbe *weakSelf = self;
      [self addInteraction:[[UIHingeInteraction alloc] initWithUpdateHandler:^(UIHingeInteraction *interaction, UIHingeInteractionUpdate *update) {
        [weakSelf hingeDidChange:update.hinge];
      }]];
      [self registerForTraitChanges:UITraitCollection.systemTraitsAffectingVerticalBarEdge
                        withHandler:^(FoldLayoutProbe *view, UITraitCollection *previous) {
        [view setNeedsUpdateConstraints];
      }];
    }
  }
#endif
  return self;
}

#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 270100
- (void)hingeDidChange:(UIHinge *)hinge {
  NSString *status = @"unknown";
  switch (hinge.status) {
    case UIHingeStatusClosed: status = @"closed"; break;
    case UIHingeStatusPartiallyOpen: status = @"partiallyOpen"; break;
    case UIHingeStatusFullyOpen: status = @"fullyOpen"; break;
    default: break;
  }
  if (![status isEqual:self.hingeStatus]) {
    self.hingeStatus = status;
    [self setNeedsUpdateConstraints];
  }
  self.hingeAngle = hinge ? @(hinge.angle * 180 / M_PI) : nil;
  [self publishAngle];
}

/// Counts inactive folds too. UIKit activates a fold once the hinge rests half
/// open, which is too late for an animation.
- (void)publishAngle API_AVAILABLE(ios(27.1)) {
  if (!self.sink) return;
  NSNumber *angle = nil;
  for (UIViewReservedRegion *fold in [self reservedRegionsOfKind:UIViewReservedRegionKind.divisionRegionKind
                                                        options:UIViewReservedRegionQueryOptionsIncludeInactive]) {
    if (CGRectIntersectsRect(fold.frame, self.bounds)) angle = self.hingeAngle;
  }
  if (angle == self.lastAngle || [angle isEqual:self.lastAngle]) return;
  self.lastAngle = angle;
  self.sink(angle);
}
#endif

- (void)publishLayout {
  if (!self.sink) return;
  NSArray *divisions = @[];
  NSArray *occlusions = @[];
  NSString *edge = @"bottom";
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 270100
  if (@available(iOS 27.1, *)) {
    [self publishAngle];
    divisions = Frames(self, UIViewReservedRegionKind.divisionRegionKind);
    occlusions = Frames(self, UIViewReservedRegionKind.occlusionRegionKind);
    edge = FoldPhysicalBarEdge(self.traitCollection.verticalBarEdge, self.effectiveUserInterfaceLayoutDirection);
  }
#endif
  NSDictionary *layout = @{
    @"width": @(self.bounds.size.width), @"height": @(self.bounds.size.height),
    @"barEdge": edge, @"hingeStatus": self.hingeStatus ?: @"unknown",
    @"occlusions": occlusions, @"divisions": divisions
  };
  if (![layout isEqual:self.lastLayout]) {
    self.lastLayout = layout;
    self.sink(layout);
  }
}

- (void)updateConstraints {
  // UIKit tracks reserved regions and traits read in this method. A fold or
  // camera change can invalidate constraints even when the bounds stay fixed.
  [self publishLayout];
  [super updateConstraints];
}

- (void)layoutSubviews {
  [super layoutSubviews];
  [self publishLayout];
}
@end
