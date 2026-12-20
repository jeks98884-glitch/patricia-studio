--!strict
local Workspace=game:GetService('Workspace')
local RunService=game:GetService('RunService')
local Vehicles=require(script.Parent.Vehicles)
local World={}
function World.build()
    local V, C, RGB = Vector3.new, CFrame.new, Color3.fromRGB
    local M = Enum.Material
    local ink, ivory, pine = RGB(27,38,44), RGB(247,224,181), RGB(26,94,87)
    local steel, grey, brick = RGB(101,122,124), RGB(66,73,76), RGB(130,73,61)
    local trim, lamp, red = RGB(205,202,178), RGB(255,219,161), RGB(172,67,53)
    local world = Instance.new('Folder'); world.Name = 'CornerShift'
    local shell = Instance.new('Folder'); shell.Name = 'Building'; shell.Parent = world
    local props = Instance.new('Folder'); props.Name = 'Fixtures'; props.Parent = world
    local street = Instance.new('Folder'); street.Name = 'Street'; street.Parent = world
    local actors = Instance.new('Folder'); actors.Name = 'Customers'; actors.Parent = world
    local stations = Instance.new('Folder'); stations.Name = 'Stations'; stations.Parent = world
    local function model(name: string, parent: Instance): Model
        local o = Instance.new('Model'); o.Name=name; o.Parent=parent; return o
    end
    local function part(parent: Instance, name: string, size: Vector3, at: Vector3 | CFrame, color: Color3, mat: Enum.Material?, collide: boolean, shape: Enum.PartType?, transparency: number?): Part
        local p=Instance.new('Part'); p.Name=name; p.Size=size; p.CFrame=if typeof(at)=='Vector3' then C(at) else at
        p.Material=mat or M.SmoothPlastic; p.Color=color; p.Anchored=true; p.CanCollide=collide == true
        p.CanTouch=false; p.CanQuery=collide == true; p.CastShadow=collide == true
        p.TopSurface=Enum.SurfaceType.Smooth; p.BottomSurface=Enum.SurfaceType.Smooth
        if shape then p.Shape=shape end
        p.Transparency=transparency or 0; p.Parent=parent; return p
    end
    local function block(p: Instance,n: string,x: number,y: number,z: number,w: number,h: number,d: number,col: Color3,mat: Enum.Material?,solid: boolean): Part
        return part(p,n,V(w,h,d),V(x,y,z),col,mat,solid,nil,nil)
    end
    local function sign(parent: Instance,name: string,x: number,y: number,z: number,w: number,h: number,main: string,sub: string?,bg: Color3,fg: Color3): Part
        local plate = block(parent,name,x,y,z,w,h,.12,bg,M.SmoothPlastic,false)
        local surface = Instance.new('SurfaceGui'); surface.Name='Lettering'; surface.Face=Enum.NormalId.Front
        surface.CanvasSize=Vector2.new(640,160); surface.SizingMode=Enum.SurfaceGuiSizingMode.FixedSize
        surface.LightInfluence=.15; surface.MaxDistance=105; surface.Parent=plate
        local function copy(value: string, y0: number, height: number, size: number, font: Enum.Font, color: Color3)
            local t=Instance.new('TextLabel'); t.BackgroundTransparency=1; t.Size=UDim2.fromScale(.95,height)
            t.Position=UDim2.fromScale(.025,y0); t.Text=value; t.Font=font; t.TextSize=size
            t.TextColor3=color; t.Parent=surface
        end
        copy(main,sub and .09 or .12,sub and .61 or .76,sub and 66 or 70,Enum.Font.GothamBlack,fg)
        if sub then copy(sub,.69,.22,26,Enum.Font.GothamMedium,trim) end
        return plate
    end
    local prompts: {[string]: ProximityPrompt} = {}
    local function interact(name: string,x: number,y: number,z: number,label: string,action: string,hold: number?)
        local p=part(stations,name,V(.5,.5,.5),V(x,y,z),ink,M.SmoothPlastic,false,nil,1)
        local prompt=Instance.new('ProximityPrompt'); prompt.Name='Use'; prompt.ObjectText=label; prompt.ActionText=action
        prompt.KeyboardKeyCode=Enum.KeyCode.E; prompt.HoldDuration=hold or 0; prompt.MaxActivationDistance=9
        prompt.RequiresLineOfSight=true; prompt.Exclusivity=Enum.ProximityPromptExclusivity.OneGlobally
        prompt.ClickablePrompt=true; prompt.Parent=p; prompts[name]=prompt
    end
    -- Ground, pavement, and the step-free threshold. The doorway is genuinely open.
    block(street,'Block ground',0,-.72,-30,440,1.4,440,RGB(112,117,105),M.Concrete,true)
    block(street,'Asphalt',0,.016,-38,440,.13,24,RGB(48,53,58),M.Asphalt,true)
    block(street,'Sidewalk',0,.08,-22,440,.25,10,RGB(147,147,132),M.Concrete,true)
    block(street,'Curb',0,.2,-26.75,440,.37,.35,trim,M.Concrete,false)
    for i=-24,24 do block(street,'Lane paint',i*9,.09,-38,4,.019,.14,RGB(224,178,100),M.SmoothPlastic,false) end
    for i=-3,3 do block(street,'Crosswalk',31+i*.83,.098,-38,.46,.02,19,trim,M.SmoothPlastic,false) end
    block(shell,'Sealed terrazzo',0,.16,0,52,.38,36,RGB(186,178,152),M.Concrete,true)
    for x=-25,25,5 do block(shell,'Floor seam',x,.357,0,.028,.008,35.6,RGB(151,144,124),nil,false) end
    for z=-15,15,5 do block(shell,'Floor seam',0,.357,z,51.5,.008,.028,RGB(151,144,124),nil,false) end
    block(shell,'Back wall',0,6,18,53,12,.65,ivory,M.Brick,true)
    for _,x in {-26,26} do
        block(shell,'Side wall',x,6,0,.62,12,36,ivory,M.Brick,true)
        block(shell,'Baseboard',x*.982,.7,0,.18,.65,35,pine,nil,false)
    end
    block(shell,'Roof',0,12.29,0,53.6,.65,36.8,ink,M.Concrete,true)
    block(shell,'Brick fascia',0,11.15,-18,53,2.45,.72,brick,M.Brick,true)
    block(shell,'Parapet cap',0,12.78,-18.28,53.8,.26,1.1,trim,M.Concrete,false)
    block(shell,'West front return',-23.8,5.05,-18,4.6,9.7,.6,brick,M.Brick,true)
    block(shell,'East front return',23.8,5.05,-18,4.6,9.7,.6,brick,M.Brick,true)
    for _,x in {-13.4, 10.2} do
        local win=model('Storefront glass',shell)
        block(win,'Brick sill',x,.94,-18,15.7,1.25,.58,brick,M.Brick,true)
        block(win,'Glass',x,5.75,-18,15.55,8.32,.16,RGB(156,191,188),M.Glass,true).Transparency=.62
        for _,off in {-7.9,-3.95,0,3.95,7.9} do block(win,'Aluminum mullion',x+off,5.75,-18.18,.15,8.38,.24,ink,M.Metal,false) end
        for _,y in {1.57,3.8,9.9} do block(win,'Aluminum rail',x,y,-18.18,15.8,.17,.26,ink,M.Metal,false) end
    end
    -- Fill between the east window and the return; leave a generous clear entrance between windows.
    block(shell,'East pier',20.0,5.1,-18,3.1,9.7,.63,brick,M.Brick,true)
    for _,x in {-5.32,2.29} do block(shell,'Door jamb',x,5.05,-18,.39,9.75,.7,ink,M.Metal,true) end
    block(shell,'Door header',-1.5,9.66,-18,7.85,.58,.64,ink,M.Metal,true)
    block(shell,'Threshold',-1.5,.215,-18.13,7.25,.27,1.48,grey,M.Metal,true)
    for i=0,17 do
        local x=-21.25+i*2.5
        part(shell,'Striped canvas',V(2.5,.24,4.35),C(x,9.32,-20.38)*CFrame.Angles(math.rad(-9),0,0),(i%3==2) and ivory or pine,M.Fabric,false,nil,nil)
        block(shell,'Awning valance',x,8.72,-22.53,2.5,.65,.15,(i%3==2) and ivory or pine,M.Fabric,false)
    end
    sign(shell,'Market sign',0,11.1,-18.46,27,2.12,'CORNER MARKET','GROCERIES  /  COLD DRINKS',pine,ivory)
    -- Emissive trim lends the sign depth without introducing another light source.
    block(shell,'Lightbox top rail',0,12.17,-18.57,27.14,.055,.11,RGB(221,193,132),M.Neon,false)
    block(shell,'Lightbox lower rail',0,10.03,-18.57,27.14,.055,.11,RGB(113,195,169),M.Neon,false)
    sign(shell,'Window poster',16,4.65,-18.29,4.1,1.35,'LATE SHIFT',nil,ink,ivory)
    sign(shell,'Open sign',-4.1,5.95,-18.43,2.05,.72,'OPEN',nil,ink,RGB(130,223,178))
    local function light(parent: Instance,name: string,x: number,y: number,z: number,w: number): (Part, PointLight)
        local p=block(parent,name,x,y,z,w,.14,.55,lamp,M.Neon,false)
        local l=Instance.new('PointLight'); l.Color=lamp; l.Brightness=1.45; l.Range=21; l.Shadows=false; l.Parent=p
        return p,l
    end
    local circuit: {{strip: Part, light: PointLight}}={}
    for _,x in {-16,0,16} do
        for _,z in {-7,9} do
            local strip,source=light(shell,'Warm ceiling strip',x,11.85,z,8)
            table.insert(circuit,{strip=strip,light=source})
        end
    end
    light(shell,'Porch light',-1.5,8.75,-20,4)
    -- Bespoke modular props, all built in Roblox and editable. Collision is limited to the main shells.
    local counter=model('Checkout | oak laminate and scanner',props)
    block(counter,'Oak cabinet',-14,1.85,-9,9.6,3,2.8,RGB(124,92,59),M.Wood,true)
    block(counter,'Stone counter',-14,3.45,-9,10,.28,3.22,grey,M.Granite,false)
    block(counter,'Foot rail',-14,.63,-10.48,9,.18,.15,steel,M.Metal,false)
    for j=-4,4 do block(counter,'Oak slat',-14+j*.97,1.95,-10.42,.07,2.66,.12,ink,nil,false) end
    block(counter,'Register foot',-16.6,3.68,-9.17,1.62,.22,1.05,steel,M.Metal,false)
    part(counter,'Tilted register screen',V(1.64,1.1,.18),C(-16.6,4.23,-9.17)*CFrame.Angles(math.rad(-12),0,0),ink,M.Metal,false,nil,nil)
    part(counter,'LCD glass',V(1.43,.84,.04),C(-16.6,4.23,-9.28)*CFrame.Angles(math.rad(-12),0,0),RGB(111,197,164),M.SmoothPlastic,false,nil,nil)
    block(counter,'Scanner',-13.5,3.62,-9.47,1.46,.06,.83,ink,M.Metal,false)
    block(counter,'Scan strip',-13.5,3.665,-9.48,1.24,.026,.055,red,M.Neon,false)
    local receiptPrinter=model('Thermal printer and receipt tray',counter)
    block(receiptPrinter,'Printer housing',-11.32,3.87,-9.68,1.18,.47,.79,ink,M.SmoothPlastic,false)
    block(receiptPrinter,'Printer lid',-11.32,4.112,-9.68,1.16,.07,.74,steel,M.SmoothPlastic,false)
    block(receiptPrinter,'Paper slot',-11.32,4.152,-9.83,.87,.017,.09,ink,nil,false)
    part(receiptPrinter,'Receipt paper',V(.67,.025,.38),C(-11.32,4.21,-9.91)*CFrame.Angles(math.rad(-17),0,0),ivory,nil,false,nil,nil)
    block(receiptPrinter,'Standby light',-10.95,4.15,-9.49,.11,.018,.075,RGB(127,215,159),M.Neon,false)
    block(counter,'Bag rack',-10.37,3.63,-8.53,1.14,.12,1.27,ink,M.Metal,false)
    block(counter,'Folded paper bags',-10.37,3.79,-8.53,.95,.22,1.04,RGB(177,139,91),nil,false)
    local mat=block(shell,'Ribbed entry mat',-1.5,.355,-15.7,6.3,.045,3.0,ink,M.Rubber,false)
    for j=-5,5 do block(mat,'Tread',-1.5,.382,-15.7+j*.24,5.9,.024,.035,grey,M.Rubber,false) end
    for _,x in {-16,0,16} do
        for _,z in {-7,9} do block(shell,'Fixture housing',x,11.98,z,8.3,.14,.8,ink,M.Metal,false) end
    end
    local baskets=model('Nested hand baskets',props)
    for j=0,2 do
        local y=.49+j*.29
        block(baskets,'Basket base',4.45,y,-15.4,2.16,.19,1.38,pine,M.Plastic,false)
        for _,d in {-1,1} do
            block(baskets,'Basket rim',4.45,y+.24,-15.4+d*.72,2.22,.17,.13,pine,M.Plastic,false)
            block(baskets,'Basket end',4.45+d*1.24,y+.23,-15.4,.14,.34,1.53,pine,M.Plastic,false)
        end
    end
    local chest=model('Glass-top freezer | enamel cabinet',props)
    block(chest,'Insulated case',15.5,1.75,1,8.7,2.79,3.55,RGB(216,224,209),M.Metal,true)
    block(chest,'Rubber kick',15.5,.55,1,8.78,.43,3.64,ink,M.Metal,false)
    block(chest,'Enamel rim',15.5,3.19,1,8.9,.26,3.78,steel,M.Metal,false)
    for _,x in {13.34,17.66} do
        local pane=block(chest,'Tinted sliding lid',x,3.34,1,4.18,.08,3.38,RGB(97,144,137),M.Glass,false); pane.Transparency=.17
        block(chest,'Lid handle',x,3.49,-.36,1.52,.16,.19,ink,M.Metal,false)
    end
    for i=0,13 do block(chest,'Compressor vent',17.48+i*.152,1.21,-.805,.082,.63,.06,grey,M.Metal,false) end
    local coldIndicator=block(chest,'ColdLED',12.3,2.45,-.82,.25,.23,.09,RGB(130,223,178),M.Neon,false)
    local fog=Instance.new('Smoke'); fog.Name='Cold vapor'; fog.Enabled=false; fog.Color=RGB(171,215,230)
    fog.Size=2.8; fog.Opacity=.21; fog.RiseVelocity=1.3
    fog.Parent=part(chest,'Vapor vent',V(.1,.1,.1),V(16.1,3.53,.3),ink,nil,false,nil,1)
    local beacon=block(chest,'Service beacon',19.2,3.64,2.35,.45,.35,.45,red,M.SmoothPlastic,false)
    local warningLight=Instance.new('PointLight'); warningLight.Color=RGB(255,72,48); warningLight.Enabled=false
    warningLight.Range=10; warningLight.Brightness=1.6; warningLight.Shadows=false; warningLight.Parent=beacon
    sign(chest,'Freezer badge',14.8,2.51,-.836,3.2,.62,'FROZEN',nil,pine,ivory)
    local cooler=model('Insulated tote | folding handles',props)
    block(cooler,'Tote shell',15.4,1.09,-4,3.6,1.48,2.18,RGB(72,101,126),M.SmoothPlastic,true)
    block(cooler,'Tote gasket',15.4,1.84,-4,3.64,.13,2.24,ink,nil,false)
    block(cooler,'Tote lid',15.4,1.98,-4,3.76,.18,2.32,RGB(199,213,217),nil,false)
    for _,x in {14.15,16.65} do block(cooler,'Latch',x,1.73,-5.13,.39,.39,.12,steel,M.Metal,false) end
    local shelfRoot=model('Aisles | perforated shelf and labeled packages',props)
    local products=Instance.new('Folder'); products.Name='ShelfStock'; products.Parent=shelfRoot
    local palette = {RGB(182,80,65), RGB(230,166,89), RGB(91,143,129), RGB(190,168,108), RGB(119,143,169)}
    for a,x in {-15,-3} do
        local aisle=model('Gondola '..a,shelfRoot)
        block(aisle,'Spine',x,3.05,6,.23,5.3,8.4,steel,M.Metal,true)
        block(aisle,'Base',x,.57,6,3.9,.44,8.65,ink,M.Metal,true)
        for _,z in {1.72,10.28} do block(aisle,'Steel end upright',x,3.14,z,3.55,5.54,.16,grey,M.Metal,false) end
        for j=1,3 do
            local y=.83+j*1.44
            block(aisle,'Shelf deck',x,y,6,3.66,.15,8.29,steel,M.Metal,true)
            for _,dir in {-1,1} do
                block(aisle,'Price rail',x+dir*1.83,y+.015,6,.11,.2,8.23,trim,M.SmoothPlastic,false)
                for k=1,6 do
                    local z=2.38+k*1.03; local color=palette[(a+j+k)%#palette+1]; local h=.62+(k%3)*.16
                    local group=model('Stock package',products); group:SetAttribute('Slot',(a-1)*18+(j-1)*6+k)
                    block(group,'Carton',x+dir*1.22,y+h/2+.08,z,.54,h,.7,color,nil,false)
                    block(group,'Paper band',x+dir*1.498,y+.17,z,.025,.17,.62,ivory,nil,false)
                end
            end
        end
    end
    local crates=model('Stockroom | delivery trays',props)
    block(crates,'Stock counter',14,2.04,14,12,3.4,3.35,RGB(110,105,86),M.Wood,true)
    block(crates,'Packing mat',14,3.78,14,12.15,.16,3.49,grey,M.Rubber,false)
    for i=0,2 do
        local x=10.3+i*3.7
        block(crates,'Cardboard carton',x,4.64,14,2.35,1.56,2.25,RGB(161,125,83),nil,false)
        block(crates,'Carton tape',x,5.433,14,.34,.025,2.28,ivory,nil,false)
        block(crates,'Shipping label',x+.52,4.77,12.86,.66,.45,.025,trim,nil,false)
    end
    local panel=model('Service desk | freezer technician dispatch',props)
    block(panel,'Desk',23.1,2.01,10,3,3.25,4.3,RGB(109,112,99),M.Wood,true)
    block(panel,'Desk top',23.1,3.68,10,3.2,.2,4.5,ink,M.Metal,false)
    block(panel,'Desk phone',22.5,3.92,9.5,1.18,.48,.89,steel,nil,false)
    block(panel,'Phone handset',22.53,4.18,9.11,1.28,.2,.38,ink,nil,false)
    local bus=model('Shuttle | painted steel and tinted bands',street)
    block(bus,'Coach shell',-24,2.87,-33,27,5.31,7.1,RGB(76,111,139),M.Metal,true)
    block(bus,'Cream roof',-24,5.62,-33,26.75,.32,7.25,ivory,M.Metal,false)
    block(bus,'Rear windows',-24,3.73,-29.40,24.5,1.77,.12,RGB(48,75,91),M.Glass,false)
    for i=-5,5 do block(bus,'Window seals',-24+i*2.18,3.73,-29.32,.15,1.79,.13,ink,M.Metal,false) end
    block(bus,'Lower belt stripe',-24,2.35,-29.35,26.8,.15,.13,ivory,M.Metal,false)
    for _,x in {-33.65,-15.0} do for _,z in {-36.6,-29.4} do
        part(bus,'Rubber tire',V(.86,2.34,2.34),C(x,1.02,z)*CFrame.Angles(0,math.rad(90),0),ink,M.Rubber,false,Enum.PartType.Cylinder,nil)
        part(bus,'Hubcap',V(.9,1.18,1.18),C(x,1.02,z)*CFrame.Angles(0,math.rad(90),0),steel,M.Metal,false,Enum.PartType.Cylinder,nil)
    end end
    sign(bus,'Route placard',-13,4.97,-29.38,4,.66,'LATE BUS',nil,ink,ivory).Orientation=V(0,180,0)
    local arrivePivot=bus:GetPivot(); bus:PivotTo(arrivePivot + V(-115,0,0))
    for _,x in {-49,40} do
        local building=model('Neighboring brick storefront',street)
        block(building,'Facade',x,7,2,23,14,31,RGB(91,81,78),M.Brick,true)
        block(building,'Cornice',x,14,1,23.4,.45,32,trim,M.Concrete,false)
        for j=-2,2 do for _,y in {3.5,10.1} do
            block(building,'Window opening',x+j*4,y,-13.6,2.74,3.54,.2,ink,nil,false)
            block(building,'Lit window',x+j*4,y,-13.74,2.29,3.04,.07,RGB(174,142,96),M.SmoothPlastic,false)
            block(building,'Mullion',x+j*4,y,-13.8,.11,3.04,.085,ink,nil,false)
        end end
    end
    for _,x in {-34,28} do
        block(street,'Lamp post',x,5.48,-24,.33,10.4,.33,ink,M.Metal,true)
        block(street,'Lamp arm',x,10.48,-25.0,.22,.25,2.18,ink,M.Metal,false)
        light(street,'Street lamp',x,10.33,-26.1,1.64)
        local planter=model('Street planter',street)
        block(planter,'Planter',x+2.1,.71,-23.1,2.6,1.22,2.4,brick,M.Concrete,true)
        block(planter,'Soil',x+2.1,1.34,-23.1,2.32,.12,2.15,RGB(82,65,49),M.Ground,false)
        block(planter,'Trunk',x+2.1,3.44,-23.1,.39,4.2,.45,RGB(104,77,52),M.Wood,false)
        for i=0,4 do
            part(planter,'Canopy',V(3.65,3.85,3.75),V(x+2.1+math.cos(i*math.pi*.4)*1.05,5.25+(i%2)*.53,-23.1+math.sin(i*math.pi*.4)*1.04),RGB(61+i*6,94+i*4,66+i*4),M.Grass,false,Enum.PartType.Ball,nil)
        end
    end
    local stop=model('Bus stop | timetable and bench',street)
    block(stop,'Timetable pole',-20,.205+3.15,-24.7,.16,6.3,.17,steel,M.Metal,false)
    sign(stop,'Stop timetable',-20,5.45,-24.8,2.22,1.43,'BUS STOP','EVENING SERVICE',pine,ivory)
    for _,x in {-24.55,-21.65} do
        block(stop,'Bench leg',x,.69,-23.8,.17,1.03,.87,ink,M.Metal,false)
        block(stop,'Backrest bracket',x,1.65,-23.29,.12,1.17,.13,ink,M.Metal,false)
    end
    for _,z in {-24.22,-23.88,-23.54} do
        block(stop,'Bench seat slat',-23.1,1.25,z,4.25,.12,.27,RGB(125,93,66),M.Wood,false)
    end
    for _,y in {1.77,2.07} do
        block(stop,'Bench backrest slat',-23.1,y,-23.27,4.25,.24,.15,RGB(125,93,66),M.Wood,false)
    end
    -- A wider city: a facing block, a longer high street, mixed London-style traffic and a skyline.
    local carPaint={RGB(96,120,112),RGB(150,62,52),RGB(214,205,184),RGB(63,83,128),RGB(196,150,70),RGB(48,52,58),RGB(120,110,140)}
    local parkedKinds={'hatch','sedan','suv','taxi','van'}
    for i,spot in {{49,-49,0},{-71,-49,180},{-9,-49,0},{101,-49,180},{-118,-49,0}} do
        local car=Vehicles.build(parkedKinds[i],if parkedKinds[i]=='taxi' then RGB(32,34,38) else carPaint[i],{solid=true})
        car.Name='Parked '..car.Name; car.Parent=street
        car:PivotTo(C(spot[1],.08,spot[2])*CFrame.Angles(0,math.rad(spot[3]),0))
    end
    local bus_red=RGB(178,35,38)
    local traffic: {{model: Model,x: number,z: number,dir: number,speed: number}}={}
    local trafficDefs: {{kind: string, color: Color3, dir: number, x: number}}={
        {kind='bus',color=bus_red,dir=1,x=-190},
        {kind='taxi',color=RGB(32,34,38),dir=1,x=-120},
        {kind='hatch',color=carPaint[1],dir=1,x=-40},
        {kind='suv',color=carPaint[4],dir=1,x=60},
        {kind='sport',color=RGB(236,170,40),dir=1,x=130},
        {kind='taxi',color=RGB(32,34,38),dir=-1,x=-160},
        {kind='bus',color=bus_red,dir=-1,x=-60},
        {kind='sedan',color=carPaint[2],dir=-1,x=20},
        {kind='van',color=carPaint[3],dir=-1,x=100},
        {kind='hatch',color=carPaint[7],dir=-1,x=170},
    }
    for i,def in trafficDefs do
        local car=Vehicles.build(def.kind,def.color,nil)
        local lane=if def.dir>0 then -44.5 else -39.5
        local spd=if def.kind=='bus' then 9 elseif def.kind=='sport' then 22 else 11+(i*5)%9
        car.Name='Traffic '..car.Name
        car:PivotTo(C(def.x,.08,lane)*CFrame.Angles(0,if def.dir>0 then 0 else math.pi,0))
        car.Parent=street
        table.insert(traffic,{model=car,x=def.x,z=lane,dir=def.dir,speed=spd})
    end
    local accumulated=0
    RunService.Heartbeat:Connect(function(dt: number)
        accumulated+=dt
        if accumulated<1/30 then return end
        local step=accumulated; accumulated=0
        for _,t in traffic do
            t.x+=t.dir*t.speed*step
            if t.x>205 then t.x=-205 elseif t.x<-205 then t.x=205 end
            t.model:PivotTo(C(t.x,.08,t.z)*CFrame.Angles(0,if t.dir>0 then 0 else math.pi,0))
        end
    end)
    block(street,'Far sidewalk west',-37,.08,-55,366,.25,10,RGB(147,147,132),M.Concrete,true)
    block(street,'Far sidewalk east',195,.08,-55,50,.25,10,RGB(147,147,132),M.Concrete,true)
    block(street,'Far curb west',-37,.2,-50.3,366,.37,.35,trim,M.Concrete,false)
    block(street,'Far curb east',195,.2,-50.3,50,.37,.35,trim,M.Concrete,false)
    for i=-24,24 do block(street,'Far edge paint',i*9,.09,-49.6,4,.019,.1,RGB(224,224,210),M.SmoothPlastic,false) end
    -- Dusk buildings: a deterministic pattern of lit windows keeps every district different.
    local function cityBlock(name: string,x: number,z: number,w: number,h: number,d: number,color: Color3,faceZ: number,rooftop: boolean)
        local b=model(name,street)
        block(b,'Facade',x,h/2,z,w,h,d,color,M.Brick,true)
        block(b,'Cornice',x,h+.2,z+faceZ*.3,w+.5,.5,d+.8,trim,M.Concrete,false)
        local fz=z+faceZ*(d/2+.07)
        local cols=math.max(2,math.floor(w/4.4)); local rows=math.max(2,math.floor((h-3.2)/5))
        for r=0,rows-1 do for c=0,cols-1 do
            local wx=x+(c-(cols-1)/2)*(w/cols)
            local wy=3.6+r*((h-6)/math.max(rows-1,1))
            local lit=((c*7+r*13+math.floor(math.abs(x))*3)%5)<3
            block(b,'Window',wx,wy,fz,2.5,3.2,.12,if lit then RGB(231,181,111) else RGB(41,56,68),if lit then M.Neon else M.Glass,false)
            if h<30 then block(b,'Window frame',wx,wy-1.7,fz,2.9,.2,.2,trim,M.Concrete,false) end
        end end
        if rooftop then
            block(b,'Rooftop unit',x+w*.2,h+1,z,3.2,1.6,3,steel,M.Metal,false)
            block(b,'Water tank',x-w*.22,h+2.4,z,2.6,3.2,2.6,RGB(112,82,60),M.Wood,false)
        end
    end
    local plaster={RGB(104,92,86),RGB(116,102,84),RGB(82,92,98),RGB(129,106,91),RGB(95,86,102)}
    for i=0,8 do
        local x=-128+i*32
        cityBlock('Opposite shopfront '..i,x,-76,27,15+(i*7)%13,24,plaster[i%#plaster+1],1,i%2==0)
    end
    for i,x in {-73,-97,-121,65,89,113} do
        cityBlock('High street building '..i,x,2,22,12+(i*5)%9,31,plaster[(i+1)%#plaster+1],-1,i%2==1)
    end
    for i=0,6 do
        local x=-150+i*44
        cityBlock('Skyline tower '..i,x,-132,24,46+(i*17)%52,22,RGB(62+(i*9)%20,72+(i*7)%18,84+(i*5)%14),1,false)
    end
    for i=0,4 do
        cityBlock('Back tower '..i,-100+i*50,96,22,40+(i*23)%44,20,RGB(70,76,90),-1,false)
    end
    local function tree(x: number,z: number,scale: number)
        local t=model('Street tree',street)
        block(t,'Trunk',x,2.1*scale,z,.5*scale,4.2*scale,.5*scale,RGB(96,72,52),M.Wood,false)
        for i=0,4 do
            part(t,'Canopy',V(4.1*scale,3.6*scale,4.1*scale),V(x+math.cos(i*1.256)*1.2*scale,(5.4+(i%2)*.6)*scale,z+math.sin(i*1.256)*1.2*scale),RGB(58+i*7,98+i*5,62+i*3),M.Grass,false,Enum.PartType.Ball,nil)
        end
    end
    for i=-9,9 do
        if i%3~=0 and math.abs(i*19+7-158)>14 then tree(i*19+7,-59,1+((i*3)%4)*.08) end
    end
    for i=-8,8 do
        local x=i*22+4
        if math.abs(x-158)<14 then continue end
        block(street,'Far lamp post',x,4.9,-52.5,.28,9.8,.28,ink,M.Metal,false)
        block(street,'Far lamp head',x,9.9,-51.6,.5,.34,1.9,lamp,M.Neon,false)
        if i%2==0 then
            local hydrant=model('Hydrant',street)
            block(hydrant,'Body',x+6,.9,-24,.55,1.4,.55,red,M.Metal,false)
            block(hydrant,'Cap',x+6,1.7,-24,.7,.22,.7,red,M.Metal,false)
        end
        if i%3==0 then
            block(street,'Waste bin',x-5,1.0,-24,1.1,1.7,1.1,RGB(52,70,62),M.Metal,false)
        end
    end
    -- Traffic light by the shop crossing.
    block(street,'Signal pole',34.5,4.2,-26.3,.3,8.4,.3,ink,M.Metal,false)
    block(street,'Signal head',34.5,8.2,-26.3,.9,2.4,.7,ink,M.Metal,false)
    block(street,'Signal red',34.5,8.95,-26.62,.5,.5,.1,red,M.Neon,false)
    block(street,'Signal green',34.5,7.4,-26.62,.5,.5,.1,RGB(110,214,150),M.Neon,false)
    local billboardPost=model('Billboard',street)
    block(billboardPost,'Post',-99,10,-60,.8,20,.8,steel,M.Metal,false)
    sign(billboardPost,'Billboard face',-99,21,-60.5,16,6,'OPEN LATE','CORNER MARKET  /  FRESH & COLD',pine,ivory).Orientation=V(0,180,0)
    -- London: a cross street to the river, a bridge, terraces, a clock tower and small details that make the city read as London.
    local floorModels: {Model}={}
    local roadX=158
    do
        local red2,stone=RGB(190,28,32),RGB(196,178,138)
        local pave=RGB(147,147,132)
        block(street,'Cross street',roadX,.016,-141,24,.13,182,RGB(48,53,58),M.Asphalt,true)
        for i=0,19 do block(street,'Cross street centre line',roadX,.09,-56-i*9,.22,.019,5,RGB(224,224,210),M.SmoothPlastic,false) end
        for _,side in {-1,1} do
            block(street,'Cross street pavement',roadX+side*15,.08,-141,6,.25,182,pave,M.Concrete,true)
            block(street,'Cross street curb',roadX+side*12.18,.2,-141,.35,.37,182,trim,M.Concrete,false)
        end
        for i=0,6 do
            local z=-64-i*26
            for _,side in {-1,1} do
                block(street,'Cross lamp post',roadX+side*13.4,4.9,z,.28,9.8,.28,ink,M.Metal,false)
                block(street,'Cross lamp head',roadX+side*12.6,9.8,z,1.7,.3,.5,lamp,M.Neon,false)
                if i%2==1 then tree(roadX+side*14.5,z-13,1) end
            end
        end
        -- The river, stone embankments that keep walkers out of the water, and a bridge the cars can cross.
        local river=part(street,'River',V(440,.1,44),C(0,.01,-180),RGB(52,96,118),M.SmoothPlastic,false,nil,.1); river.Reflectance=.25
        for _,z in {-157.2,-202.8} do
            block(street,'Embankment wall',-37,.8,z,366,1.6,1.2,RGB(120,118,108),M.Concrete,true)
            block(street,'Embankment wall',195,.8,z,50,1.6,1.2,RGB(120,118,108),M.Concrete,true)
        end
        local bridge=model('Tower-style bridge',street)
        for _,side in {-1,1} do
            block(bridge,'Parapet',roadX+side*12.4,.9,-180,.5,1.6,47,RGB(110,112,108),M.Concrete,true)
            for i=0,5 do block(bridge,'Bridge lamp',roadX+side*12.4,2.6,-160-i*8.4,.3,2.4,.3,ink,M.Metal,false) end
        end
        for _,z in {-170,-190} do
            for _,side in {-1,1} do
                block(bridge,'Tower leg',roadX+side*18,15,z,5,30,6,RGB(168,160,140),M.Concrete,true)
                for k=0,3 do block(bridge,'Turret',roadX+side*18,31+k*1.6,z,4-k*.9,1.6,4-k*.9,RGB(46,96,160),M.Metal,false) end
                block(bridge,'Gold finial',roadX+side*18,38,z,.4,2,.4,RGB(214,170,72),M.Metal,false)
                for _,y in {6,12,18,24} do block(bridge,'Tower slit',roadX+side*18,y,z-3.05,.9,2.6,.1,ink,M.Metal,false) end
            end
            block(bridge,'High girder',roadX,27,z,36,1.3,2,RGB(46,96,160),M.Metal,false)
        end
        block(bridge,'High walkway',roadX,29.6,-180,36,1,26,RGB(46,96,160),M.Metal,false)
        for i=-4,4 do block(bridge,'Walkway truss',roadX+i*4,28.3,-180,.3,1.6,26,RGB(46,96,160),M.Metal,false) end
        -- Brick terraces along both sides of the cross street.
        local brickTones={RGB(156,98,72),RGB(176,146,104),RGB(214,206,190),RGB(132,68,58),RGB(166,124,92)}
        local doorTones={RGB(24,43,74),RGB(32,70,52),RGB(120,28,36),RGB(24,26,30)}
        local function terraceHouse(name: string,faceX: number,dir: number,z: number,index: number)
            local h=model(name,street)
            local tone=brickTones[index%#brickTones+1]
            local height=13+(index%3)
            block(h,'House wall',faceX-dir*4.5,height/2,z,9,height,6,tone,M.Brick,true)
            local function fb(n: string,dx: number,y: number,dz: number,sx: number,sy: number,sz: number,color: Color3,mat: Enum.Material,solid: boolean?): Part
                return block(h,n,faceX+dir*dx,y,z+dz,sx,sy,sz,color,mat,solid==true)
            end
            fb('Stone steps',.9,.45,-1,1.8,.7,2.6,RGB(150,148,140),M.Concrete,true)
            fb('Front door',.08,2.5,-1,.16,3.8,1.7,doorTones[index%#doorTones+1],M.Wood)
            fb('Door fanlight',.1,4.6,-1,.12,.6,1.7,RGB(231,181,111),M.Neon)
            fb('Door surround',.14,2.6,-1,.1,4.2,2.2,RGB(232,228,214),M.Concrete)
            fb('Bay window',.6,2.9,1.7,1.2,3.4,2.4,RGB(232,228,214),M.Concrete)
            fb('Bay glass',1.22,2.9,1.7,.08,2.7,1.9,if (index+1)%3==0 then RGB(41,56,68) else RGB(231,181,111),if (index+1)%3==0 then M.Glass else M.Neon)
            for fl,y in {7,10.6} do
                for _,dz in {-1.7,1.7} do
                    local lit=(index+fl+(if dz>0 then 1 else 0))%3~=0
                    fb('Sash window',.1,y,dz,.14,2.5,1.7,if lit then RGB(231,181,111) else RGB(41,56,68),if lit then M.Neon else M.Glass)
                    fb('Window frame',.16,y,dz,.1,2.8,2.0,RGB(232,228,214),M.Concrete)
                    fb('Window sill',.4,y-1.4,dz,.6,.2,2.3,RGB(232,228,214),M.Concrete)
                end
            end
            fb('Cornice',.35,height+.3,0,.9,.6,6.3,RGB(232,228,214),M.Concrete)
            fb('Front railing',2.6,1.1,0,.1,1.2,6,ink,M.Metal)
            local stack=block(h,'Chimney stack',faceX-dir*6.5,height+1.8,z,1.6,3.2,1.8,RGB(132,68,58),M.Brick,false)
            for _,dz in {-.4,.4} do part(h,'Chimney pot',V(1.1,.7,.7),C(stack.Position.X,height+3.8,z+dz)*CFrame.Angles(0,0,math.pi/2),RGB(190,98,60),M.Concrete,false,Enum.PartType.Cylinder,nil) end
        end
        for k=0,8 do
            terraceHouse('West terrace house '..k,138,1,-97-k*6,k)
            terraceHouse('East terrace house '..k,178,-1,-97-k*6,k+2)
        end
        -- Small London details: red phone boxes, pillar boxes, an Underground sign and street names.
        local function phoneBox(x: number,z: number)
            local b=model('Red telephone box',street)
            for _,dx in {-.9,.9} do for _,dz in {-.9,.9} do block(b,'Corner post',x+dx,2.1,z+dz,.22,4.2,.22,red2,M.Metal,false) end end
            block(b,'Base',x,.65,z,2,1.3,2,red2,M.Metal,true)
            block(b,'Roof',x,4.35,z,2.3,.35,2.3,red2,M.Metal,false)
            block(b,'Crown',x,4.7,z,1.7,.35,1.7,red2,M.Metal,false)
            block(b,'Crown top',x,5,z,1.1,.3,1.1,red2,M.Metal,false)
            sign(b,'Telephone sign',x,4.05,z-1.06,1.7,.42,'TELEPHONE',nil,ivory,red2)
            for _,side in {-1,1} do
                block(b,'Glass',x+side*.98,2.9,z,.06,2.7,1.7,RGB(156,191,188),M.Glass,false).Transparency=.5
                block(b,'Glass',x,2.9,z+side*.98,1.7,2.7,.06,RGB(156,191,188),M.Glass,false).Transparency=.5
                for _,y in {2.1,2.9,3.7} do block(b,'Glazing bar',x+side*1,y,z,.08,.08,1.8,red2,M.Metal,false) end
            end
            local lampPart=block(b,'Phone lamp',x,3.9,z,.5,.2,.5,lamp,M.Neon,false)
            local glow=Instance.new('PointLight'); glow.Color=lamp; glow.Brightness=.7; glow.Range=9; glow.Shadows=false; glow.Parent=lampPart
        end
        phoneBox(-58,-25.2); phoneBox(62,-25.2); phoneBox(roadX-17.5,-53.2)
        local function pillarBox(x: number,z: number)
            local b=model('Pillar box',street)
            part(b,'Pillar',V(3.2,1.7,1.7),C(x,1.85,z)*CFrame.Angles(0,0,math.pi/2),red2,M.Metal,true,Enum.PartType.Cylinder,nil)
            part(b,'Cap',V(.3,1.95,1.95),C(x,3.55,z)*CFrame.Angles(0,0,math.pi/2),red2,M.Metal,false,Enum.PartType.Cylinder,nil)
            block(b,'Slot',x,2.8,z-.86,1.1,.18,.06,ink,M.Metal,false)
            block(b,'Plaque',x,2.2,z-.86,.9,.5,.05,ivory,M.SmoothPlastic,false)
        end
        pillarBox(80,-25.2); pillarBox(-96,-25.2)
        local function tubeSign(x: number,z: number)
            local t=model('Underground entrance sign',street)
            block(t,'Post',x,3.7,z,.3,7.4,.3,ink,M.Metal,false)
            part(t,'Roundel ring',V(.3,4.4,4.4),C(x,8.1,z)*CFrame.Angles(0,math.pi/2,0),RGB(220,36,31),M.Metal,false,Enum.PartType.Cylinder,nil)
            part(t,'Roundel centre',V(.34,2.9,2.9),C(x,8.1,z)*CFrame.Angles(0,math.pi/2,0),RGB(235,235,230),M.SmoothPlastic,false,Enum.PartType.Cylinder,nil)
            sign(t,'Roundel bar',x,8.1,z-.22,5.6,1,'UNDERGROUND',nil,RGB(32,60,130),ivory)
        end
        tubeSign(108,-25.4)
        block(street,'Street name post',140,3.3,-51.6,.25,6.6,.25,ink,M.Metal,false)
        sign(street,'Street name',140,6.2,-51.9,7.6,1.5,'CORNER LANE','LONDON  SE1',ivory,ink)
        -- A clock tower landmark with four lit faces.
        local tx,tz=-178,-78
        local tower=model('Clock tower',street)
        block(tower,'Tower shaft',tx,17,tz,11,34,11,stone,M.Concrete,true)
        for _,dx in {-5.6,5.6} do for _,dz in {-5.6,5.6} do block(tower,'Buttress',tx+dx,18,tz+dz,1.4,36,1.4,RGB(178,160,122),M.Concrete,false) end end
        block(tower,'Clock room',tx,41,tz,12.6,14,12.6,stone,M.Concrete,true)
        block(tower,'Belfry cornice',tx,48.4,tz,14,.9,14,RGB(178,160,122),M.Concrete,false)
        block(tower,'Balcony ledge',tx,34.2,tz,13.4,.7,13.4,RGB(178,160,122),M.Concrete,false)
        for k=0,3 do
            local face=C(tx,0,tz)*CFrame.Angles(0,k*math.pi/2,0)
            for _,y in {7,13,19,25,30} do
                part(tower,'Window slit',V(1.1,3,.2),face*C(0,y,-5.55),RGB(41,56,68),M.Glass,false,nil,nil)
            end
            part(tower,'Clock rim',V(.4,9.6,9.6),face*C(0,41,-6.4)*CFrame.Angles(0,math.pi/2,0),RGB(214,170,72),M.Metal,false,Enum.PartType.Cylinder,nil)
            part(tower,'Clock face',V(.44,8.6,8.6),face*C(0,41,-6.5)*CFrame.Angles(0,math.pi/2,0),ivory,M.Neon,false,Enum.PartType.Cylinder,nil)
            for hr=0,11 do
                local a=math.rad(hr*30)
                part(tower,'Hour mark',V(.3,(if hr%3==0 then 1.1 else .6),.14),face*C(math.sin(a)*3.7,41+math.cos(a)*3.7,-6.78)*CFrame.Angles(0,0,a),ink,M.Metal,false,nil,nil)
            end
            part(tower,'Hour hand',V(.34,2.4,.16),face*C(0,41,-6.86)*CFrame.Angles(0,0,math.rad(185))*C(0,1.2,0),ink,M.Metal,false,nil,nil)
            part(tower,'Minute hand',V(.26,3.4,.16),face*C(0,41,-6.94)*CFrame.Angles(0,0,math.rad(60))*C(0,1.7,0),ink,M.Metal,false,nil,nil)
        end
        local roofTone=RGB(58,92,84)
        for k,s in {{13.6,1.2},{11,3},{8.4,3},{5.6,3},{3,3}} do
            block(tower,'Tower roof',tx,49.6+(k-1)*2.6+s[2]/2,tz,s[1],s[2],s[1],roofTone,M.Metal,false)
        end
        block(tower,'Gold spire',tx,63,tz,.5,5.2,.5,RGB(214,170,72),M.Metal,false)
    end
    -- Car dealership kiosk on the sidewalk, with a display car on a turntable and a bay on the road in front of it.
    do
        local dealer=model('Car dealership',street)
        local teal=RGB(36,84,98)
        block(dealer,'Forecourt paving',-82,.24,-21.6,26,.07,9.6,RGB(120,122,118),M.Concrete,false)
        block(dealer,'Dealer counter',-73,1.9,-19.6,7,3.2,2.2,teal,M.Metal,true)
        block(dealer,'Counter top',-73,3.6,-19.6,7.4,.22,2.6,ink,M.Granite,false)
        block(dealer,'Key rack',-73,5,-18.6,5,2.2,.2,ink,M.Metal,false)
        for i=-2,2 do block(dealer,'Key fob',-73+i*.9,5.2,-18.45,.3,.5,.1,lamp,M.Neon,false) end
        for _,x in {-76.9,-69.1} do block(dealer,'Canopy post',x,3.7,-23.7,.4,7.4,.4,ink,M.Metal,true) end
        block(dealer,'Canopy roof',-73,7.6,-20.8,9.4,.4,7.2,teal,M.Metal,false)
        sign(dealer,'Dealer sign',-73,6.3,-24.5,8.6,1.5,'CAR DEALER','BUY WITH GEMS',teal,ivory)
        local turntable=part(dealer,'Turntable',V(.4,12,12),C(-89,.6,-21.6)*CFrame.Angles(0,0,math.pi/2),RGB(60,64,68),M.Metal,true,Enum.PartType.Cylinder,nil)
        turntable.Name='Turntable'
        local display=Vehicles.build('sport',RGB(236,170,40),nil)
        display.Name='Display car'; display.Parent=dealer
        display:PivotTo(C(-89,.8,-21.6)*CFrame.Angles(0,math.rad(18),0))
    end
    -- Optional extension floors, built once and attached to the shop when the owner buys them.
    do
        for level=2,3 do
            local f=Instance.new('Model'); f.Name='Floor '..level..' extension'
            local y0=12.62+(level-2)*11.9
            local h=11.2; local cy=y0+h/2
            block(f,'Front wall',0,cy,-18,53,h,.72,brick,M.Brick,true)
            block(f,'Back wall',0,cy,18,53,h,.65,ivory,M.Brick,true)
            for _,x in {-26,26} do block(f,'Side wall',x,cy,0,.62,h,36,ivory,M.Brick,true) end
            block(f,'Roof slab',0,y0+h+.33,0,53.6,.65,36.8,ink,M.Concrete,true)
            block(f,'Cornice',0,y0+h+.55,-18.4,54,.6,1.2,trim,M.Concrete,false)
            for i=-4,4 do
                local x=i*5.6
                block(f,'Window frame',x,cy+.4,-18.4,3.4,5.2,.2,ink,M.Metal,false)
                block(f,'Lit window',x,cy+.4,-18.52,3,4.8,.1,RGB(231,181,111),M.Neon,false)
                block(f,'Mullion',x,cy+.4,-18.58,.12,4.8,.08,ink,M.Metal,false)
                block(f,'Window sill',x,cy-2.2,-18.7,3.8,.22,.6,trim,M.Concrete,false)
            end
            if level==2 then
                sign(f,'Floor sign',0,y0+.8,-18.6,14,1.5,'FLOOR 2','STOCKROOM  /  OFFICE',ink,ivory)
            else
                sign(f,'Floor sign',0,y0+.8,-18.6,14,1.5,'ROOFTOP CAFE','FLOOR 3  /  OPEN LATE',pine,ivory)
                local deck=y0+h+.66
                block(f,'Terrace rail',0,deck+.55,-17.4,52,.14,.14,steel,M.Metal,false)
                for i=-12,12 do block(f,'Rail post',i*2.1,deck+.28,-17.4,.12,.56,.12,steel,M.Metal,false) end
                for i,x in {-18,-6,6,18} do
                    block(f,'Cafe planter',x,deck+.4,-15.6,2.6,.8,1.2,brick,M.Concrete,false)
                    part(f,'Parasol pole',V(3.4,.18,.18),C(x+(if i%2==0 then 3 else -3),deck+1.7,-6)*CFrame.Angles(0,0,math.pi/2),steel,M.Metal,false,Enum.PartType.Cylinder,nil)
                    part(f,'Parasol canopy',V(.22,5.6,5.6),C(x+(if i%2==0 then 3 else -3),deck+3.5,-6)*CFrame.Angles(0,0,math.pi/2),if i%2==0 then pine else ivory,M.Fabric,false,Enum.PartType.Cylinder,nil)
                    block(f,'Cafe table',x+(if i%2==0 then 3 else -3),deck+.95,-6,2,.14,2,RGB(125,93,66),M.Wood,false)
                end
                for i=-10,10 do block(f,'String light',i*2.4,deck+3.9-math.abs(math.sin(i*.6))*.35,-14,.22,.22,.22,lamp,M.Neon,false) end
            end
            f.Parent=nil
            table.insert(floorModels,f)
        end
    end
    local function setFloors(count: number)
        for i,f in floorModels do f.Parent=if count>=i+1 then world else nil end
    end
    local spill=part(props,'Spill puddle',V(.047,2.4,3.5),C(5,.363,1)*CFrame.Angles(0,0,math.pi/2),RGB(139,177,175),M.Glass,false,Enum.PartType.Cylinder,1)
    local breaker=block(props,'Breaker cabinet',7,4.35,17.56,2.05,2.3,.58,grey,M.Metal,false)
    local breakerLamp=block(breaker,'Status lamp',7,4.75,17.23,.24,.22,.13,RGB(132,221,178),M.Neon,false)
    local spawn=Instance.new('SpawnLocation'); spawn.Name='Staff entrance'; spawn.Size=V(5,.15,5)
    spawn.Position=V(4,.44,-11); spawn.Anchored=true; spawn.Transparency=1; spawn.Neutral=true
    spawn.Duration=0; spawn.CanCollide=false; spawn.CanTouch=false; spawn.Parent=world
    interact('Board',4,3,-15.1,'Shift board','Open shop',nil)
    interact('Register',-14,3.0,-6.9,'Checkout','Serve next customer',.38)
    interact('Stock',13.8,3.7,11.65,'Supplier: groceries','Buy groceries',1.05)
    interact('StockFrozen',10.6,3.7,11.65,'Supplier: frozen','Buy frozen crate',1.05)
    interact('Tote',14.1,2.65,-5.3,'Insulated tote','Stage cooler',.85)
    interact('Phone',20.6,3.6,9.88,'Service desk','Call technician',.74)
    interact('Dealer',-73,4.4,-21.6,'Car dealer','Browse cars',nil)
    interact('Mop',5,2.65,1,'Spilled drink','Mop spill',1.1)
    interact('Breaker',7,3.9,16.4,'Breaker panel','Restore power',1.1)
    prompts.Mop.Enabled=false; prompts.Breaker.Enabled=false
    interact('Freezer',16.8,3.64,-1.65,'Freezer','Inspect',nil)
    interact('PickGrocery',-9,3.1,6,'Grocery aisle','Pick up groceries',.3)
    interact('PickFrozen',16.8,2.7,.2,'Frozen shelf','Pick up frozen',.3)
    sign(shell,'Shift board plaque',4.55,5.4,-17.46,4.2,1.58,'SHIFT BOARD','OPEN  /  CLOSE',ink,ivory).Orientation=V(0,180,0)
    sign(shell,'Stockroom plaque',13.7,6.1,17.58,8,1.46,'DELIVERIES','CHECK STOCK',ink,ivory)
    local template = Workspace:FindFirstChild('SpawnLocation')
    if template and template:IsA('SpawnLocation') then template.Enabled=false end
    world.Parent=Workspace
    return {world=world, actors=actors, prompts=prompts, stock=products, indicator=coldIndicator, fog=fog, beacon=beacon, warningLight=warningLight, spill=spill, breakerLamp=breakerLamp, circuit=circuit, bus=bus, busStop=arrivePivot, spawn=spawn, setFloors=setFloors, bay={x=-73,z=-33,heading=0}}
end
return World
