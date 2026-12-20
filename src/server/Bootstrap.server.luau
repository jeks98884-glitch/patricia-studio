--!strict
local Workspace=game:GetService('Workspace')
local Players=game:GetService('Players')
local RS=game:GetService('ReplicatedStorage')
local RunService=game:GetService('RunService')
local Rules=require(RS.CornerShiftShared.ShiftRules)
local Catalog=require(RS.CornerShiftShared.UpgradeCatalog)
local World=require(script.Parent.World)
local ProfileStore=require(script.Parent.ProfileStore)
local Garage=require(script.Parent.Garage)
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
type Piece={part: Part,offset: Vector3,swing: number?,pivot: Vector3?}
type Mood='neutral' | 'happy' | 'delighted' | 'angry' | 'worried' | 'impatient' | 'unsure'
type Customer={given: number?,name: string,cold: boolean,vip: boolean,quantity: number,pos: Vector3,approach: Vector3,joined: boolean,ready: boolean,readyAt: number,
    leaving: boolean,impatient: boolean,reaction: TextLabel,face: Face,mood: Mood,nextBlink: number,blinkUntil: number,patience: number,phase: number,heading: Vector3,path: {Vector3},goal: Vector3?,model: Model,parts: {Piece}}
type Face={set: (Mood) -> (),blink: (boolean) -> ()}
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

local lastFloors=0; local lastStock=-1; local lastPower=''; local wasAlert=false; local joinLimit=4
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
    local floors=if s.owned.floor3 then 3 elseif s.owned.floor2 then 2 else 1
    if floors~=lastFloors then lastFloors=floors; map.setFloors(floors) end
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
    do
        local gCost,gQty=Rules.quote(s,false); local fCost,fQty=Rules.quote(s,true)
        local gText=('Buy %d groceries ($%d)'):format(gQty,gCost); local fText=('Buy %d frozen ($%d)'):format(fQty,fCost)
        if stations.Stock.ActionText~=gText then stations.Stock.ActionText=gText end
        if stations.StockFrozen.ActionText~=fText then stations.StockFrozen.ActionText=fText end
        stations.Stock.Enabled=not loading; stations.StockFrozen.Enabled=not loading
    end
    stations.PickGrocery.Enabled=status=='open' and not loading; stations.PickFrozen.Enabled=status=='open' and not loading
    stations.Mop.Enabled=spillActive and status=='open'
    stations.Breaker.Enabled=powerUntil>0 and status=='open'
end
local names={'Maya','Jordan','Sam','Alex','Casey','Riley','Avery','Morgan','Drew','Quinn','Jamie','Taylor'}
local jackets={RGB(196,40,28),RGB(13,105,172),RGB(75,151,75),RGB(105,64,40),RGB(245,205,48),RGB(98,37,209),RGB(218,133,65)}
local complexions={RGB(245,205,48),RGB(234,184,146),RGB(204,142,105),RGB(149,104,83),RGB(105,64,40)}
type Look={eyeH: {number},pupil: number,lookX: number,lookY: number,browY: {number},browRot: {number},lid: boolean,
    mouth: string,mouthRot: number,mouthX: number,blush: number,arcs: boolean}
local looks: {[string]: Look}={
    neutral={eyeH={64,64},pupil=1,lookX=0,lookY=2,browY={-52,-52},browRot={0,0},lid=false,mouth='line',mouthRot=0,mouthX=0,blush=1,arcs=false},
    happy={eyeH={58,58},pupil=1.12,lookX=0,lookY=0,browY={-58,-58},browRot={4,-4},lid=false,mouth='smile',mouthRot=0,mouthX=0,blush=.42,arcs=false},
    delighted={eyeH={58,58},pupil=1,lookX=0,lookY=0,browY={-64,-64},browRot={-6,6},lid=false,mouth='grin',mouthRot=0,mouthX=0,blush=.3,arcs=true},
    worried={eyeH={74,74},pupil=.78,lookX=0,lookY=-3,browY={-54,-54},browRot={-22,22},lid=false,mouth='frownSoft',mouthRot=0,mouthX=0,blush=1,arcs=false},
    impatient={eyeH={30,30},pupil=1,lookX=11,lookY=4,browY={-40,-40},browRot={0,0},lid=true,mouth='line',mouthRot=6,mouthX=8,blush=1,arcs=false},
    angry={eyeH={46,46},pupil=.88,lookX=0,lookY=3,browY={-42,-42},browRot={24,-24},lid=true,mouth='frownHard',mouthRot=0,mouthX=0,blush=.7,arcs=false},
    unsure={eyeH={64,50},pupil=1,lookX=9,lookY=-2,browY={-62,-46},browRot={-12,10},lid=false,mouth='line',mouthRot=-9,mouthX=10,blush=1,arcs=false},
}
type Eye={eye: Frame,iris: Frame,pupil: Frame,glint: Frame,closed: Frame,happyEye: Frame,lid: Frame,lash: Frame,brow: Frame,cx: number,cy: number,side: number,idx: number}
local function box(parent: GuiObject,w: number,h: number,x: number,y: number,color: Color3,round: boolean): Frame
    local f=Instance.new('Frame'); f.AnchorPoint=Vector2.new(.5,.5); f.Size=UDim2.fromOffset(w,h); f.Position=UDim2.fromOffset(x,y)
    f.BackgroundColor3=color; f.BorderSizePixel=0
    if round then local c=Instance.new('UICorner'); c.CornerRadius=UDim.new(.5,0); c.Parent=f end
    f.Parent=parent
    return f
end
-- A thick half ring. down=true shows the lower half (smile), false the upper half (frown or closed happy eye).
local function arc(parent: GuiObject,w: number,h: number,thick: number,x: number,y: number,color: Color3,down: boolean): Frame
    local clip=Instance.new('Frame'); clip.AnchorPoint=Vector2.new(.5,.5); clip.Size=UDim2.fromOffset(w,h); clip.Position=UDim2.fromOffset(x,y)
    clip.BackgroundTransparency=1; clip.BorderSizePixel=0; clip.ClipsDescendants=true; clip.Parent=parent
    local d=w*1.2
    local ring=Instance.new('Frame'); ring.AnchorPoint=Vector2.new(.5,0); ring.Size=UDim2.fromOffset(d,d)
    ring.Position=UDim2.fromOffset(w/2,if down then -d/2 else h-d/2); ring.BackgroundTransparency=1; ring.BorderSizePixel=0
    local c=Instance.new('UICorner'); c.CornerRadius=UDim.new(.5,0); c.Parent=ring
    local st=Instance.new('UIStroke'); st.Thickness=thick; st.Color=color; st.Parent=ring
    ring.Parent=clip
    return clip
end
local function buildFace(head: Part,skin: Color3,hair: Color3,lip: Color3,irisColor: Color3,lashes: boolean): Face
    local gui=Instance.new('SurfaceGui'); gui.Name='Face'; gui.Face=Enum.NormalId.Front
    gui.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize; gui.CanvasSize=Vector2.new(400,200)
    gui.LightInfluence=.85; gui.MaxDistance=70; gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; gui.Parent=head
    local ink=RGB(36,28,26); local white=RGB(250,248,242)
    local eyes: {Eye}={}
    for i,side in {-1,1} do
        local cx=200+side*72; local cy=90
        local eye=box(gui,58,64,cx,cy,white,true); eye.ClipsDescendants=true
        local rim=Instance.new('UIStroke'); rim.Thickness=2.5; rim.Color=ink; rim.Transparency=.35; rim.Parent=eye
        local iris=box(eye,38,44,29,32,irisColor,true); local pupil=box(iris,22,26,19,22,ink,true)
        local glint=box(iris,10,10,26,12,white,true)
        local closed=box(gui,60,9,cx,cy+4,ink,true); closed.Visible=false
        local happyEye=arc(gui,62,28,10,cx,cy+8,ink,false); happyEye.Visible=false
        local lid=box(gui,68,(if lashes then 8 else 7),cx,cy-26,ink,true); lid.Visible=lashes
        local lash=box(gui,20,6,cx+side*32,cy-30,ink,true); lash.Visible=lashes; lash.Rotation=-side*30
        local brow=box(gui,70,12,cx,cy-52,hair,true)
        table.insert(eyes,{eye=eye,iris=iris,pupil=pupil,glint=glint,closed=closed,happyEye=happyEye,lid=lid,lash=lash,brow=brow,cx=cx,cy=cy,side=side,idx=i})
    end
    local nose=box(gui,22,14,200,122,skin:Lerp(RGB(120,60,45),.38),true); nose.BackgroundTransparency=.45
    local blushColor=RGB(224,106,106)
    local blushes: {Frame}={}
    for _,side in {-1,1} do
        local b=box(gui,50,26,200+side*112,132,blushColor,true); b.BackgroundTransparency=1; table.insert(blushes,b)
    end
    local mouths: {[string]: GuiObject}={}
    mouths.line=box(gui,46,10,200,152,lip,true)
    mouths.smile=arc(gui,96,34,10,200,140,lip,true)
    mouths.frownSoft=arc(gui,60,20,8,200,156,lip,false)
    mouths.frownHard=arc(gui,76,26,10,200,157,lip,false)
    local grin=Instance.new('Frame'); grin.AnchorPoint=Vector2.new(.5,.5); grin.Size=UDim2.fromOffset(92,48); grin.Position=UDim2.fromOffset(200,146)
    grin.BackgroundTransparency=1; grin.ClipsDescendants=true; grin.Parent=gui
    box(grin,92,96,46,0,RGB(86,28,34),true); box(grin,84,14,46,8,white,false)
    box(grin,46,26,46,44,RGB(224,110,120),true)
    mouths.grin=grin
    for _,m in mouths do m.Visible=false end
    local mood: Mood='neutral'; local shut=false
    local function render()
        local look=looks[mood] or looks.neutral
        for _,e in eyes do
            local h=look.eyeH[e.idx]
            local open=not look.arcs and not shut
            e.eye.Visible=open; e.closed.Visible=shut and not look.arcs; e.happyEye.Visible=look.arcs
            e.eye.Size=UDim2.fromOffset(58,h)
            e.iris.Size=UDim2.fromOffset(38*look.pupil,44*look.pupil)
            e.iris.Position=UDim2.new(.5,look.lookX,.5,look.lookY)
            e.pupil.Position=UDim2.fromScale(.5,.5); e.glint.Position=UDim2.fromScale(.68,.3)
            e.lid.Visible=(look.lid or lashes) and not look.arcs
            e.lid.Position=UDim2.fromOffset(e.cx,e.cy-h/2+3)
            e.lid.Rotation=if look.lid and mood=='angry' then -e.side*13 else 0
            e.lash.Visible=lashes and not look.arcs
            e.lash.Position=UDim2.fromOffset(e.cx+e.side*32,e.cy-h/2-1)
            e.brow.Position=UDim2.fromOffset(e.cx,90+look.browY[e.idx]); e.brow.Rotation=look.browRot[e.idx]
        end
        for _,b in blushes do b.BackgroundTransparency=look.blush end
        for name,m in mouths do m.Visible=name==look.mouth end
        mouths.line.Rotation=look.mouthRot; mouths.line.Position=UDim2.fromOffset(200+look.mouthX,152)
        mouths.line.Size=UDim2.fromOffset(if mood=='impatient' then 36 else 46,10)
    end
    render()
    return {
        set=function(m: Mood) if m~=mood then mood=m; render() end end,
        blink=function(on: boolean) if on~=shut then shut=on; render() end end,
    }
end
local function figure(index: number,pos: Vector3,name: string,crew: Color3?): (Model,{Piece},TextLabel,Face)
    local m=Instance.new('Model'); m.Name=name
    local list: {Piece}={}
    local skin=complexions[index%#complexions+1]; local coat=jackets[index%#jackets+1]
    local style=(index-1)%5
    local denim=RGB(52,80,122)
    local trousers={RGB(48,52,60),RGB(35,64,110),RGB(94,80,58),RGB(70,70,76)}
    local hairColors={RGB(40,28,22),RGB(112,70,40),RGB(24,22,22),RGB(190,140,70),RGB(150,60,40)}
    local dark=if style==4 then denim else trousers[index%#trousers+1]
    local hair=hairColors[(index+2)%#hairColors+1]
    local trim=coat:Lerp(RGB(30,34,40),.35)
    local light=coat:Lerp(RGB(250,250,245),.7)
    local width=if style==0 then .96 elseif style==3 then 1.04 else 1
    local height=if style==1 then .96 elseif style==4 then 1.02 else 1
    local k=.92
    local sc=V(width*k,height*k,k)
    local function add(label: string,size: Vector3,offset: Vector3,color: Color3,shape: Enum.PartType?,swing: number?,pivot: Vector3?): Piece
        local p=Instance.new('Part'); p.Name=label; p.Anchored=true; p.Size=size*sc; p.CFrame=C(pos+offset*sc)
        p.Color=color; p.Material=Enum.Material.SmoothPlastic; p.CanCollide=false; p.CanQuery=false; p.CanTouch=false; p.CastShadow=false
        p.TopSurface=Enum.SurfaceType.Smooth; p.BottomSurface=Enum.SurfaceType.Smooth
        if shape then p.Shape=shape end
        p.Parent=m
        local a: Piece={part=p,offset=offset*sc,swing=swing,pivot=if pivot then pivot*sc else nil}
        table.insert(list,a)
        return a
    end
    -- Classic blocky body: 2x2x1 torso, 1x2x1 limbs, big head.
    add('Torso',V(2,2,1),V(0,3,0),coat)
    add('Belt',V(2.04,.24,1.04),V(0,2.12,0),RGB(38,38,42))
    add('Neck',V(.7,.2,.6),V(0,4.04,0),skin)
    if style==0 then
        add('Hood',V(1.7,.46,.5),V(0,3.9,.42),trim)
        add('Hoodie pocket',V(1.2,.5,.06),V(0,2.5,-.52),trim)
        for _,x in {-.22,.22} do add('Drawstring',V(.06,.5,.05),V(x,3.62,-.52),light) end
    elseif style==1 then
        for _,y in {2.45,2.95,3.45} do add('Stripe',V(2.03,.22,1.03),V(0,y,0),light) end
    elseif style==2 then
        add('Zip',V(.1,1.85,.06),V(0,3,-.52),RGB(214,204,170))
        add('Chest pocket',V(.5,.42,.06),V(.5,3.4,-.52),trim)
        add('Lapel',V(1.2,.24,1.05),V(0,3.9,0),trim)
    elseif style==3 then
        add('Logo plate',V(.78,.78,.06),V(0,3.2,-.52),light)
        add('Logo mark',V(.4,.4,.07),V(0,3.2,-.53),trim)
    else
        add('Overall bib',V(1.3,1.0,.06),V(0,2.75,-.52),denim)
        for _,x in {-.55,.55} do add('Overall strap',V(.24,1.0,1.06),V(x,3.5,0),denim) end
        add('Bib pocket',V(.5,.3,.07),V(0,2.9,-.53),RGB(36,58,92))
    end
    if crew then
        add('Apron',V(1.5,1.35,.1),V(0,2.7,-.54),crew)
        add('Apron strap',V(2.06,.14,1.06),V(0,3.44,0),crew)
        add('Apron pocket',V(.8,.4,.12),V(0,2.5,-.58),crew:Lerp(RGB(0,0,0),.18))
    end
    local head=add('Head',V(2.3,1.15,1.15),V(0,4.6,0),skin)
    local mesh=Instance.new('SpecialMesh'); mesh.MeshType=Enum.MeshType.Head; mesh.Scale=V(1.25,1.25,1.25); mesh.Parent=head.part
    local lip=if crew then RGB(196,84,96) else skin:Lerp(RGB(120,52,52),.55)
    local face=buildFace(head.part,skin,hair,lip,RGB(70,110,140):Lerp(RGB(90,70,45),(index%3)/3),crew~=nil)
    local hairStyle=(index-1)%5
    if crew then hairStyle=if index%2==0 then 2 else 0 end
    local capColor=coat:Lerp(RGB(25,28,34),.2)
    if hairStyle==1 then
        add('Cap',V(2.42,.5,1.28),V(0,5.24,.03),capColor)
        add('Cap bill',V(1.9,.1,.8),V(0,5.06,-.82),capColor)
        add('Hair back',V(2.34,.6,.26),V(0,4.82,.6),hair)
    elseif hairStyle==3 then
        add('Beanie',V(2.42,.75,1.28),V(0,5.3,.03),capColor)
        add('Beanie cuff',V(2.48,.26,1.34),V(0,5.02,.03),light)
        add('Pom',V(.5,.5,.5),V(0,5.82,.03),light,Enum.PartType.Ball)
        add('Hair back',V(2.3,.5,.25),V(0,4.8,.6),hair)
    elseif hairStyle==4 then
        add('Curls',V(2.7,.95,1.5),V(0,5.45,.1),hair,Enum.PartType.Ball)
        add('Side curl',V(.4,.9,.8),V(-1.18,4.75,.2),hair,Enum.PartType.Ball)
        add('Side curl',V(.4,.9,.8),V(1.18,4.75,.2),hair,Enum.PartType.Ball)
    else
        add('Hair top',V(2.36,.34,1.24),V(0,5.2,.03),hair)
        add('Hair back',V(2.36,1.0,.3),V(0,4.72,.58),hair)
        add('Fringe',V(1.45,.2,.2),V(-.3,5.1,-.58),hair)
        if hairStyle==2 then
            add('Ponytail',V(.55,1.3,.5),V(0,4.5,.98),hair)
            add('Hair tie',V(.6,.14,.55),V(0,5.0,.9),RGB(196,40,28))
        end
    end
    if crew then
        add('Long hair',V(2.34,2.0,.34),V(0,4.0,.64),hair)
        for _,d in {-1,1} do add('Side lock',V(.28,1.1,.9),V(d*1.19,4.4,.1),hair) end
    end
    local shortSleeve=style==1 or style==3
    for _,d in {-1,1} do
        local shoulder=V(d*1.52,3.95,0)
        if shortSleeve then
            add('Sleeve',V(1.02,.8,1.02),V(d*1.52,3.6,0),coat,nil,-d,shoulder)
            add('Forearm',V(.98,1.2,.98),V(d*1.52,2.6,0),skin,nil,-d,shoulder)
        else
            add('Sleeve',V(1.02,1.55,1.02),V(d*1.52,3.22,0),coat,nil,-d,shoulder)
            add('Hand',V(.96,.45,.96),V(d*1.52,2.22,0),skin,nil,-d,shoulder)
        end
        local hip=V(d*.5,2,0)
        if style==3 then
            add('Shorts',V(1.02,1.0,1.02),V(d*.5,1.5,0),dark,nil,d,hip)
            add('Calf',V(.98,.6,.98),V(d*.5,.7,0),skin,nil,d,hip)
        else
            add('Trousers',V(1.02,1.6,1.02),V(d*.5,1.2,0),dark,nil,d,hip)
        end
        add('Shoe',V(1.04,.4,1.14),V(d*.5,.2,-.06),RGB(236,236,232):Lerp(coat,.18),nil,d,hip)
        add('Sole',V(1.06,.1,1.16),V(d*.5,.05,-.06),RGB(40,40,44),nil,d,hip)
    end
    if index%3==1 and not crew then
        local bin=RGB(47,103,100); local shoulder=V(1.52,3.95,0)
        add('Basket',V(1.1,.55,.95),V(1.52,1.52,0),bin,nil,-1,shoulder)
        add('Basket rim',V(1.16,.1,1.01),V(1.52,1.84,0),RGB(161,170,154),nil,-1,shoulder)
        add('Basket handle',V(.12,.12,.85),V(1.52,2.1,0),RGB(161,170,154),nil,-1,shoulder)
    end
    local g=Instance.new('BillboardGui'); g.AlwaysOnTop=false; g.Size=UDim2.fromOffset(116,23)
    g.StudsOffset=V(0,1.15,0); g.MaxDistance=22; g.Parent=head.part
    local t=Instance.new('TextLabel'); t.Size=UDim2.fromScale(1,1); t.BackgroundTransparency=.22
    t.BackgroundColor3=RGB(28,39,45); t.TextColor3=RGB(247,226,192); t.Font=Enum.Font.GothamMedium; t.TextSize=13
    t.Text=name; t.Parent=g
    local corner=Instance.new('UICorner'); corner.CornerRadius=UDim.new(0,6); corner.Parent=t
    local bubble=Instance.new('BillboardGui'); bubble.Name='Customer reaction'; bubble.Size=UDim2.fromOffset(150,28)
    bubble.StudsOffset=V(0,1.85,0); bubble.MaxDistance=27; bubble.Parent=head.part
    local reaction=Instance.new('TextLabel'); reaction.Size=UDim2.fromScale(1,1); reaction.Visible=false
    reaction.BackgroundColor3=RGB(28,39,45); reaction.BackgroundTransparency=.15
    reaction.Font=Enum.Font.GothamBold; reaction.TextSize=14; reaction.Parent=bubble
    local bubbleCorner=Instance.new('UICorner'); bubbleCorner.CornerRadius=UDim.new(0,7); bubbleCorner.Parent=reaction
    m.Parent=actors
    return m,list,reaction,face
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
    local model,parts,reaction,face=figure(order.id,pos,name)
    local n: Customer={name=name,cold=order.cold,vip=order.vip,quantity=order.quantity,pos=pos,approach=V(-1.5,.36,-25.6),
        joined=false,ready=false,readyAt=0,leaving=false,impatient=false,reaction=reaction,face=face,mood='neutral',nextBlink=clock()+1+math.random()*3,blinkUntil=0,patience=now+(if lobbyCount>1 then 33 else 43)+(if s.owned.express then 10 else 0),
        phase=0,heading=V(0,0,1),path={},goal=nil,model=model,parts=parts}
    table.insert(customers,n); table.insert(line,n); arrange()
end
local function pose(n: Customer,moving: boolean)
    local frame=CFrame.lookAt(n.pos,n.pos+n.heading)
    local bob=if moving then math.abs(math.sin(n.phase))*.09 else 0
    local angle=if moving then math.sin(n.phase)*.62 else 0
    for _,p in n.parts do
        local local_=if moving and p.swing and p.pivot then C(p.pivot)*CFrame.Angles(angle*p.swing,0,0)*C(p.offset-p.pivot) else C(p.offset)
        p.part.CFrame=frame*C(0,bob,0)*local_
    end
end
local function stepActors(dt: number)
    local now=clock()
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
        end
        if n.blinkUntil>0 and now>=n.blinkUntil then n.blinkUntil=0; n.face.blink(false)
        elseif n.blinkUntil==0 and now>=n.nextBlink then n.blinkUntil=now+.13; n.nextBlink=now+2.2+math.random()*3.2; n.face.blink(true) end
        if not goal and n.leaving then
            n.model:Destroy(); table.remove(customers,i)
        end
    end
end
type Walker={model: Model,parts: {Piece},face: Face,pos: Vector3,goal: Vector3,dir: number,speed: number,phase: number,nextBlink: number,blinkUntil: number}
local walkers: {Walker}={}
local walkerSeed=0
local nextWalker=0
local function spawnWalker(now: number)
    walkerSeed+=1
    local lane=if math.random()<.5 then {z=-21.2,x0=-70,x1=70} else {z=-54.5,x0=70,x1=-70}
    local flip=math.random()<.5
    local from=V(if flip then lane.x1 else lane.x0,.36,lane.z+(math.random()-.5)*2.4)
    local to=V(if flip then lane.x0 else lane.x1,.36,from.Z)
    local model,parts,_,face=figure(40+walkerSeed*7,from,'Passerby')
    for _,d in model:GetDescendants() do if d:IsA('BillboardGui') then d:Destroy() end end
    table.insert(walkers,{model=model,parts=parts,face=face,pos=from,goal=to,dir=1,speed=2.6+math.random()*1.6,phase=math.random()*6,nextBlink=now+1+math.random()*3,blinkUntil=0})
end
local function stepWalkers(dt: number,now: number)
    if now>=nextWalker and #walkers<7 then
        nextWalker=now+3+math.random()*5; spawnWalker(now)
    end
    for i=#walkers,1,-1 do
        local w=walkers[i]
        local delta=w.goal-w.pos
        if delta.Magnitude<=w.speed*dt+.05 then
            w.model:Destroy(); table.remove(walkers,i)
        else
            local heading=delta.Unit
            w.pos+=heading*w.speed*dt; w.phase+=dt*w.speed*2.4
            local frame=CFrame.lookAt(w.pos,w.pos+heading)
            local bob=math.abs(math.sin(w.phase))*.09
            local angle=math.sin(w.phase)*.55
            for _,pc in w.parts do
                local rel=if pc.swing and pc.pivot then C(pc.pivot)*CFrame.Angles(angle*pc.swing,0,0)*C(pc.offset-pc.pivot) else C(pc.offset)
                pc.part.CFrame=frame*C(0,bob,0)*rel
            end
            if w.blinkUntil>0 and now>=w.blinkUntil then w.blinkUntil=0; w.face.blink(false)
            elseif w.blinkUntil==0 and now>=w.nextBlink then w.blinkUntil=now+.13; w.nextBlink=now+2.2+math.random()*3.2; w.face.blink(true) end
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
    n.mood=mood; n.face.set(mood)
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
local function complete(n: Customer,price: number,mood: Mood?)
    react(n,if mood=='unsure' then ('Hmm, okay.  +$%d'):format(price) else ('Thanks!  +$%d'):format(price),RGB(153,232,185),mood or 'happy')
    removeLine(1)
end
local function register(p: Player): (string, boolean)
    if status~='open' then return 'The shop is closed.',false end
    if powerUntil>0 then return 'Register has no power. Reset the breaker by deliveries.',false end
    local n=line[1]
    if not n or not n.ready then return 'Nobody is at the register yet.',false end
    local c=carrying[p]
    if not c or c.count<=0 then return 'Pick up the order first: groceries from the aisle, frozen from the freezer.',false end
    local given=n.given or 0
    local need=n.quantity-given
    if n.quantity>1 and c.cold==n.cold and c.count<need then
        n.given=given+c.count; c.count=0; showCarry(p,c); carryLabel(p)
        return ('Handed over %d of %d packs. Fetch the rest.'):format(n.given or 0,n.quantity),true
    end
    local sold,text,price=Rules.give(s,n.cold,c.cold,c.count+given,n.vip,n.quantity)
    if sold and price then
        c.count-=need; showCarry(p,c); carryLabel(p)
        complete(n,price,if c.cold~=n.cold then 'unsure' elseif n.vip or n.quantity>1 or price>=8 then 'delighted' else 'happy')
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
        local cap=if s.owned.cart then 2 else 1
        if have>=cap then return ('You can only carry %d at a time. Hand it over first.'):format(cap),false end
        local text,ok,n=Rules.take(s,cold,cap-have)
        if not ok then return text,false end
        local mine: Carry=c or {cold=cold,count=0,part=nil}
        mine.cold=cold; mine.count+=n; carrying[p]=mine; showCarry(p,mine); carryLabel(p)
        return ('%s You carry %d.'):format(text,mine.count),true
    end
end
bind('PickGrocery',pickup(false))
bind('PickFrozen',pickup(true))
bind('Stock',function(_now,_p) if loading then return nil,false end; return Rules.restock(s) end)
bind('StockFrozen',function(_now,_p) if loading then return nil,false end; return Rules.restockFrozen(s) end)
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
            local model,parts,reaction,face=figure(def.index,def.home,def.name,def.apron)
            local member: Customer={name=def.name,cold=false,vip=false,quantity=1,pos=def.home,approach=def.home,joined=true,ready=true,readyAt=0,
                leaving=false,impatient=false,reaction=reaction,face=face,mood='neutral',nextBlink=clock()+1+math.random()*3,blinkUntil=0,patience=math.huge,phase=0,heading=def.facing,path={},goal=nil,model=model,parts=parts}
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
        elseif sofia.pending==0 and now>=sofia.busyUntil and s.groceries<=3 and s.cash>=(Rules.quote(s,false)) then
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
Garage.start({state=state,prompt=stations.Dealer,bay=map.bay,parent=map.world,
    admitted=function(p: Player): boolean return admitted[p]==true end,
    onEnter=function(p: Player) releaseCarry(p) end})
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
            elseif guest.joined and guest.mood=='neutral' and now>=guest.patience-17 then
                setMood(guest,'impatient')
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
            news('Shift closed. The receipt includes rent and staff wages. Check the service desk for upgrades.')
            checkpoint()
        end
    end
    if status~='open' then syncCrew(now) end
    stepActors(step); stepWalkers(step,now); publish()
end)
