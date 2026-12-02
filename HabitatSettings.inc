- (void)readFinder {
    if(self.finderBusy || ![habDefaults() boolForKey:@"useFinder"])return;
    self.finderBusy=YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY,0), ^{
        // Ask Finder for icon positions only. No commands act on the user's files.
        NSString *script=@"const items=Application('Finder').desktop.items; const result=[];"
        "for(let i=0,n=Math.min(items.length,48);i<n;i++){try{const v=items[i],p=v.desktopPosition();"
        "const path=decodeURIComponent(v.url().replace(/^file:\\/\\//,''));"
        "if(path.startsWith('/')&&p.length===2)result.push({path:path,x:p[0],y:p[1]});}catch(e){}} JSON.stringify(result);";
        NSTask *task=[NSTask new];task.executableURL=[NSURL fileURLWithPath:@"/usr/bin/osascript"];
        task.arguments=@[@"-l",@"JavaScript",@"-e",script];
        NSPipe *pipe=[NSPipe pipe];task.standardOutput=pipe;task.standardError=[NSFileHandle fileHandleWithNullDevice];
        NSArray *entries=nil;
        if([task launchAndReturnError:nil]){
            NSData *out=[pipe.fileHandleForReading readDataToEndOfFile];[task waitUntilExit];
            if(task.terminationStatus==0 && out.length && out.length<256000){
                id json=[NSJSONSerialization JSONObjectWithData:out options:0 error:nil];if([json isKindOfClass:NSArray.class])entries=json;
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self.finderBusy=NO;
            self.finderIcons=[habDefaults() boolForKey:@"useFinder"]?entries:nil;
        });
    });
}
- (void)habitatPreference:(NSMenuItem *)sender {
    NSUserDefaults *d=habDefaults();NSString *key=sender.representedObject;
    BOOL value=![d boolForKey:key];[d setBool:value forKey:key];
    Habitat *h=self.habitats[@(sender.tag)];
    if([key isEqual:@"useFinder"]){
        self.finderIcons=nil;if(value)[self readFinder];return;
    }
    if([key hasPrefix:@"keep."]) {
        if(!value)[d removeObjectForKey:habKey(@"home",sender.tag)];
        else [h saveProgress];
    } else {
        if(value && h.phase!=NoActivity)[h.pet reset];
        [h refresh];
    }
}
- (void)addHabitatMenus:(NSMenu *)menu {
    NSMenuItem *group=item(menu,label(@"Animal activities",@"动物专属活动"),nil,NULL);
    NSMenu *settings=[[NSMenu alloc] initWithTitle:group.title];group.submenu=settings;
    NSArray *titles=@[label(@"Keep progress after quitting",@"退出后保留进度"),label(@"Allow special activities",@"允许专属活动")];
    for(int section=0;section<2;section++){
        if(section)[settings addItem:NSMenuItem.separatorItem];
        NSMenuItem *header=item(settings,titles[section],nil,NULL);header.enabled=NO;
        for(NSInteger k=0;k<4;k++){
            NSString *key=habKey(section?@"deny":@"keep",k);
            NSMenuItem *entry=item(settings,petName(k),self,@selector(habitatPreference:));
            entry.representedObject=key;entry.tag=k;entry.indentationLevel=1;
            BOOL value=[habDefaults() boolForKey:key];entry.state=(section?!value:value)?NSControlStateValueOn:NSControlStateValueOff;
        }
    }
    [settings addItem:NSMenuItem.separatorItem];
    NSMenuItem *finder=item(settings,label(@"Use Finder desktop icons",@"使用 Finder 桌面图标"),self,@selector(habitatPreference:));
    finder.representedObject=@"useFinder";finder.state=[habDefaults() boolForKey:@"useFinder"]?NSControlStateValueOn:NSControlStateValueOff;
}
- (void)applicationWillTerminate:(NSNotification *)note {
    for(Habitat *h in self.habitats.allValues)[h saveProgress];
}
