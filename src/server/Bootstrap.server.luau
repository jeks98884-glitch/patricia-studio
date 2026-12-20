--!strict
local Workspace=game:GetService('Workspace')
local Players=game:GetService('Players')
local RS=game:GetService('ReplicatedStorage')
local RunService=game:GetService('RunService')
local Rules=require(RS.CornerShiftShared.ShiftRules)
local Catalog=require(RS.CornerShiftShared.UpgradeCatalog)
local World=require(script.Parent.World)
local ProfileStore=require(script.Parent.ProfileStore)
local map=World.build()
local actors,spawn,stations=map.actors,map.spawn,map.prompts
local freezer,shelf,bus,stopBus=map.indicator,map.stock,map.bus,map.busStop
local hiddenBus=stopBus+Vector3.new(-115,0,0)
local state=Instance.new('Folder'); state.Name='CornerShift'
local feedback=Instance.new('RemoteEvent'); feedback.Name='Feedback'; feedback.Parent=state
local shopOpened=Instance.new('RemoteEvent'); shopOpened.Name='ShopOpened'; shopOpened.Parent=state
local buyUpgrade=Instance.new('RemoteEvent'); buyUpgrade.Name='BuyUpgrade'; buyUpgrade.Parent=state
local desk=stations.Phone.Parent
assert(desk and desk:IsA('BasePart'),'The service-desk prompt must be mounted on a part.')
state:SetAttribute('Persistent',false)
state.Parent=RS
local nextGuest=Instance.new('Highlight'); nextGuest.Name='Next at checkout'; nextGuest.Enabled=false
nextGuest.DepthMode=Enum.HighlightDepthMode.Occluded; nextGuest.FillTransparency=1
nextGuest.OutlineColor=Color3.fromRGB(245,207,133); nextGuest.OutlineTransparency=.19; nextGuest.Parent=actors
local stockParts: {{slot: number, part: BasePart}}={}
for _,m in shelf:GetChildren() do
    local slot=m:GetAttribute('Slot')
    if typeof(slot)=='number' then
        for _,p in m:GetChildren() do
            if p:IsA('BasePart') then table.insert(stockParts,{slot=slot,part=p}) end
        end
    end
end
local V, C, RGB=Vector3.new,CFrame.new,Color3.fromRGB
local gone=V(-12,.36,-27)
local doorway=V(-1.5,.36,-17)
local inside=V(-1.5,.36,-13)
local turn=V(-8,.36,-12.9)
local first=V(-13.8,.36,-11.8)
type Piece={part: Part,offset: Vector3,swing: number?,rot: CFrame?}
type Mood='neutral' | 'happy' | 'angry' | 'worried'
type Customer={name: string,cold: boolean,vip: boolean,quantity: number,pos: Vector3,approach: Vector3,joined: boolean,ready: boolean,readyAt: number,
    leaving: boolean,impatient: boolean,reaction: TextLabel,moods: {[string]: {Part}},patience: number,phase: number,heading: Vector3,path: {Vector3},goal: Vector3?,model: Model,parts: {Piece}}
type Order={time: number,id: number,cold: boolean,vip: boolean,quantity: number}
type Action=(number, Player) -> (string?, boolean)
local s=Rules.new()
local status: 'prep' | 'open' | 'closed'='prep'
local closeAt,busAt,callAt=0,0,0
local busStart: number?=nil
local hasReceipt=false
local eventName='Freezer failure'
local extraAt,inspectionAt,powerUntil=0,0,0
local spillActive=false
local upcoming: 'spill' | 'inspection' | 'power' | 'bulk' | 'none'='none'
local wave: {Order}={}; local line: {Customer}={}; local customers: {Customer}={}
local admitted: {[Player]: boolean}={}; local lobbyCount=0
local hostId: number?=nil
local profile: ProfileStore.Session?=nil
local loading=true
local function checkpoint()
    local current=profile
    if current then
        ProfileStore.save(current,{cash=s.cash,groceries=s.groceries,frozen=s.frozen,day=s.days,
            owned=table.clone(s.owned)},function(saved)
            state:SetAttribute('Persistent',saved)
            if not saved then state:SetAttribute('SaveNotice','Progress could not be saved. This shop is session-only now.') end
        end)
    end
end

local lastStock=-1; local lastPower=''; local wasAlert=false; local joinLimit=4
local duration=128
local function clock() return Workspace:GetServerTimeNow() end
local function news(text: string) state:SetAttribute('Note',text) end
local function stat(k: string,v: string | number | boolean) if state:GetAttribute(k)~=v then state:SetAttribute(k,v) end end
local function publish()
    local waiting=0
    for _,guest in line do
        if guest.joined then waiting+=1 end
    end
    stat('Phase',status); stat('Event',eventName); stat('Crew',lobbyCount); stat('HasReceipt',hasReceipt); stat('Day',s.days); stat('Cash',s.cash); stat('Stock',s.groceries)
    stat('Frozen',s.frozen); stat('Held',s.held); stat('Line',waiting); stat('Served',s.sales)
    if status=='open' then
        local goal=Rules.goal(s.days)
        stat('Goal',goal); stat('Streak',s.streak)
    end
    stat('Left',s.walked); stat('Lost',s.lost); stat('Substitutions',s.substitutions)
    stat('NeedsAttention',status=='open' and (s.power~='cold' or spillActive or powerUntil>0))
    stat('Power',s.power); stat('CloseAt',closeAt); stat('HoldAt',s.holdAt or 0)
    stat('RepairAt',s.repairAt or 0); stat('Tote',s.tote); stat('ShopReady',status=='closed' and not loading)
    for _,entry in Catalog.ordered do
        local owned=s.owned[entry.id]==true
        stat('Owned_'..entry.id,owned)
        stat('Unlocked_'..entry.id,Catalog.unlocked(entry,s.owned,s.days))
    end
    local head=line[1]
    stat('Order',if not head then '' elseif head.ready then head.name..(if head.vip then ' (VIP) wants ' else ' wants ')..(if head.quantity>1 then tostring(head.quantity)..' packs of ' else '')..(head.cold and 'frozen food' or 'groceries')..'.' else head.name..' is walking to checkout…')
    local target=if head and head.ready then head.model else nil
    if nextGuest.Adornee~=target then nextGuest.Adornee=target; nextGuest.Enabled=target~=nil end
    local alert=status=='open' and s.power~='cold'
    if alert~=wasAlert then
        wasAlert=alert; map.fog.Enabled=alert; map.warningLight.Enabled=alert
        map.beacon.Material=if alert then Enum.Material.Neon else Enum.Material.SmoothPlastic
    end
    if s.groceries~=lastStock then
        lastStock=s.groceries
        for _,item in stockParts do
            item.part.Transparency=if item.slot<=s.groceries then 0 else 1
        end
    end
    if s.power~=lastPower then
        lastPower=s.power; freezer.Color=(s.power=='cold') and RGB(130,223,178) or RGB(244,103,66)
    end
    local b,tote,phone=stations.Board,stations.Tote,stations.Phone
    b.Enabled=not loading
    b.ActionText=if status=='prep' then 'Open shop' elseif status=='closed' then 'Open next shift' else 'Check shift'
    tote.ActionText=if s.tote then 'Check tote' else 'Stage tote ($7)'
    phone.ActionText=if status=='closed' then 'Browse upgrades' else 'Call technician ($15)'
    stations.Freezer.ActionText=if s.power=='cold' then 'Inspect freezer' else 'Transfer frozen stock'
    stations.Register.HoldDuration=if s.owned.express then .2 else .38
    stations.Register.ActionText=if powerUntil>0 then 'Register offline' elseif head and head.ready then 'Hand over order' else 'Check register'
    stations.PickGrocery.Enabled=status=='open' and not loading; stations.PickFrozen.Enabled=status=='open' and not loading
    stations.Mop.Enabled=spillActive and status=='open'
    stations.Breaker.Enabled=powerUntil>0 and status=='open'
end
local names={'Maya','Jordan','Sam','Alex','Casey','Riley','Avery','Morgan','Drew','Quinn','Jamie','Taylor'}
local jackets={RGB(170,104,78),RGB(80,117,130),RGB(129,145,90),RGB(106,95,134),RGB(155,112,89)}
local complexions={RGB(210,158,122),RGB(149,104,83),RGB(221,175,143),RGB(118,80,68)}
local function figure(index: number,pos: Vector3,name: string,crew: Color3?): (Model,{Piece},TextLabel,{[string]: {Part}})
    local m=Instance.new('Model'); m.Name=name
    local function piece(label: string,z: Vector3,offset: Vector3,col: Color3,shape: Enum.PartType?): Piece
        local p=Instance.new('Part'); p.Name=label; p.Anchored=true; p.Size=z; p.CFrame=C(pos+offset)
        p.Color=col; p.Material=Enum.Material.SmoothPlastic; p.CanCollide=false; p.CanQuery=false; p.CanTouch=false; p.CastShadow=false
        p.TopSurface=Enum.SurfaceType.Smooth; p.BottomSurface=Enum.SurfaceType.Smooth
        if shape then p.Shape=shape end
        p.Parent=m; return {part=p,offset=offset,swing=nil,rot=nil}
    end
    local skin=complexions[index%#complexions+1]; local coat=jackets[index%#jackets+1]
    local trousers={RGB(43,48,54),RGB(55,69,92),RGB(84,74,58)}
    local hairColors={RGB(55,40,31),RGB(130,84,55),RGB(32,29,27),RGB(168,124,71)}
    local dark=trousers[index%#trousers+1]; local hair=hairColors[(index-1)%#hairColors+1]
    local list: {Piece}={}
    local style=(index-1)%5
    local width=if style==0 then .93 elseif style==3 then 1.08 else 1
    local height=if style==1 then .94 elseif style==4 then 1.03 else 1
    local lining=coat:Lerp(RGB(36,44,52),.32)
    local function add(label: string,size: Vector3,offset: Vector3,color: Color3,shape: Enum.PartType?,swing: number?): Piece
        local a=piece(label,V(size.X*width,size.Y*height,size.Z),V(offset.X*width,offset.Y*height,offset.Z),color,shape)
        a.swing=swing
        table.insert(list,a)
        return a
    end
    add(if style==0 then 'Canvas workwear' elseif style==3 then 'Padded jacket' else 'Zip jacket',V(1.56,1.55,.78),V(0,2.9,0),coat)
    if crew then
        add('Apron',V(1.2,1.25,.1),V(0,2.72,-.42),crew)
        add('Apron strap',V(1.58,.1,.82),V(0,3.45,0),crew)
    end
    add('Zip',V(.067,1.16,.047),V(0,2.95,-.398),RGB(198,187,152))
    add('Collar',V(.72,.23,.65),V(0,3.67,-.02),lining,Enum.PartType.Ball)
    if style==0 or style==2 then
        add('Chest pocket',V(.35,.29,.045),V(.43,3.14,-.397),lining)
    elseif style==3 then
        for _,y in {2.61,3.11} do add('Jacket seam',V(1.49,.027,.027),V(0,y,-.398),lining) end
    end
    local head=add('Head',V(.91,1.06,.89),V(0,4.35,0),skin,Enum.PartType.Ball)
    local moods: {[string]: {Part}}={neutral={},happy={},angry={},worried={}}
    local function expr(mood: Mood,label: string,size: Vector3,offset: Vector3,color: Color3,shape: Enum.PartType?,rot: CFrame?): Piece
        local a=add(label,size,offset,color,shape)
        a.rot=rot
        if mood~='neutral' then a.part.Transparency=1 end
        table.insert(moods[mood],a.part)
        return a
    end
    local cheek=skin:Lerp(RGB(214,104,98),.34)
    local lip=skin:Lerp(RGB(120,52,52),.62)
    local ink=RGB(38,30,28)
    add('Nose bridge',V(.12,.2,.1),V(0,4.38,-.43),skin:Lerp(RGB(170,99,81),.08),Enum.PartType.Ball)
    add('Nose tip',V(.17,.15,.13),V(0,4.28,-.45),skin:Lerp(RGB(170,99,81),.2),Enum.PartType.Ball)
    for _,d in {-1,1} do
        add('Nostril',V(.04,.035,.03),V(d*.045,4.245,-.505),ink:Lerp(skin,.45),Enum.PartType.Ball)
        add('Ear',V(.12,.25,.15),V(d*.46,4.33,.02),skin,Enum.PartType.Ball)
        add('Cheek',V(.2,.12,.07),V(d*.25,4.21,-.38),cheek,Enum.PartType.Ball)
        -- Eye: sclera, iris, pupil, a catch-light and a skin-toned upper lid.
        add('Eye white',V(.17,.17,.11),V(d*.158,4.41,-.395),RGB(244,240,230),Enum.PartType.Ball)
        add('Iris',V(.105,.115,.07),V(d*.158,4.41,-.443),complexions[(index*2)%#complexions+1]:Lerp(RGB(60,92,74),.6),Enum.PartType.Ball)
        add('Pupil',V(.058,.066,.05),V(d*.158,4.41,-.468),ink,Enum.PartType.Ball)
        add('Catch light',V(.026,.026,.02),V(d*.158+.026,4.44,-.489),RGB(255,255,255),Enum.PartType.Ball)
        add('Upper lid',V(.185,.07,.12),V(d*.158,4.485,-.39),skin:Lerp(RGB(90,50,40),.12),Enum.PartType.Ball)
        add('Lower lash line',V(.15,.016,.05),V(d*.158,4.335,-.43),skin:Lerp(RGB(90,50,40),.28),Enum.PartType.Ball)
        expr('neutral','Eyebrow',V(.15,.034,.045),V(d*.158,4.545,-.395),hair,Enum.PartType.Ball)
        expr('happy','Raised eyebrow',V(.15,.034,.045),V(d*.158,4.57,-.39),hair,Enum.PartType.Ball,CFrame.Angles(0,0,math.rad(-d*7)))
        expr('angry','Angry eyebrow',V(.17,.045,.05),V(d*.15,4.53,-.4),hair,Enum.PartType.Ball,CFrame.Angles(0,0,math.rad(d*24)))
        expr('worried','Worried eyebrow',V(.15,.036,.045),V(d*.158,4.56,-.392),hair,Enum.PartType.Ball,CFrame.Angles(0,0,math.rad(-d*18)))
    end
    expr('neutral','Mouth',V(.17,.034,.046),V(0,4.15,-.412),lip,Enum.PartType.Ball)
    for i,x in {-.12,-.06,0,.06,.12} do
        local y={4.205,4.165,4.145,4.165,4.205}
        expr('happy','Smile',V(.062,.045,.05),V(x,y[i],-.404),lip,Enum.PartType.Ball)
    end
    expr('happy','Teeth',V(.15,.03,.04),V(0,4.17,-.412),RGB(246,242,232),Enum.PartType.Ball)
    for i,x in {-.11,-.055,0,.055,.11} do
        local y={4.11,4.14,4.155,4.14,4.11}
        expr('angry','Frown',V(.06,.04,.05),V(x,y[i],-.405),lip,Enum.PartType.Ball)
    end
    expr('worried','Wobbly mouth',V(.12,.04,.046),V(0,4.14,-.412),lip,Enum.PartType.Ball,CFrame.Angles(0,0,math.rad(6)))
    expr('worried','Worried mouth corner',V(.045,.04,.045),V(.075,4.165,-.405),lip,Enum.PartType.Ball)
    local hairStyle=(index-1)%4
    if hairStyle==1 then
        add('Canvas cap',V(1.02,.37,.95),V(0,4.74,.028),lining,Enum.PartType.Ball)
        add('Cap bill',V(.79,.088,.48),V(0,4.65,-.414),lining,Enum.PartType.Ball)
    elseif hairStyle==3 then
        add('Knit beanie',V(.96,.53,.93),V(0,4.72,.028),lining,Enum.PartType.Ball)
        add('Knit band',V(.98,.105,.91),V(0,4.59,.04),coat,Enum.PartType.Ball)
    else
        add('Hair',V(.95,.55,.90),V(0,4.66,.059),hair,Enum.PartType.Ball)
        if hairStyle==0 then
            add('Side swept fringe',V(.52,.23,.30),V(-.14,4.64,-.31),hair,Enum.PartType.Ball)
        else
            add('Hair bun',V(.42,.48,.43),V(0,4.68,.485),hair,Enum.PartType.Ball)
        end
    end
    if crew then add('Long hair',V(.92,1.3,.34),V(0,4.1,.43),hair,Enum.PartType.Ball) end
    local basket=index%3==1 and not crew
    if basket then
        local bin=RGB(47,103,100)
        add('Basket base',V(.72,.13,.61),V(1.06,1.73,-.17),bin,nil,-1)
        for _,d in {-1,1} do
            add('Basket rim',V(.76,.28,.075),V(1.06,1.91,-.17+d*.30),bin,nil,-1)
        end
        add('Basket grip',V(.65,.07,.09),V(1.06,2.12,-.17),RGB(161,170,154),nil,-1)
    end
    for _,d in {-1,1} do
        add('Sleeve',V(.34,1.20,.52),V(d*.94,2.96,0),coat,nil,-d)
        add('Hand',V(.278,.28,.29),V(d*.94,2.25,0),skin,Enum.PartType.Ball,-d)
        add('Trousers',V(.65,1.67,.71),V(d*.36,1.28,0),dark,nil,d)
        add('Shoe',V(.66,.397,.83),V(d*.36,.2475,-.13),lining,nil,d)
        add('Sole',V(.66,.067,.86),V(d*.36,.034,-.13),RGB(198,185,157),nil,d)
    end
    local g=Instance.new('BillboardGui'); g.AlwaysOnTop=false; g.Size=UDim2.fromOffset(116,23)
    g.StudsOffset=V(0,.78,0); g.MaxDistance=22; g.Parent=head.part
    local t=Instance.new('TextLabel'); t.Size=UDim2.fromScale(1,1); t.BackgroundTransparency=.22
    t.BackgroundColor3=RGB(28,39,45); t.TextColor3=RGB(247,226,192); t.Font=Enum.Font.GothamMedium; t.TextSize=13
    t.Text=name; t.Parent=g
    local corner=Instance.new('UICorner'); corner.CornerRadius=UDim.new(0,6); corner.Parent=t
    local bubble=Instance.new('BillboardGui'); bubble.Name='Customer reaction'; bubble.Size=UDim2.fromOffset(150,28)
    bubble.StudsOffset=V(0,1.46,0); bubble.MaxDistance=27; bubble.Parent=head.part
    local reaction=Instance.new('TextLabel'); reaction.Size=UDim2.fromScale(1,1); reaction.Visible=false
    reaction.BackgroundColor3=RGB(28,39,45); reaction.BackgroundTransparency=.15
    reaction.Font=Enum.Font.GothamBold; reaction.TextSize=14; reaction.Parent=bubble
    local bubbleCorner=Instance.new('UICorner'); bubbleCorner.CornerRadius=UDim.new(0,7); bubbleCorner.Parent=reaction
    m.Parent=actors
    return m,list,reaction,moods
end
local function route(n: Customer,path: {Vector3})
    n.path=table.clone(path); n.ready=false
end
local function slot(i: number) return first+V((i-1)*2.55,0,-math.min(i-1,3)*.32) end
local function arrange()
    for i,n in line do
        local goal=slot(i)
        if n.goal~=goal then
            n.goal=goal
            if n.joined then route(n,{goal}) else route(n,{n.approach,doorway,inside,turn,goal}) end
        end
    end
end
local function exit(n: Customer)
    n.leaving=true; route(n,{turn,inside,doorway,V(-1.5,.36,-24),gone})
end
local function removeLine(i: number)
    local n=table.remove(line,i)
    if n then exit(n); arrange() end
end
local function admit(order: Order,now: number)
    local name=names[(order.id-1)%#names+1]
    local pos=gone+V((order.id%2)*1.5,0,0)
    local model,parts,reaction,moods=figure(order.id,pos,name)
    local n: Customer={name=name,cold=order.cold,vip=order.vip,quantity=order.quantity,pos=pos,approach=V(-1.5,.36,-25.6),
        joined=false,ready=false,readyAt=0,leaving=false,impatient=false,reaction=reaction,moods=moods,patience=now+(if lobbyCount>1 then 33 else 43)+(if s.owned.express then 10 else 0),
        phase=0,heading=V(0,0,1),path={},goal=nil,model=model,parts=parts}
    table.insert(customers,n); table.insert(line,n); arrange()
end
local function pose(n: Customer,moving: boolean)
    local frame=CFrame.lookAt(n.pos,n.pos+n.heading)
    for _,p in n.parts do
        local stride=if moving then math.sin(n.phase)*(p.swing or 0)*.22 else 0
        p.part.CFrame=frame*C(p.offset+V(0,math.abs(stride)*.21,stride))*(p.rot or CFrame.identity)
    end
end
local function stepActors(dt: number)
    for i=#customers,1,-1 do
        local n=customers[i]; local goal=n.path[1]
        if goal then
            local delta=goal-n.pos; local dist=delta.Magnitude
            if dist<6.9*dt+.015 then
                n.pos=goal; table.remove(n.path,1)
                if goal==turn and not n.leaving then n.joined=true end
                if #n.path==0 and not n.leaving then
                    n.ready=true; n.readyAt=clock(); n.joined=true; if n.name:find('·')==nil then n.heading=V(0,0,1) end
                end
            else
                n.heading=delta.Unit; n.pos+=n.heading*6.9*dt; n.phase+=dt*11
            end
            pose(n,#n.path>0)
        elseif n.leaving then
            n.model:Destroy(); table.remove(customers,i)
        end
    end
end
local function start()
    if status=='closed' then Rules.nextDay(s) end
    s.startCash=s.cash
    hasReceipt=false; status='open'; local now=clock(); closeAt=now+duration; busAt=now+33; callAt=busAt
    busStart=nil; bus:PivotTo(hiddenBus); table.clear(wave)
    eventName=if s.days%3==2 then 'Double bus rush' elseif s.days%3==0 then 'Cold order rush' else 'Freezer failure'
    extraAt=0; inspectionAt=0; powerUntil=0; spillActive=false
    map.spill.Transparency=1; map.breakerLamp.Color=RGB(132,221,178)
    local rotation=(s.days-4)%4
    upcoming=if s.days<4 then 'none' elseif rotation==0 then 'spill' elseif rotation==1 then 'inspection' elseif rotation==2 then 'power' else 'bulk'
    if upcoming~='none' then
        eventName=if upcoming=='spill' then 'Spill risk' elseif upcoming=='inspection' then 'Inspection day' elseif upcoming=='power' then 'Power cut' else 'Bulk order'
        extraAt=now+71
    end
    local id=0; local count=math.clamp(lobbyCount,1,4)
    local function schedule(sec: number,cold: boolean,vip: boolean?,quantity: number?)
        id+=1; table.insert(wave,{time=now+sec,id=id,cold=cold,vip=vip==true,quantity=quantity or 1})
    end
    schedule(2,false,s.owned.vip); schedule(14,true); schedule(24,false)
    for i=1,count+2+(if s.days%3==2 then 3 else 0) do
        schedule(39+(i-1)*(if count==1 then 4.5 else 3),s.days%3==0 or i%3~=0)
    end
    schedule(77,false,nil,if upcoming=='bulk' then 3 else 1); schedule(88,true); schedule(101,false)
    if s.owned.marketing then schedule(105,false); schedule(110,true) end
    news('Shop open. Use the checkout when a customer reaches the counter.'); publish()
end
local function setMood(n: Customer,mood: Mood)
    for name,list in n.moods do
        for _,part in list do part.Transparency=if name==mood then 0 else 1 end
    end
end
local function react(n: Customer,text: string,color: Color3,mood: Mood?)
    if mood then setMood(n,mood) end
    n.reaction.Text=text; n.reaction.TextColor3=color; n.reaction.Visible=true
end
type Carry={cold: boolean,count: number,part: Part?}
local carrying: {[Player]: Carry}={}
local function carryLabel(p: Player)
    local c=carrying[p]
    p:SetAttribute('Carry',if c and c.count>0 then ('%d %s'):format(c.count,if c.cold then 'frozen' else 'groceries') else '')
end
local function showCarry(p: Player,c: Carry)
    local old=c.part; if old then old:Destroy(); c.part=nil end
    local char=p.Character; local root=if char then char:FindFirstChild('HumanoidRootPart') else nil
    if not char or not root or not root:IsA('BasePart') or c.count<=0 then return end
    local box=Instance.new('Part'); box.Name='Carried order'; box.Size=V(1.5,.45+.4*c.count,1.05)
    box.Color=if c.cold then RGB(163,208,226) else RGB(196,148,92); box.Material=Enum.Material.SmoothPlastic
    box.CanCollide=false; box.CanQuery=false; box.CanTouch=false; box.Massless=true; box.Anchored=false
    box.CFrame=root.CFrame*C(0,.2,-1.55)
    local weld=Instance.new('WeldConstraint'); weld.Part0=root; weld.Part1=box; weld.Parent=box
    box.Parent=char; c.part=box
end
local function releaseCarry(p: Player)
    local c=carrying[p]
    if not c then return end
    if c.count>0 and status=='open' then
        if c.cold then s.frozen+=c.count else s.groceries+=c.count end
    end
    local old=c.part; if old then old:Destroy() end
    carrying[p]=nil
    if p.Parent then carryLabel(p) end
end
local function complete(n: Customer,price: number)
    react(n,('Thanks!  +$%d'):format(price),RGB(153,232,185),'happy')
    removeLine(1)
end
local function register(p: Player): (string, boolean)
    if status~='open' then return 'The shop is closed.',false end
    if powerUntil>0 then return 'Register has no power. Reset the breaker by deliveries.',false end
    local n=line[1]
    if not n or not n.ready then return 'Nobody is at the register yet.',false end
    local c=carrying[p]
    if not c or c.count<=0 then return 'Pick up the order first: groceries from the aisle, frozen from the freezer.',false end
    local sold,text,price=Rules.give(s,n.cold,c.cold,c.count,n.vip,n.quantity)
    if sold and price then
        c.count-=n.quantity; showCarry(p,c); carryLabel(p)
        complete(n,price)
    end
    return text,sold
end
local lastAction: {[Player]: number}={}
local lastPurchase: {[Player]: number}={}
local function canReach(p: Player,station: BasePart,distance: number): boolean
    local char=p.Character
    if not char then return false end
    local root=char:FindFirstChild('HumanoidRootPart'); local hum=char:FindFirstChildOfClass('Humanoid')
    if not root or not root:IsA('BasePart') or not hum or hum.Health<=0 then return false end
    local offset=station.Position-root.Position
    if not (offset.Magnitude<=distance) then return false end
    local ray=RaycastParams.new(); ray.FilterType=Enum.RaycastFilterType.Exclude
    ray.FilterDescendantsInstances={char}
    local hit=Workspace:Raycast(root.Position,offset,ray)
    return hit==nil or hit.Instance==station
end
local function bindPrompt(prompt: ProximityPrompt,fn: Action)
    local station=prompt.Parent
    assert(station and station:IsA('BasePart'),'Every station prompt must be mounted on a part.')
    prompt.Triggered:Connect(function(p: Player)
        if loading or not admitted[p] or not prompt.Enabled or not canReach(p,station,10.25) then return end
        local now=clock()
        if now-(lastAction[p] or -math.huge)<.45 then return end
        lastAction[p]=now
        local text,success=fn(now,p)
        if text then feedback:FireClient(p,text,success,status,s.days) end
        publish()
    end)
end
local function bind(name: string,fn: Action) bindPrompt(stations[name],fn) end
bind('Board',function(_now: number,_p: Player): (string?, boolean)
    if status~='open' then
        start()
        return nil,true
    end
    return 'Finish the rush before closing. The receipt appears automatically.',false
end)
bind('Register',function(_now,p) return register(p) end)
local function pickup(cold: boolean): Action
    return function(_now,p)
        if status~='open' then return 'Open the shop first.',false end
        local c=carrying[p]
        local have=if c then c.count else 0
        if c and have>0 and c.cold~=cold then return 'Your hands are full with the other kind of order. Hand it over first.',false end
        if have>=3 then return 'You can carry 3 packs at most. Hand something over first.',false end
        local text,ok,n=Rules.take(s,cold,if s.owned.cart then 3-have else 1)
        if not ok then return text,false end
        local mine: Carry=c or {cold=cold,count=0,part=nil}
        mine.cold=cold; mine.count+=n; carrying[p]=mine; showCarry(p,mine); carryLabel(p)
        return ('%s You carry %d.'):format(text,mine.count),true
    end
end
bind('PickGrocery',pickup(false))
bind('PickFrozen',pickup(true))
bind('Stock',function(_now,_p) if status=='closed' then return 'Restock after opening the next shift.',false end; return Rules.restock(s) end)
bind('Tote',function(_now,_p) if status=='closed' then return 'Stage a tote after opening the next shift.',false end; return Rules.tote(s) end)
bind('Phone',function(now,p)
    if status=='closed' then
        shopOpened:FireClient(p)
        return nil,true
    end
    return Rules.call(s,now)
end)
bind('Freezer',function(_now,_p) return Rules.transfer(s) end)
local function clearSpill()
    spillActive=false; map.spill.Transparency=1
end
local function circuitOn(on: boolean)
    map.breakerLamp.Color=if on then RGB(132,221,178) else RGB(244,103,66)
    for _,fixture in map.circuit do
        fixture.light.Enabled=on
        fixture.strip.Material=if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
    end
end
local function restorePower()
    if powerUntil<=0 then return end
    powerUntil=0; circuitOn(true)
end
bind('Mop',function(_now,_p)
    if status~='open' or not spillActive then return 'The floor is clear.',false end
    clearSpill(); news('Spill cleaned. The aisle is safe again.')
    return 'Floor mopped.',true
end)
bind('Breaker',function(_now,_p)
    if status~='open' or powerUntil<=0 then return 'Power is already on.',false end
    restorePower(); news('Breaker reset. Checkout is back online.')
    return 'Power restored.',true
end)
type Staff={member: Customer,home: Vector3,busyUntil: number,pending: number,task: number}
local crewDefs: {[string]: {name: string,index: number,home: Vector3,apron: Color3,facing: Vector3}}={
    cashier={name='Lena · cashier',index=3,home=V(-12.5,.36,-5.2),apron=RGB(70,120,168),facing=V(0,0,-1)},
    stocker={name='Sofia · stocker',index=7,home=V(8,.36,7.5),apron=RGB(196,120,64),facing=V(0,0,1)},
    cleaner={name='Mia · cleaner',index=11,home=V(10.5,.36,2.5),apron=RGB(90,150,110),facing=V(0,0,1)},
}
local crew: {[string]: Staff}={}
local function syncCrew(now: number)
    for id,def in crewDefs do
        if s.owned[id] and not crew[id] then
            local model,parts,reaction,moods=figure(def.index,def.home,def.name,def.apron)
            local member: Customer={name=def.name,cold=false,vip=false,quantity=1,pos=def.home,approach=def.home,joined=true,ready=true,readyAt=0,
                leaving=false,impatient=false,reaction=reaction,moods=moods,patience=math.huge,phase=0,heading=def.facing,path={},goal=nil,model=model,parts=parts}
            table.insert(customers,member); pose(member,false)
            crew[id]={member=member,home=def.home,busyUntil=now+3,pending=0,task=0}
        end
    end
end
local function say(st: Staff,text: string)
    react(st.member,text,RGB(153,232,185),'happy')
    task.delay(2.2,function() st.member.reaction.Visible=false end)
end
local function crewTick(now: number)
    syncCrew(now)
    local lena=crew.cashier
    if lena and now>=lena.busyUntil then
        local head=line[1]
        if head and head.ready and powerUntil<=0 and now>=head.readyAt+6 then
            lena.busyUntil=now+3
            local guest=head.name
            local sold,text,price=Rules.serve(s,head.cold,head.vip,head.quantity)
            if sold and price then
                complete(head,price); say(lena,'On it!'); news(('Lena served %s. %s'):format(guest,text))
            else
                lena.busyUntil=now+5
            end
        end
    end
    local sofia=crew.stocker
    if sofia then
        if sofia.pending>0 and now>=sofia.pending then
            sofia.pending=0
            local text,ok=Rules.restock(s)
            if ok then say(sofia,'Delivery in!'); news('Sofia stocked the shelves. '..text) end
        elseif sofia.pending==0 and now>=sofia.busyUntil and s.groceries<=3 and s.cash>=(if s.owned.shelf then 10 else 12) then
            sofia.pending=now+4.5; sofia.busyUntil=now+14
            route(sofia.member,{V(12.6,.36,9.4),sofia.home}); say(sofia,'Restocking…')
        end
    end
    local mia=crew.cleaner
    if mia then
        if mia.pending>0 and now>=mia.pending then
            mia.pending=0
            if mia.task==1 and spillActive then clearSpill(); say(mia,'All clean.'); news('Mia mopped the spill.')
            elseif mia.task==2 and powerUntil>0 then restorePower(); say(mia,'Power is back.'); news('Mia reset the breaker. Checkout is online.') end
        elseif mia.pending==0 and now>=mia.busyUntil then
            if spillActive then
                mia.task=1; mia.pending=now+5; mia.busyUntil=now+10; route(mia.member,{V(4,.36,2.6),mia.home}); say(mia,'Grabbing the mop.')
            elseif powerUntil>0 then
                mia.task=2; mia.pending=now+5; mia.busyUntil=now+10; route(mia.member,{V(7,.36,15.1),mia.home}); say(mia,'Checking the breaker.')
            end
        end
    end
end
local function applyShoes(p: Player)
    local char=p.Character; local hum=if char then char:FindFirstChildOfClass('Humanoid') else nil
    if hum then hum.WalkSpeed=if s.owned.shoes then 20 else 16 end
end
local function watchCharacter(p: Player,char: Model)
    releaseCarry(p); applyShoes(p)
    local hum=char:WaitForChild('Humanoid',10)
    if hum and hum:IsA('Humanoid') then hum.Died:Connect(function() releaseCarry(p) end) end
end
buyUpgrade.OnServerEvent:Connect(function(p: Player,id: unknown)
    if loading or not admitted[p] then return end
    local now=clock()
    if now-(lastPurchase[p] or -math.huge)<.5 then return end
    lastPurchase[p]=now
    if typeof(id)~='string' or #id>32 or Catalog.byId[id]==nil then return end
    if status~='closed' then return end
    if not canReach(p,desk,9) then
        feedback:FireClient(p,'Move within reach and sight of the service desk to buy.',false,status,s.days,true)
        return
    end
    -- Rules checks unlocks, ownership and funds and updates shared state without yielding.
    local text,success=Rules.purchase(s,id)
    publish()
    if success then checkpoint(); for _,q in Players:GetPlayers() do applyShoes(q) end end
    feedback:FireClient(p,text,success,status,s.days,true)
end)
local function join(p: Player)
    if admitted[p] then return end
    if lobbyCount>=joinLimit then p:Kick('Corner Shift is for a group of up to four players.'); return end
    admitted[p]=true; lobbyCount+=1; p.RespawnLocation=spawn
    p.CharacterAdded:Connect(function(char) watchCharacter(p,char) end)
    if p.Character then task.spawn(watchCharacter,p,p.Character) end
    local character=p.Character
    if character then character:PivotTo(spawn.CFrame+V(0,3,0)) end
    if hostId==nil then
        local privateOwner=game.PrivateServerOwnerId
        local ownerId=if privateOwner>0 then privateOwner else p.UserId
        hostId=ownerId
        task.spawn(function()
            local opened,loaded=ProfileStore.load(ownerId)
            profile=opened
            if loaded then
                s.cash=loaded.cash; s.groceries=loaded.groceries; s.frozen=loaded.frozen; s.days=loaded.day
                s.owned=loaded.owned; status='closed'
                news('Welcome back. Open the next shift at the board or purchase an upgrade at the service desk.')
            else
                news('Open at the shift board. Stage a tote before the evening rush if you want a backup.')
            end
            state:SetAttribute('Persistent',opened.enabled)
            loading=false; publish()
            for _,q in Players:GetPlayers() do applyShoes(q) end
        end)
    end
end
Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(p)
    if admitted[p] then admitted[p]=nil; lobbyCount-=1 end
    releaseCarry(p)
    lastAction[p]=nil
    lastPurchase[p]=nil
end)
news('Getting the shop ready.'); publish()
for _,p in Players:GetPlayers() do join(p) end
game:BindToClose(function()
    local current=profile
    if current then ProfileStore.flush(current) end
end)
local elapsed=0
RunService.Heartbeat:Connect(function(dt)
    elapsed+=dt; if elapsed<.085 then return end
    local step=math.min(.18,elapsed); elapsed=0
    local now=clock()
    local movingSince=busStart
    if movingSince then
        local k=math.clamp((now-movingSince)/5.1,0,1)
        bus:PivotTo(hiddenBus+V(115*(k*(2-k)),0,0))
        if k>=1 then busStart=nil end
    end
    if status=='open' then
        if busAt>0 and now>=busAt-4 then busAt=0; busStart=now end
        if callAt>0 and now>=callAt then
            callAt=0; Rules.breakdown(s,now)
            news('Freezer failed as the bus pulled in. Transfer cold stock, call service, or stay on checkout.')
        end
        local event=Rules.tick(s,now); if event then news(event) end
        crewTick(now)
        if extraAt>0 and now>=extraAt then
            extraAt=0
            if upcoming=='spill' or upcoming=='inspection' then
                spillActive=true; map.spill.Transparency=.41
                if upcoming=='inspection' then inspectionAt=now+22 end
                news(if upcoming=='inspection' then 'Inspector arriving in 22 seconds. Mop the spill near the entrance before they arrive.' else 'Spill by the entrance. Mop it before closing to avoid a $5 cleanup bill.')
            elseif upcoming=='power' then
                powerUntil=now+19; circuitOn(false)
                for _,guest in line do guest.patience+=8 end
                news('Power cut. Reset the breaker by deliveries to bring the register online early.')
            elseif upcoming=='bulk' then
                news('A bulk shopper is coming. Keep three grocery packs for one order.')
            end
        end
        if inspectionAt>0 and now>=inspectionAt then
            inspectionAt=0
            if spillActive then
                s.cash=math.max(0,s.cash-8); clearSpill(); news('Inspection failed. The shared shop paid up to $8 for cleanup.')
            else
                s.cash+=6; news('Inspection passed. The shop earned $6.')
            end
        end
        if powerUntil>0 and now>=powerUntil then restorePower(); news('Power returned. Checkout is back online.') end
        while wave[1] and now>=wave[1].time do
            local order=table.remove(wave,1)
            if order then admit(order,now) end
        end
        for i=#line,1,-1 do
            local guest=line[i]
            if now>=guest.patience then
                react(guest,'I’m out.',RGB(255,162,128),'angry'); Rules.walkout(s,1); removeLine(i)
            elseif guest.joined and not guest.impatient and now>=guest.patience-7 then
                guest.impatient=true; react(guest,'Any minute now?',RGB(255,213,140),'worried')
            end
        end
        if now>=closeAt or (not wave[1] and #line==0 and callAt==0) then
            Rules.walkout(s,#line)
            while #line>0 do removeLine(#line) end
            if spillActive then s.cash=math.max(0,s.cash-5); clearSpill() end
            restorePower()
            for q in carrying do releaseCarry(q) end
            Rules.finish(s)
            local bonus=if Rules.goalMet(s) then 5 else 0
            s.cash+=bonus
            state:SetAttribute('GoalBonus',bonus); state:SetAttribute('Stars',Rules.stars(s)); state:SetAttribute('Tips',s.tips)
            state:SetAttribute('Margin',s.cash-s.startCash); status='closed'; closeAt=0; hasReceipt=true
            news('Shift closed. The receipt includes up to $10 overhead plus staff wages. Check the service desk for upgrades.')
            checkpoint()
        end
    end
    if status~='open' then syncCrew(now) end
    stepActors(step); publish()
end)
