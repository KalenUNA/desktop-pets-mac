#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#import <math.h>
#import <ImageIO/ImageIO.h>

static NSArray<NSString *> *species(void) { return @[@"Dog", @"Cat", @"Crow", @"Rat"]; }
static NSString *label(NSString *en, NSString *zh) {
    NSString *lang = [[NSUserDefaults standardUserDefaults] stringForKey:@"language"] ?: NSLocale.preferredLanguages.firstObject;
    return [lang hasPrefix:@"zh"] ? zh : en;
}
static NSString *petName(NSInteger i) { return label(species()[i], (@[@"小狗", @"小猫", @"乌鸦", @"老鼠"])[i]); }
static double randomUnit(void) { return arc4random_uniform(1000000) / 1000000.; }
static double clamp(double x, double lo, double hi) { return MAX(lo, MIN(x, MAX(lo, hi))); }
static double angleDelta(double a) { return atan2(sin(a), cos(a)); }
static NSPoint inside(NSPoint origin, NSSize size, NSRect area) {
    return NSMakePoint(clamp(origin.x, NSMinX(area), NSMaxX(area)-size.width),
                       clamp(origin.y, NSMinY(area), NSMaxY(area)-size.height));
}
static NSScreen *screenAt(NSPoint point) {
    for (NSScreen *screen in NSScreen.screens) if (NSPointInRect(point,screen.frame)) return screen;
    return NSScreen.mainScreen ?: NSScreen.screens.firstObject;
}
static NSPanel *panel(NSSize size) {
    NSPanel *p = [[NSPanel alloc] initWithContentRect:NSMakeRect(0,0,size.width,size.height)
        styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    p.opaque=NO; p.backgroundColor=NSColor.clearColor; p.hasShadow=NO;
    p.hidesOnDeactivate=NO; p.releasedWhenClosed=NO; p.level=NSFloatingWindowLevel;
    p.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorFullScreenAuxiliary;
    return p;
}
static NSMenuItem *item(NSMenu *menu, NSString *title, id target, SEL action) {
    NSMenuItem *i=[menu addItemWithTitle:title action:action keyEquivalent:@""]; i.target=target; return i;
}
#import "HabitatTypes.h"
@class PetView;
@interface PetsApp : NSObject <NSApplicationDelegate,NSMenuDelegate>
@property(strong) NSMutableDictionary<NSNumber *, PetView *> *pets;
@property(strong) NSMutableSet<NSPanel *> *cards;
@property(strong) NSMutableDictionary<NSString *, NSSound *> *sounds;
@property(strong) NSStatusItem *status;
@property(strong) NSMutableDictionary<NSNumber *,Habitat *> *habitats;
@property(strong) NSImage *activityAtlas;
@property(copy) NSArray<NSDictionary *> *finderIcons;
@property BOOL finderBusy;
- (void)readFinder;
- (NSURL *)resource:(NSString *)file;
@property(strong) NSTimer *timer;
@property double lastTime;
@property(copy) NSURL *dataDirectory;
- (void)play:(NSString *)cue;
- (NSPanel *)cardFor:(PetView *)pet photo:(BOOL)photo;
- (void)drop:(NSPanel *)card;
- (void)toggle:(NSMenuItem *)sender;
@end

@interface CardView : NSView
@property(weak) PetsApp *app;
@property(weak) PetView *carrier;
@property(copy) NSString *message;
@property(strong) NSImage *image;
@property(strong) NSColor *paper;
@property NSPoint grab;
@end

typedef NS_ENUM(NSInteger, Motion) { Rest, Look, Walk, Sleep, Chase, Grip };
@interface PetView : NSView
@property(weak) PetsApp *app;
@property(strong) NSPanel *overlay;
@property(strong) NSImage *atlas;
@property(strong) NSPanel *cargo;
@property(strong) Habitat *habitat;
- (void)goTo:(NSPoint)goal;
- (NSPoint)mouth;
@property NSInteger kind, tile, direction;
@property Motion motion;
@property double yaw,wait,distance,stepDistance,gripAge,pull;
@property NSPoint target,offset,lastCursor;
@property BOOL dragging;
- (void)tick:(double)dt;
- (void)reset;
- (void)nap:(id)sender;
- (void)wander:(id)sender;
- (void)menuAction:(NSMenuItem *)sender;
@end

@implementation CardView
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)drawRect:(NSRect)dirty {
    if (self.image) {
        [self.image drawInRect:self.bounds fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
    } else {
        [self.paper setFill]; NSRectFill(self.bounds);
        [self.message drawAtPoint:NSMakePoint(12,9) withAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:18 weight:NSFontWeightMedium],NSForegroundColorAttributeName:NSColor.blackColor}];
    }
}
- (void)mouseDown:(NSEvent *)event {
    if(event.modifierFlags & NSEventModifierFlagControl) { [self rightMouseDown:event]; return; }
    self.carrier.cargo=nil; self.carrier=nil;
    self.grab=event.locationInWindow;
    if (event.clickCount==2) {
        PetView *nearest=nil; double best=INFINITY;
        for (PetView *pet in self.app.pets.allValues) {
            if (pet.habitat.phase!=NoActivity || pet.cargo || pet.dragging || pet.motion==Grip) continue;
            NSPoint a=pet.overlay.frame.origin,b=self.window.frame.origin;
            double dist=hypot(a.x-b.x,a.y-b.y);
            if (dist<best) { best=dist;nearest=pet; }
        }
        if (nearest) { nearest.cargo=(NSPanel *)self.window; self.carrier=nearest; [nearest wander:nil]; }
    }
}
- (void)mouseDragged:(NSEvent *)event {
    if(self.carrier) return;
    NSPoint m=NSEvent.mouseLocation;
    [self.window setFrameOrigin:inside(NSMakePoint(m.x-self.grab.x,m.y-self.grab.y),self.bounds.size,screenAt(m).visibleFrame)];
}
- (void)rightMouseDown:(NSEvent *)event {
    self.carrier.cargo=nil; self.carrier=nil; [self.app drop:(NSPanel *)self.window];
}
@end

@implementation PetView
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (void)drawRect:(NSRect)dirty {
    [NSGraphicsContext currentContext].imageInterpolation=NSImageInterpolationNone;
    if([self.habitat drawInsteadOfPet])return;
    NSRect source=NSMakeRect(self.direction*96,(12-self.tile)*72,96,72);
    [self.atlas drawInRect:self.bounds fromRect:source operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:NO hints:nil];
    [self.habitat drawOverPet];
}
- (NSPoint)mouth {
    NSRect f=self.overlay.frame;
    return NSMakePoint(NSMidX(f)+cos(self.yaw)*f.size.width*.29,NSMidY(f)-sin(self.yaw)*f.size.height*.21);
}
- (void)leaveCargo {
    if (!self.cargo) return;
    ((CardView *)self.cargo.contentView).carrier=nil; self.cargo=nil;
}
- (void)reset {
    [self.habitat cancel];
    self.motion=Rest; self.wait=1.2+randomUnit()*4; self.tile=0; self.distance=0; self.pull=0;
    [self leaveCargo]; [self setNeedsDisplay:YES];
}
- (void)goTo:(NSPoint)goal {
    self.target=goal; self.motion=Look; self.wait=.45; self.distance=0; self.stepDistance=0;
}
- (void)wander:(id)sender {
    NSRect f=self.overlay.frame;
    NSRect area=screenAt(NSMakePoint(NSMidX(f),NSMidY(f))).visibleFrame;
    double a=randomUnit()*2*M_PI, r=80+randomUnit()*190;
    [self goTo:inside(NSMakePoint(f.origin.x+cos(a)*r,f.origin.y+sin(a)*r*.71), f.size,area)];
}
- (void)nap:(id)sender {
    [self reset]; self.motion=Sleep; self.tile=11; self.wait=7+randomUnit()*10; [self setNeedsDisplay:YES];
}
- (void)fetch:(BOOL)photo {
    [self reset];
    self.cargo=[self.app cardFor:self photo:photo];
    if(self.cargo) [self wander:nil];
}
- (void)startChase {
    [self reset]; self.motion=Chase; self.wait=4.5;
}
- (void)menuAction:(NSMenuItem *)s {
    switch(s.tag) {
        case 0:[self reset];[self wander:nil];break;
        case 1:[self nap:nil];break;
        case 2:[self fetch:NO];break;
        case 3:[self fetch:YES];break;
        case 4:[self startChase];break;
        case 6:[self.habitat start];break;
        case 5:[self.app play:(@[@"Bark",@"Mew",@"Caw",@"Squeak"])[self.kind]];break;
    }
}
- (void)rightMouseDown:(NSEvent *)event {
    [self reset];
    NSMenu *m=[[NSMenu alloc] initWithTitle:petName(self.kind)];
    NSArray *names=@[label(@"Take a walk",@"去散步"),label(@"Nap",@"睡一会儿"),label(@"Bring a note",@"叼张便签"),
        label(@"Bring a photo",@"叼张图片"),label(@"Catch the pointer",@"叼住鼠标"),label(@"Make a sound",@"叫一声")];
    for(NSInteger i=0;i<(NSInteger)names.count;i++) {
        if(i==4 && ![[NSUserDefaults standardUserDefaults] boolForKey:@"tug"]) continue;
        item(m,names[i],self,@selector(menuAction:)).tag=i;
    }
    if(![habDefaults() boolForKey:[NSString stringWithFormat:@"deny.%@",species()[self.kind]]])
        item(m,[self.habitat actionName],self,@selector(menuAction:)).tag=6;
    [NSMenu popUpContextMenu:m withEvent:event forView:self];
}
- (void)mouseDown:(NSEvent *)event {
    if(event.modifierFlags & NSEventModifierFlagControl) { [self rightMouseDown:event]; return; }
    if(![[NSUserDefaults standardUserDefaults] boolForKey:@"drag"])return;
    [self reset]; self.dragging=YES; self.offset=event.locationInWindow;
}
- (void)mouseDragged:(NSEvent *)event {
    if(!self.dragging)return;
    NSPoint m=NSEvent.mouseLocation;
    [self.overlay setFrameOrigin:inside(NSMakePoint(m.x-self.offset.x,m.y-self.offset.y),self.bounds.size,screenAt(m).visibleFrame)];
}
- (void)mouseUp:(NSEvent *)event { self.dragging=NO; }
- (void)tick:(double)dt {
    if(self.dragging) return;
    self.habitat.cooldown=MAX(0,self.habitat.cooldown-dt);
    if([self.habitat animate:dt]) return;
    NSInteger before=self.tile,oldDir=self.direction;
    self.wait-=dt;
    NSRect f=self.overlay.frame;
    NSPoint cursor=NSEvent.mouseLocation;
    if(self.motion==Rest && self.wait<=0) {
        double n=randomUnit();
        if(self.habitat.cooldown<=0 && n<.32 && [self.habitat start]) return;
        if(n<.11) [self nap:nil];
        else if(n<.17 && self.app.cards.count<4) [self fetch:NO];
        else if(n<.21 && [[NSUserDefaults standardUserDefaults] boolForKey:@"tug"] && NSPointInRect(cursor,screenAt(f.origin).frame)) [self startChase];
        else [self wander:nil];
    }
    if(self.motion==Sleep) { self.tile=11+((int)(self.wait*2)&1); if(self.wait<=0) [self reset]; }
    if(self.motion==Chase) {
        NSPoint mouth=[self mouth];
        self.target=NSMakePoint(cursor.x-(mouth.x-f.origin.x),cursor.y-(mouth.y-f.origin.y));
        if(self.wait<=0 || !NSPointInRect(cursor,screenAt(f.origin).frame)) [self reset];
        else if(hypot(cursor.x-mouth.x,cursor.y-mouth.y)<12) {
            self.motion=Grip; self.gripAge=0; self.lastCursor=cursor;
            self.target=inside(NSMakePoint(f.origin.x-cos(self.yaw)*230,f.origin.y+sin(self.yaw)*140),f.size,screenAt(cursor).visibleFrame);
            [self.app play:@"Grab"];
        }
    }
    if(self.motion==Grip) {
        self.gripAge+=dt;
        self.pull=MAX(0,self.pull-180*dt)+hypot(cursor.x-self.lastCursor.x,cursor.y-self.lastCursor.y);
        if(self.gripAge>2.8 || self.pull>95 || CGEventSourceKeyState(kCGEventSourceStateCombinedSessionState,53)) [self reset];
    }
    if(self.motion==Look || self.motion==Walk || self.motion==Chase || self.motion==Grip) {
        double dx=self.target.x-f.origin.x,dy=self.target.y-f.origin.y,len=hypot(dx,dy);
        double heading=atan2(-dy/.707,dx)+(self.motion==Grip?M_PI:0);
        double delta=angleDelta(heading-self.yaw);
        if(self.motion==Look) {
            self.tile=fabs(delta)<.19?0:delta>0?2:1;
            if(self.wait<=0) self.motion=Walk;
        } else if(len<2) {
            if(self.motion!=Chase && ![self.habitat arrived]) [self reset];
        } else {
            self.yaw+=clamp(delta,-4.8*dt,4.8*dt);
            self.direction=((int)llround(self.yaw*8/M_PI)%16+16)%16;
            double speed=self.motion==Chase?155:self.motion==Grip?110:80;
            double distance=MIN(len,speed*dt*(.28+.72*MAX(0,cos(delta))));
            NSPoint point=inside(NSMakePoint(f.origin.x+dx*distance/len,f.origin.y+dy*distance/len),f.size,screenAt(NSMakePoint(NSMidX(f),NSMidY(f))).visibleFrame);
            [self.overlay setFrameOrigin:point];
            self.distance+=distance; self.stepDistance+=distance;
            self.tile=self.distance<8?0:3+((int)((self.distance-8)/4)%8);
            if(self.stepDistance>=22) { self.stepDistance-=22; [self.app play:@"Step"]; }
            if(self.motion==Grip) {
                NSPoint m=[self mouth];
                CGFloat top=NSMaxY(NSScreen.screens.firstObject.frame);
                if(CGWarpMouseCursorPosition(CGPointMake(m.x,top-m.y))!=kCGErrorSuccess) [self reset];
                self.lastCursor=NSEvent.mouseLocation;
            }
        }
    }
    if(self.cargo) {
        NSPoint mouth=[self mouth];NSSize size=self.cargo.frame.size;
        NSPoint anchor=NSMakePoint(mouth.x-(cos(self.yaw)<0?size.width:0),mouth.y-size.height*.8);
        [self.cargo setFrameOrigin:inside(anchor,size,screenAt(mouth).visibleFrame)];
    }
    if(self.habitat.phase!=NoActivity || before!=self.tile || oldDir!=self.direction) [self setNeedsDisplay:YES];
}
@end

#import "Habitats.inc"
#import "HabitatChecks.inc"
@implementation PetsApp
- (NSURL *)resource:(NSString *)file {
    return [NSBundle.mainBundle.resourceURL URLByAppendingPathComponent:file];
}
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    [defaults registerDefaults:@{@"visible":@[@0],@"drag":@YES,@"sound":@YES,@"tug":@NO}];
    self.habitats=[NSMutableDictionary dictionary];
    self.activityAtlas=[[NSImage alloc] initWithContentsOfURL:[self resource:@"Sprites/Activities.png"]]; self.activityAtlas.size=NSMakeSize(48*96,4*72);
    self.pets=[NSMutableDictionary dictionary]; self.cards=[NSMutableSet set]; self.sounds=[NSMutableDictionary dictionary];
    NSURL *support=[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    BOOL smoke=[NSProcessInfo.processInfo.arguments containsObject:@"--smoke-test"];
    if(smoke) support=[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES];
    self.dataDirectory=[support URLByAppendingPathComponent:smoke?NSUUID.UUID.UUIDString:@"Desktop Pets" isDirectory:YES];
    for(NSString *dir in @[@"photos",@"tips"]) {
        NSURL *url=[self.dataDirectory URLByAppendingPathComponent:dir];
        [NSFileManager.defaultManager createDirectoryAtURL:url withIntermediateDirectories:YES attributes:nil error:nil];
    }
    for(NSString *name in @[@"English.txt",@"我的便签.txt"]) {
        NSURL *dst=[[self.dataDirectory URLByAppendingPathComponent:@"tips"] URLByAppendingPathComponent:name];
        if(![NSFileManager.defaultManager fileExistsAtPath:dst.path])
            [NSFileManager.defaultManager copyItemAtURL:[self resource:[@"tips" stringByAppendingPathComponent:name]] toURL:dst error:nil];
    }
    self.status=[NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    NSImage *icon=[[NSImage alloc] initWithContentsOfURL:[self resource:@"crow.png"]];
    icon.size=NSMakeSize(20,20); self.status.button.image=icon;
    if(!icon) self.status.button.title=@"DP";
    self.status.button.toolTip=@"Desktop Pets";
    NSMenu *menu=[[NSMenu alloc] initWithTitle:@"Desktop Pets"];
    menu.delegate=self;self.status.menu=menu;
    for(NSNumber *key in [defaults arrayForKey:@"visible"])
        if([key isKindOfClass:NSNumber.class] && key.integerValue>=0 && key.integerValue<4) [self show:key.integerValue];
    if(!smoke && [habDefaults() boolForKey:@"useFinder"]) [self readFinder];
    if(smoke) [self performSelector:@selector(smokeTest) withObject:nil afterDelay:.1];
}
- (void)smokeTest {
    // Exercise the shipped AppKit surfaces in a real WindowServer session.
    BOOL ok=NSScreen.screens.count>0 && self.status.button.image!=nil;
    for(NSInteger kind=0;kind<4;kind++) {
        [self show:kind];PetView *pet=self.pets[@(kind)];
        if(!pet || !pet.atlas.valid || !pet.overlay.visible) { ok=NO;continue; }
        NSPoint origin=pet.overlay.frame.origin;
        NSRect work=screenAt(origin).visibleFrame;
        double dx=origin.x<NSMidX(work)?80:-80;
        [pet goTo:NSMakePoint(origin.x+dx,origin.y)];
        for(int i=0;i<48;i++) [pet tick:1./30];
        ok=ok && fabs(pet.overlay.frame.origin.x-origin.x)>5;
        [pet nap:nil];[pet tick:.04];ok=ok && pet.tile>=11;
        [pet display];
    }
    PetView *dog=self.pets[@0];
    if(dog) {
        NSPanel *note=[self cardFor:dog photo:NO];ok=ok && note.visible;
        [self drop:note];ok=ok && ![self.cards containsObject:note];
        NSURL *sample=[[self.dataDirectory URLByAppendingPathComponent:@"photos"] URLByAppendingPathComponent:@"sample.png"];
        [NSFileManager.defaultManager copyItemAtURL:[self resource:@"crow.png"] toURL:sample error:nil];
        if([self photo]!=nil) {
            NSPanel *picture=[self cardFor:dog photo:YES];ok=ok && picture.visible;
            [self drop:picture];
        } else ok=NO;
    }
    BOOL habitatOK=habitatChecks(self);
    fprintf(stderr,"Four habitat sequences, retrieval, rest, retention and interruption: %s\n",habitatOK?"PASS":"FAIL");
    ok=ok && habitatOK;
    [self menuNeedsUpdate:self.status.menu];ok=ok && self.status.menu.numberOfItems>=10 && self.cards.count==0;
    [NSFileManager.defaultManager removeItemAtURL:self.dataDirectory error:nil];
    fprintf(stderr,"Desktop Pets native smoke test: %s\n",ok?"PASS":"FAIL");
    exit(ok?0:1);
}
- (void)show:(NSInteger)kind {
    if(self.pets[@(kind)]) return;
    PetView *pet=[[PetView alloc] initWithFrame:NSMakeRect(0,0,120,90)];
    pet.app=self;pet.kind=kind;pet.atlas=[[NSImage alloc] initWithContentsOfURL:[self resource:[NSString stringWithFormat:@"Sprites/%@.png",species()[kind]]]];
    if(!pet.atlas) return;
    pet.atlas.size=NSMakeSize(96*16,72*13);
    pet.overlay=panel(pet.bounds.size); pet.overlay.contentView=pet;
    NSScreen *s=screenAt(NSEvent.mouseLocation); NSRect a=s.visibleFrame;
    NSPoint start=NSMakePoint(NSMidX(a)+(randomUnit()-.5)*a.size.width*.55,NSMidY(a)+(randomUnit()-.5)*a.size.height*.55);
    [pet.overlay setFrameOrigin:inside(start,pet.bounds.size,a)]; [pet reset];[pet.overlay orderFrontRegardless];
    self.pets[@(kind)]=pet;
    Habitat *h=self.habitats[@(kind)];
    if(!h){h=[Habitat new];h.kind=kind;h.pieces=[NSMutableArray array];[h loadProgress];self.habitats[@(kind)]=h;}
    h.pet=pet;pet.habitat=h;h.cooldown=18+randomUnit()*26;[h refresh];
    if(!self.timer) {
        self.lastTime=NSProcessInfo.processInfo.systemUptime;
        self.timer=[NSTimer timerWithTimeInterval:1./24 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
        self.timer.tolerance=.008;
        [NSRunLoop.mainRunLoop addTimer:self.timer forMode:NSRunLoopCommonModes];
    }
}
- (void)tick:(NSTimer *)timer {
    double now=NSProcessInfo.processInfo.systemUptime,dt=clamp(now-self.lastTime,0,.08);self.lastTime=now;
    for(PetView *pet in self.pets.allValues) [pet tick:dt];
}
- (void)toggle:(NSMenuItem *)sender {
    NSNumber *key=@(sender.tag);
    PetView *pet=self.pets[key];
    if(pet) {
        [pet reset];[pet.habitat.landmark orderOut:nil];pet.habitat.pet=nil;[pet.overlay orderOut:nil];pet.overlay.contentView=nil;[pet.overlay close];pet.overlay=nil;
        [self.pets removeObjectForKey:key];
    } else [self show:sender.tag];
    [NSUserDefaults.standardUserDefaults setObject:self.pets.allKeys forKey:@"visible"];
    if(!self.pets.count) { [self.timer invalidate];self.timer=nil; }
}
- (void)applicationDidChangeScreenParameters:(NSNotification *)n {
    for(NSPanel *w in [self.cards.allObjects arrayByAddingObjectsFromArray:[self.pets.allValues valueForKey:@"overlay"]]) {
        NSRect f=w.frame; NSScreen *s=screenAt(NSMakePoint(NSMidX(f),NSMidY(f)));
        if(s) [w setFrameOrigin:inside(f.origin,f.size,s.visibleFrame)];
    }
    for(PetView *p in self.pets.allValues) { [p reset]; [p.habitat refresh]; }
}
- (void)play:(NSString *)cue {
    if(![NSUserDefaults.standardUserDefaults boolForKey:@"sound"])return;
    NSSound *s=self.sounds[cue];
    if(!s) {
        s=[[NSSound alloc] initWithContentsOfURL:[self resource:[NSString stringWithFormat:@"sounds/%@.wav",cue]] byReference:NO];
        if(!s) return;
        s.volume=[cue isEqual:@"Step"]?.17:.45;self.sounds[cue]=s;
    }
    if(!s.playing) [s play];
}
- (NSString *)noteText {
    BOOL chinese=[label(@"en",@"zh") isEqual:@"zh"];
    NSURL *url=[[self.dataDirectory URLByAppendingPathComponent:@"tips"] URLByAppendingPathComponent:chinese?@"我的便签.txt":@"English.txt"];
    NSString *source=[NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:nil];
    NSMutableArray *lines=[NSMutableArray array];
    for(NSString *line in [source componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]) {
        NSString *text=[line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSArray *pair=[text componentsSeparatedByString:@"|"];
        if(pair.count==2) text=pair[chinese?0:1];
        if(text.length) [lines addObject:text];
    }
    return lines.count?lines[arc4random_uniform((uint32_t)lines.count)]:label(@"For you.",@"给你的。");
}
- (NSURL *)photoFolder {
    NSString *path=[NSUserDefaults.standardUserDefaults stringForKey:@"photoFolder"];
    return path?[NSURL fileURLWithPath:path isDirectory:YES]:[self.dataDirectory URLByAppendingPathComponent:@"photos"];
}
- (void)pickFolder:(id)sender {
    [NSApp activateIgnoringOtherApps:YES];
    NSOpenPanel *dialog=NSOpenPanel.openPanel; dialog.canChooseDirectories=YES;dialog.canChooseFiles=NO;dialog.allowsMultipleSelection=NO;
    if([dialog runModal]==NSModalResponseOK) [NSUserDefaults.standardUserDefaults setObject:dialog.URL.path forKey:@"photoFolder"];
}
- (NSImage *)photo {
    NSArray *urls=[NSFileManager.defaultManager contentsOfDirectoryAtURL:[self photoFolder] includingPropertiesForKeys:nil options:NSDirectoryEnumerationSkipsHiddenFiles error:nil];
    NSSet *ext=[NSSet setWithArray:@[@"png",@"jpg",@"jpeg",@"gif",@"heic",@"tif",@"tiff",@"webp"]];
    NSMutableArray *files=[NSMutableArray array];
    for(NSURL *u in urls) if([ext containsObject:u.pathExtension.lowercaseString]) [files addObject:u];
    while(files.count) {
        NSUInteger i=arc4random_uniform((uint32_t)files.count); NSURL *u=files[i];[files removeObjectAtIndex:i];
        CGImageSourceRef src=CGImageSourceCreateWithURL((__bridge CFURLRef)u,NULL);
        if(!src)continue;
        NSDictionary *options=@{(__bridge NSString *)kCGImageSourceCreateThumbnailFromImageAlways:@YES,
            (__bridge NSString *)kCGImageSourceCreateThumbnailWithTransform:@YES,(__bridge NSString *)kCGImageSourceThumbnailMaxPixelSize:@400};
        CGImageRef cg=CGImageSourceCreateThumbnailAtIndex(src,0,(__bridge CFDictionaryRef)options);
        CFRelease(src);
        if(cg) {NSImage *image=[[NSImage alloc] initWithCGImage:cg size:NSZeroSize];CGImageRelease(cg);return image;}
    }
    return nil;
}
- (NSPanel *)cardFor:(PetView *)pet photo:(BOOL)isPhoto {
    CardView *view=[[CardView alloc] init];view.app=self;view.carrier=pet;
    NSSize size;
    if(isPhoto) {
        view.image=[self photo];
        if(!view.image) {
            NSAlert *alert=[[NSAlert alloc] init];alert.messageText=label(@"Choose a folder with pictures",@"请选择含有图片的文件夹");
            [alert addButtonWithTitle:label(@"Choose Folder…",@"选择文件夹…")];[alert addButtonWithTitle:label(@"Cancel",@"取消")];
            [NSApp activateIgnoringOtherApps:YES];
            if([alert runModal]!=NSAlertFirstButtonReturn) return nil;
            [self pickFolder:nil];view.image=[self photo];if(!view.image)return nil;
        }
        NSSize img=view.image.size;double k=MIN(1,190/MAX(1,MAX(img.width,img.height)));
        size=NSMakeSize(MAX(1,img.width*k),MAX(1,img.height*k));
    } else {
        view.message=[self noteText];NSArray *colors=@[[NSColor colorWithSRGBRed:1 green:.92 blue:.59 alpha:1],
            [NSColor colorWithSRGBRed:1 green:.79 blue:.83 alpha:1],[NSColor colorWithSRGBRed:.76 green:.9 blue:.84 alpha:1]];
        view.paper=colors[arc4random_uniform((uint32_t)colors.count)];
        double width=[view.message sizeWithAttributes:@{NSFontAttributeName:[NSFont systemFontOfSize:18 weight:NSFontWeightMedium]}].width;
        size=NSMakeSize(clamp(ceil(width)+24,80,screenAt([pet mouth]).visibleFrame.size.width),40);
    }
    NSPanel *w=panel(size);view.frame=NSMakeRect(0,0,size.width,size.height);w.contentView=view;
    [w setFrameOrigin:inside([pet mouth],size,screenAt([pet mouth]).visibleFrame)];[self.cards addObject:w];
    [w orderFrontRegardless];[pet.overlay orderFrontRegardless];return w;
}
- (void)drop:(NSPanel *)card { [self.cards removeObject:card];[card orderOut:nil];[card close]; }
- (void)setting:(NSMenuItem *)sender {
    NSString *key=sender.representedObject;NSUserDefaults *d=NSUserDefaults.standardUserDefaults;
    [d setBool:![d boolForKey:key] forKey:key];
    if([key isEqual:@"tug"] && ![d boolForKey:key])
        for(PetView *pet in self.pets.allValues) if(pet.motion==Grip || pet.motion==Chase) [pet reset];
}
#import "HabitatSettings.inc"
- (void)language:(id)sender { [NSUserDefaults.standardUserDefaults setObject:label(@"zh",@"en") forKey:@"language"]; }
- (void)openData:(id)sender { [NSWorkspace.sharedWorkspace openURL:self.dataDirectory]; }
- (void)menuNeedsUpdate:(NSMenu *)menu {
    [menu removeAllItems];
    for(NSInteger i=0;i<4;i++) {
        NSMenuItem *v=item(menu,petName(i),self,@selector(toggle:));v.tag=i;v.state=self.pets[@(i)]?NSControlStateValueOn:NSControlStateValueOff;
    }
    [menu addItem:NSMenuItem.separatorItem];
    [self addHabitatMenus:menu];
    NSArray *options=@[@[@"drag",label(@"Drag pets",@"拖动桌宠")],@[@"tug",label(@"Let pets grab the pointer",@"允许桌宠叼鼠标")],@[@"sound",label(@"Sound",@"声音")]];
    for(NSArray *o in options) { NSMenuItem *v=item(menu,o[1],self,@selector(setting:));v.representedObject=o[0];v.state=[NSUserDefaults.standardUserDefaults boolForKey:o[0]]?NSControlStateValueOn:NSControlStateValueOff; }
    item(menu,label(@"Choose photo folder…",@"选择图片文件夹…"),self,@selector(pickFolder:));
    item(menu,label(@"Open photos and notes",@"打开图片与便签目录"),self,@selector(openData:));
    item(menu,label(@"中文",@"English"),self,@selector(language:));
    [menu addItem:NSMenuItem.separatorItem];item(menu,label(@"Quit Desktop Pets",@"退出 Desktop Pets"),NSApp,@selector(terminate:));
}
@end

int main(int argc, const char **argv) {
    @autoreleasepool {
        NSApplication *app=[NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
        __attribute__((objc_precise_lifetime)) PetsApp *delegate=[PetsApp new];
        app.delegate=delegate;
        [app run];
    }
    return 0;
}

