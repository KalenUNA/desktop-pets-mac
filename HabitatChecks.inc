static BOOL checkCycle(PetView *pet, NSIndexSet *required) {
    if(![pet.habitat start]){fprintf(stderr,"Activity did not start for pet %ld\n",(long)pet.kind);return NO;}
    NSMutableIndexSet *visited=[NSMutableIndexSet indexSet];
    NSPoint napAt=NSZeroPoint;BOOL sawNap=NO;
    for(int i=0;i<12000 && pet.habitat.phase!=NoActivity;i++){
        HabitatPhase phase=pet.habitat.phase;
        if(![visited containsIndex:phase]){
            [visited addIndex:phase];[pet display];
        }
        if(phase==CatUnderCover || phase==Roost){
            if(!sawNap){napAt=pet.overlay.frame.origin;sawNap=YES;}
            else if(!NSEqualPoints(napAt,pet.overlay.frame.origin))return NO;
        }
        [pet tick:.06];
    }
    BOOL complete=pet.habitat.phase==NoActivity && [visited containsIndexes:required];
    if(!complete)NSLog(@"Pet %ld stopped at phase %ld; visited %@; required %@",(long)pet.kind,(long)pet.habitat.phase,visited,required);
    return complete;
}
static NSIndexSet *stages(NSArray<NSNumber *> *phases) {
    NSMutableIndexSet *set=[NSMutableIndexSet indexSet];for(NSNumber *p in phases)[set addIndex:p.unsignedIntegerValue];return set;
}
static BOOL habitatChecks(PetsApp *app) {
    PetView *dog=app.pets[@0],*cat=app.pets[@1],*crow=app.pets[@2],*rat=app.pets[@3];
    if(!app.activityAtlas.valid || !dog || !cat || !crow || !rat)return NO;
    if(!checkCycle(dog,stages(@[@(FindBone),@(CarryBone),@(BuryBone)])) || !dog.habitat.buried)return NO;
    [habDefaults() setBool:YES forKey:habKey(@"keep",0)];[dog.habitat saveProgress];
    Habitat *restored=[Habitat new];restored.kind=0;[restored loadProgress];
    if(!restored.buried || !NSEqualPoints(restored.relativeSite,dog.habitat.relativeSite))return NO;
    if(!checkCycle(dog,stages(@[@(ReturnToBone),@(UnearthBone),@(EatBone)])) || dog.habitat.buried)return NO;
    if(!checkCycle(cat,stages(@[@(SeekCover),@(CatUnderCover),@(LeaveCover)])))return NO;
    for(int i=0;i<4;i++){
        NSMutableIndexSet *required=[stages(@[@(SeekMaterial),@(CollectMaterial),@(CarryMaterial),@(WeaveNest)]) mutableCopy];
        if(i==3)[required addIndex:Roost];
        if(!checkCycle(crow,required)||crow.habitat.pieces.count!=(NSUInteger)i+1)return NO;
    }
    NSPoint nest=crow.habitat.relativeSite;
    [crow.habitat relocate:NSMakePoint(20,15)];
    if(NSEqualPoints(nest,crow.habitat.relativeSite)||!checkCycle(crow,stages(@[@(ReturnToNest),@(Roost)])))return NO;
    if(!checkCycle(rat,stages(@[@(ScratchBurrow),@(Dive),@(InsideBurrow),@(Emerge)]))||!rat.habitat.hole)return NO;
    if(!checkCycle(rat,stages(@[@(Dive),@(InsideBurrow),@(Emerge)])))return NO;
    [habDefaults() setBool:YES forKey:habKey(@"deny",0)];
    if([dog.habitat start])return NO;
    [habDefaults() setBool:NO forKey:habKey(@"deny",0)];
    [dog.habitat start];[dog reset];if(dog.habitat.phase!=NoActivity)return NO;
    [habDefaults() setBool:NO forKey:habKey(@"keep",0)];[dog.habitat saveProgress];
    return [habDefaults() objectForKey:habKey(@"home",0)]==nil;
}
