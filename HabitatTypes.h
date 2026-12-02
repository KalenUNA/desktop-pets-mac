static NSUserDefaults *habDefaults(void) {
    static NSUserDefaults *defaults;
    if(!defaults){
        if([NSProcessInfo.processInfo.arguments containsObject:@"--smoke-test"])
            defaults=[[NSUserDefaults alloc] initWithSuiteName:[@"io.github.kalenuna.habitat-test." stringByAppendingString:NSUUID.UUID.UUIDString]];
        else defaults=NSUserDefaults.standardUserDefaults;
    }
    return defaults;
}
typedef NS_ENUM(NSInteger, HabitatPhase) {
    NoActivity, FindBone, CarryBone, BuryBone, ReturnToBone, UnearthBone, EatBone,
    SeekMaterial, CollectMaterial, CarryMaterial, WeaveNest, ReturnToNest, Roost,
    SeekCover, CatUnderCover, LeaveCover, SeekBurrow, ScratchBurrow, Dive, InsideBurrow, Emerge
};
@class PetView, PetsApp;
@interface Habitat : NSObject
@property(weak) PetView *pet;
@property NSInteger kind;
@property HabitatPhase phase;
@property double elapsed, cooldown;
@property NSPoint relativeSite, sourcePoint;
@property(copy) NSNumber *displayID;
@property BOOL located, buried, hole, facingLeft;
@property(strong) NSMutableArray<NSImage *> *pieces;
@property(strong) NSImage *material;
@property(strong) NSPanel *landmark;
- (BOOL)start;
- (BOOL)arrived;
- (BOOL)animate:(double)dt;
- (void)cancel;
- (void)refresh;
- (void)loadProgress;
- (void)saveProgress;
- (void)relocate:(NSPoint)delta;
- (BOOL)drawInsteadOfPet;
- (void)drawOverPet;
- (NSString *)actionName;
@end
