static NSString *habKey(NSString *prefix, NSInteger kind) {
    return [NSString stringWithFormat:@"%@.%@",prefix,species()[kind]];
}
static void oval(NSRect rect, NSColor *color) {
    [color setFill]; [[NSBezierPath bezierPathWithOvalInRect:rect] fill];
}
static void stroke(NSPoint a,NSPoint b,CGFloat width,NSColor *color) {
    NSBezierPath *path=[NSBezierPath bezierPath]; path.lineWidth=width;
    path.lineCapStyle=NSLineCapStyleRound; [path moveToPoint:a]; [path lineToPoint:b]; [color setStroke]; [path stroke];
}
static NSImage *smallIcon(NSImage *original) {
    if(!original)return nil;
    NSImage *thumb=[[NSImage alloc] initWithSize:NSMakeSize(32,32)];
    [thumb lockFocus];[original drawInRect:NSMakeRect(0,0,32,32)];[thumb unlockFocus];
    return thumb;
}
@interface LandmarkView : NSView
@property(weak) Habitat *habitat;
@property NSPoint lastMouse;
@end
@implementation LandmarkView
- (BOOL)acceptsFirstMouse:(NSEvent *)event {return YES;}
- (void)mouseDown:(NSEvent *)event {self.lastMouse=NSEvent.mouseLocation;}
- (void)mouseDragged:(NSEvent *)event {
    if(self.habitat.kind!=2)return;
    NSPoint m=NSEvent.mouseLocation;
    [self.habitat relocate:NSMakePoint(m.x-self.lastMouse.x,m.y-self.lastMouse.y)];self.lastMouse=m;
}
- (void)drawRect:(NSRect)rect {
    Habitat *h=self.habitat;
    NSColor *tan=[NSColor colorWithSRGBRed:.57 green:.44 blue:.32 alpha:1];
    if(h.kind==0) {
        if(h.phase==FindBone && !h.buried) {
            NSColor *c=[NSColor colorWithSRGBRed:.95 green:.88 blue:.72 alpha:1];
            stroke(NSMakePoint(24,16),NSMakePoint(34,19),4,c);
            for(int i=0;i<2;i++){oval(NSMakeRect(21+i*10,15+i*3,5,4),c);oval(NSMakeRect(22+i*10,12+i*3,4,5),c);}
        } else {oval(NSMakeRect(21,14,18,4),tan);}
    } else if(h.kind==2) {
        oval(NSMakeRect(9,9,42,13),tan);
        oval(NSMakeRect(13,13,35,8),[NSColor colorWithWhite:.22 alpha:1]);
        for(NSUInteger i=0;i<h.pieces.count;i++) {
            CGFloat x=12+(i*13)%31,y=10+(i*5)%8;
            [h.pieces[i] drawInRect:NSMakeRect(x,y,10,10)];
        }
        for(int i=0;i<5;i++)stroke(NSMakePoint(10+i*6,12+(i%2)*2),NSMakePoint(22+i*6,10+i%3),1.7,tan);
    } else if(h.kind==3) {
        double k=h.phase==ScratchBurrow&&!h.hole?clamp(h.elapsed/1.4,0,1):1;
        oval(NSMakeRect(30-16*k,16-8*k,32*k,16*k),tan);
        oval(NSMakeRect(30-13*k,16-5*k,26*k,11*k),[NSColor colorWithWhite:.16 alpha:1]);
    }
}
@end
@implementation Habitat
- (NSString *)actionName {
    switch(self.kind){
        case 0:return self.buried?label(@"Dig up the bone",@"挖回骨头"):label(@"Bury a bone",@"刨坑埋骨头");
        case 1:return label(@"Nap under an icon",@"躲到图标下睡觉");
        case 2:return self.pieces.count>=4?label(@"Rest in the nest",@"回窝休息"):label(@"Gather nesting material",@"叼材料筑巢");
        default:return self.hole?label(@"Visit the burrow",@"钻进洞里"):label(@"Dig a burrow",@"去角落打洞");
    }
}
- (NSScreen *)screen {
    for(NSScreen *s in NSScreen.screens) if([s.deviceDescription[@"NSScreenNumber"] isEqual:self.displayID])return s;
    NSRect f=self.pet.overlay.frame; return screenAt(NSMakePoint(NSMidX(f),NSMidY(f)));
}
- (NSPoint)site {
    NSRect a=self.screen.visibleFrame;
    return NSMakePoint(NSMinX(a)+self.relativeSite.x*MAX(0,a.size.width-120),NSMinY(a)+self.relativeSite.y*MAX(0,a.size.height-90));
}
- (void)chooseSite {
    NSRect f=self.pet.overlay.frame;NSScreen *s=screenAt(NSMakePoint(NSMidX(f),NSMidY(f)));
    self.displayID=s.deviceDescription[@"NSScreenNumber"];
    self.relativeSite=self.kind==3?NSMakePoint(randomUnit()<.5?0:1,randomUnit()<.5?.04:.94):
                                  NSMakePoint(.12+.76*randomUnit(),.16+.68*randomUnit());
    self.located=YES;
}
- (void)relocate:(NSPoint)delta {
    if(!self.located)return;
    NSRect a=self.screen.visibleFrame;
    self.relativeSite=NSMakePoint(clamp(self.relativeSite.x+delta.x/MAX(1,a.size.width-120),0,1),
                                  clamp(self.relativeSite.y+delta.y/MAX(1,a.size.height-90),0,1));
    if(self.phase==CarryMaterial||self.phase==ReturnToNest) self.pet.target=self.site;
    if(self.phase==WeaveNest||self.phase==Roost) [self.pet.overlay setFrameOrigin:self.site];
    [self refresh]; [self saveProgress];
}
- (void)refresh {
    BOOL show=self.buried||self.hole||(self.kind==2&&self.pieces.count)||self.phase==ScratchBurrow||self.phase==FindBone;
    if(!self.pet || !show || [habDefaults() boolForKey:habKey(@"deny",self.kind)]){
        [self.landmark orderOut:nil];return;
    }
    if(!self.landmark) {
        self.landmark=panel(NSMakeSize(60,32));
        LandmarkView *v=[[LandmarkView alloc] initWithFrame:NSMakeRect(0,0,60,32)];
        v.habitat=self; self.landmark.contentView=v;
        self.landmark.ignoresMouseEvents=self.kind!=2;
    }
    NSPoint site=self.phase==FindBone?self.sourcePoint:self.site;
    CGFloat dx=self.kind==0?(self.phase==FindBone?88:87.5):self.kind==3?(self.relativeSite.x<.5?6:114):60;
    [self.landmark setFrameOrigin:NSMakePoint(site.x+dx-30,site.y+29-16)];
    [self.landmark.contentView setNeedsDisplay:YES];
    if(!self.landmark.visible) [self.landmark orderWindow:NSWindowBelow relativeTo:self.pet.overlay.windowNumber];
}
- (void)cancel {
    if(self.phase!=NoActivity)self.cooldown=32+randomUnit()*48;
    self.phase=NoActivity; self.elapsed=0;self.material=nil;[self refresh];
}
- (void)travel:(HabitatPhase)phase to:(NSPoint)origin {
    self.phase=phase; self.elapsed=0;
    [self.pet goTo:origin];
}
- (void)hold:(HabitatPhase)phase {
    self.phase=phase;self.elapsed=0;self.pet.motion=Rest;self.pet.tile=0;
    [self.pet setNeedsDisplay:YES];[self refresh];
}
- (void)findIcon {
    NSRect a=self.screen.visibleFrame;
    self.sourcePoint=inside(NSMakePoint(NSMinX(a)+a.size.width*(.15+.7*randomUnit()),
                                        NSMinY(a)+a.size.height*(.15+.7*randomUnit())),NSMakeSize(120,90),a);
    NSArray *entries=self.pet.app.finderIcons;
    if(entries.count) {
        NSDictionary *entry=entries[arc4random_uniform((uint32_t)entries.count)];
        NSPoint center=NSMakePoint([entry[@"x"] doubleValue],NSMaxY(NSScreen.screens.firstObject.frame)-[entry[@"y"] doubleValue]);
        if(NSPointInRect(center,a)) {
            self.sourcePoint=inside(NSMakePoint(center.x-80,center.y-40),NSMakeSize(120,90),a);
            NSString *iconPath=entry[@"path"];
            BOOL directory=NO;
            if(self.kind==2 && [NSFileManager.defaultManager fileExistsAtPath:iconPath isDirectory:&directory] && directory && ![NSWorkspace.sharedWorkspace isFilePackageAtPath:iconPath]){
                NSDirectoryEnumerator *children=[NSFileManager.defaultManager enumeratorAtURL:[NSURL fileURLWithPath:iconPath] includingPropertiesForKeys:nil options:NSDirectoryEnumerationSkipsSubdirectoryDescendants|NSDirectoryEnumerationSkipsHiddenFiles errorHandler:nil];
                NSMutableArray *paths=[NSMutableArray array];
                for(NSURL *url in children){[paths addObject:url.path];if(paths.count==32)break;}
                if(paths.count)iconPath=paths[arc4random_uniform((uint32_t)paths.count)];
            }
            self.material=smallIcon([NSWorkspace.sharedWorkspace iconForFile:iconPath]);
        }
    }
    if(!self.material) {
        // Use local app icons when the desktop is empty or Finder access is off.
        NSArray *apps=[NSFileManager.defaultManager contentsOfDirectoryAtPath:@"/System/Applications" error:nil];
        apps=[apps filteredArrayUsingPredicate:[NSPredicate predicateWithFormat:@"SELF ENDSWITH[c] '.app'"]];
        NSString *path=apps.count?[@"/System/Applications" stringByAppendingPathComponent:apps[arc4random_uniform((uint32_t)apps.count)]]:@"/Applications";
        self.material=smallIcon([NSWorkspace.sharedWorkspace iconForFile:path]);
    }
}
- (BOOL)start {
    if(!self.pet||[habDefaults() boolForKey:habKey(@"deny",self.kind)])return NO;
    [self.pet reset];
    if(!self.located || (self.kind==0&&!self.buried) || (self.kind==1&&!self.pieces.count))[self chooseSite];
    // A saved home on another monitor can be reached without walking across a gap.
    NSRect area=self.screen.visibleFrame,frame=self.pet.overlay.frame;
    if(!NSIntersectsRect(area,frame)) [self.pet.overlay setFrameOrigin:inside(frame.origin,frame.size,area)];
    if(self.kind==0) {
        if(self.buried) [self travel:ReturnToBone to:self.site];
        else {
            self.sourcePoint=inside(NSMakePoint(frame.origin.x+(randomUnit()<.5?-105:105),frame.origin.y+36),frame.size,area);
            [self travel:FindBone to:self.sourcePoint];
        }
    } else if(self.kind==1) {
        if(self.pieces.count){self.sourcePoint=self.site;self.material=self.pieces.firstObject;}
        else {
            [self findIcon];
            self.relativeSite=NSMakePoint((self.sourcePoint.x-NSMinX(area))/MAX(1,area.size.width-120),(self.sourcePoint.y-NSMinY(area))/MAX(1,area.size.height-90));
        }
        [self travel:SeekCover to:self.sourcePoint];
    } else if(self.kind==2) {
        if(self.pieces.count>=4) [self travel:ReturnToNest to:self.site];
        else {[self findIcon];[self travel:SeekMaterial to:self.sourcePoint];}
    } else [self travel:SeekBurrow to:self.site];
    [self refresh];return YES;
}
- (BOOL)arrived {
    switch(self.phase){
        case FindBone:[self travel:CarryBone to:self.site];break;
        case CarryBone:[self hold:BuryBone];break;
        case ReturnToBone:[self hold:UnearthBone];break;
        case SeekCover:
            if(!self.pieces.count && self.material){[self.pieces addObject:self.material];[self saveProgress];}
            [self hold:CatUnderCover];break;
        case LeaveCover:[self.pet reset];break;
        case SeekMaterial:[self hold:CollectMaterial];break;
        case CarryMaterial:[self hold:WeaveNest];break;
        case ReturnToNest:[self hold:Roost];break;
        case SeekBurrow:[self hold:self.hole?Dive:ScratchBurrow];break;
        default:return NO;
    }
    [self refresh];return YES;
}
- (BOOL)animate:(double)dt {
    switch(self.phase){
        case BuryBone:case UnearthBone:case EatBone:case CatUnderCover:case CollectMaterial:
        case WeaveNest:case Roost:case ScratchBurrow:case Dive:case InsideBurrow:case Emerge:break;
        default:return NO;
    }
    self.elapsed+=dt;
    switch(self.phase){
        case BuryBone:
            if(self.elapsed>=3.85){self.buried=YES;[self saveProgress];[self.pet reset];}break;
        case UnearthBone:
            if(self.elapsed>=2.1){self.buried=NO;[self saveProgress];[self hold:EatBone];}break;
        case EatBone:if(self.elapsed>=3)[self.pet reset];break;
        case CatUnderCover:
            self.pet.tile=11+((int)(self.elapsed*2)&1);self.pet.direction=0;
            if(self.elapsed>=8){
                NSPoint p=self.sourcePoint; NSRect a=self.screen.visibleFrame;
                p.x+=p.x<NSMidX(a)?-80:80;
                if(fabs(inside(p,self.pet.bounds.size,a).x-self.sourcePoint.x)<30)p.x=self.sourcePoint.x+(p.x<self.sourcePoint.x?90:-90);
                [self travel:LeaveCover to:inside(p,self.pet.bounds.size,a)];
            } break;
        case CollectMaterial:
            self.pet.tile=((int)(self.elapsed*5)&1)?1:2;
            if(self.elapsed>=1.45)[self travel:CarryMaterial to:self.site];break;
        case WeaveNest:
            if(self.elapsed>=1.3){
                if(self.material&&self.pieces.count<4)[self.pieces addObject:self.material];
                [self saveProgress];
                if(self.pieces.count>=4)[self hold:Roost];else [self.pet reset];
            }break;
        case Roost:
            self.pet.tile=11+((int)(self.elapsed*2)&1);
            if(self.elapsed>=5)[self.pet reset];break;
        case ScratchBurrow:
            self.pet.direction=self.relativeSite.x<.5?8:0;
            self.pet.tile=3+((int)(self.elapsed*14)%8);[self refresh];
            if(self.elapsed>=1.4){self.hole=YES;[self saveProgress];[self hold:Dive];}break;
        case Dive:if(self.elapsed>=1.12)[self hold:InsideBurrow];break;
        case InsideBurrow:if(self.elapsed>=1.8)[self hold:Emerge];break;
        case Emerge:if(self.elapsed>=1.12)[self.pet reset];break;
        default:break;
    }
    [self.pet setNeedsDisplay:YES];return YES;
}
- (BOOL)drawInsteadOfPet {
    if(self.phase==InsideBurrow)return YES;
    NSInteger row;double duration;
    switch(self.phase){
        case BuryBone:row=0;duration=3.85;break;
        case UnearthBone:row=1;duration=2.1;break;
        case EatBone:row=2;duration=3;break;
        case Dive:case Emerge:row=3;duration=1.12;break;
        default:return NO;
    }
    double progress=clamp(self.elapsed/duration,0,1);
    if(self.phase==Emerge)progress=1-progress;
    NSRect tile=NSMakeRect((NSInteger)round(progress*47)*96,(3-row)*72,96,72);
    [NSGraphicsContext saveGraphicsState];
    if(row==3&&self.relativeSite.x>.5){
        NSAffineTransform *flip=[NSAffineTransform transform];[flip translateXBy:120 yBy:0];[flip scaleXBy:-1 yBy:1];[flip concat];
    }
    [self.pet.app.activityAtlas drawInRect:self.pet.bounds fromRect:tile operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:NO hints:nil];
    [NSGraphicsContext restoreGraphicsState];return YES;
}
- (void)drawOverPet {
    if(self.phase==CarryBone||self.phase==CarryMaterial||self.phase==WeaveNest) {
        NSPoint mouth=[self.pet mouth],o=self.pet.overlay.frame.origin;
        NSPoint m=NSMakePoint(mouth.x-o.x,mouth.y-o.y);
        if(self.phase==CarryBone) {
            NSColor *ivory=[NSColor colorWithSRGBRed:.96 green:.89 blue:.73 alpha:1];
            stroke(NSMakePoint(m.x-4,m.y-2),NSMakePoint(m.x+5,m.y+1),3.5,ivory);
            oval(NSMakeRect(m.x-7,m.y-4,5,5),ivory);oval(NSMakeRect(m.x+3,m.y-1,5,5),ivory);
        }else [self.material drawInRect:NSMakeRect(m.x-5,m.y-7,12,12)];
    }
    if(self.phase==SeekCover||self.phase==CatUnderCover||self.phase==LeaveCover||self.phase==CollectMaterial){
        NSPoint o=self.pet.overlay.frame.origin,p=self.sourcePoint;
        [self.material drawInRect:NSMakeRect(p.x-o.x+47,p.y-o.y+18,50,50)];
    }
}
- (void)saveProgress {
    NSUserDefaults *d=habDefaults();NSString *key=habKey(@"home",self.kind);
    if(![d boolForKey:habKey(@"keep",self.kind)]){[d removeObjectForKey:key];return;}
    if(!self.located)return;
    NSMutableArray *images=[NSMutableArray array];
    for(NSImage *image in self.pieces)if(image.TIFFRepresentation)[images addObject:image.TIFFRepresentation];
    [d setObject:@{@"x":@(self.relativeSite.x),@"y":@(self.relativeSite.y),@"display":self.displayID?:@0,
        @"buried":@(self.buried),@"hole":@(self.hole),@"pieces":images} forKey:key];
}
- (void)loadProgress {
    NSUserDefaults *d=habDefaults();
    NSDictionary *state=[d dictionaryForKey:habKey(@"home",self.kind)];
    if(!state||![d boolForKey:habKey(@"keep",self.kind)])return;
    self.relativeSite=NSMakePoint(clamp([state[@"x"] doubleValue],0,1),clamp([state[@"y"] doubleValue],0,1));self.displayID=state[@"display"];self.located=YES;
    self.buried=[state[@"buried"] boolValue];self.hole=[state[@"hole"] boolValue];
    for(NSData *data in state[@"pieces"]){
        if(![data isKindOfClass:NSData.class]||data.length>65536||self.pieces.count>=4)continue;
        NSImage *image=[[NSImage alloc] initWithData:data];if(image)[self.pieces addObject:image];
    }
}
@end
