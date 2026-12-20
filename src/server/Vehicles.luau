--!strict
-- Builds drivable and decorative vehicles from parts. Length runs along X, the front is +X and the driver sits on the right.
local Vehicles = {}
local V, C, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local M = Enum.Material
local ink, steel, tint, ivory = RGB(27,32,36), RGB(150,158,160), RGB(62,86,98), RGB(247,224,181)
export type Spec = {name: string, L: number, W: number, bodyH: number, cabL: number, cabH: number, cabX: number, wheel: number, top: number, accel: number, brake: number, turn: number}
local specs: {[string]: Spec} = {
    hatch = {name='City Hatch', L=8.8, W=4.1, bodyH=1.6, cabL=5.2, cabH=2.4, cabX=-.5, wheel=.78, top=62, accel=26, brake=48, turn=1.9},
    sedan = {name='Saloon', L=10.6, W=4.3, bodyH=1.6, cabL=5.4, cabH=2.4, cabX=-.8, wheel=.8, top=72, accel=28, brake=50, turn=1.8},
    suv = {name='Country SUV', L=10.8, W=4.7, bodyH=2.2, cabL=7.4, cabH=2.2, cabX=-.7, wheel=1, top=66, accel=24, brake=48, turn=1.6},
    taxi = {name='Black Cab', L=10.4, W=4.4, bodyH=1.8, cabL=6.6, cabH=2.7, cabX=-.5, wheel=.82, top=64, accel=24, brake=48, turn=1.8},
    van = {name='Delivery Van', L=11.4, W=4.6, bodyH=3.6, cabL=3.4, cabH=1.5, cabX=3.6, wheel=.9, top=56, accel=20, brake=44, turn=1.5},
    sport = {name='Sprint Coupe', L=10.4, W=4.5, bodyH=1.2, cabL=4.2, cabH=2.4, cabX=-1, wheel=.78, top=98, accel=38, brake=60, turn=2.1},
    bus = {name='Double-decker', L=24, W=5.9, bodyH=7, cabL=0, cabH=0, cabX=0, wheel=1.15, top=34, accel=10, brake=26, turn=1},
}
function Vehicles.spec(kind: string): Spec
    return specs[kind] or specs.hatch
end
local function box(parent: Instance, name: string, cx: number, cy: number, cz: number, sx: number, sy: number, sz: number, color: Color3, mat: Enum.Material, collide: boolean): Part
    local p = Instance.new('Part'); p.Name = name; p.Size = V(sx, sy, sz); p.CFrame = C(cx, cy, cz)
    p.Color = color; p.Material = mat; p.Anchored = true; p.CanCollide = collide; p.CanTouch = false; p.CanQuery = collide
    p.CastShadow = sx * sy * sz > 1.2; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
    p.Parent = parent
    return p
end
local function cylinder(parent: Instance, name: string, cx: number, cy: number, cz: number, thick: number, diameter: number, color: Color3, mat: Enum.Material): Part
    local p = Instance.new('Part'); p.Name = name; p.Shape = Enum.PartType.Cylinder; p.Size = V(thick, diameter, diameter)
    p.CFrame = C(cx, cy, cz) * CFrame.Angles(0, math.pi / 2, 0); p.Color = color; p.Material = mat
    p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false; p.CastShadow = false; p.Parent = parent
    return p
end
local function label(part: Part, face: Enum.NormalId, text: string, color: Color3, bg: Color3?)
    local gui = Instance.new('SurfaceGui'); gui.Face = face; gui.CanvasSize = Vector2.new(160, 60)
    gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; gui.MaxDistance = 60; gui.Parent = part
    local t = Instance.new('TextLabel'); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = if bg then 0 else 1
    if bg then t.BackgroundColor3 = bg end
    t.Text = text; t.TextColor3 = color; t.Font = Enum.Font.GothamBold; t.TextScaled = true; t.Parent = gui
end
local function wheels(m: Model, xs: {number}, z: number, r: number)
    for _, x in xs do
        for _, side in {-1, 1} do
            cylinder(m, 'Tyre', x, r, side * z, .75, 2 * r, RGB(24,25,27), M.Rubber)
            cylinder(m, 'Alloy wheel', x, r, side * (z + .02), .8, r * 1.15, steel, M.Metal)
            cylinder(m, 'Hub cap', x, r, side * (z + .05), .82, r * .35, RGB(210,210,205), M.Metal)
        end
    end
end
local function lamps(m: Model, L: number, W: number, y: number, headY: number)
    for _, side in {-1, 1} do
        box(m, 'Headlamp', L / 2 + .05, headY, side * (W / 2 - .85), .14, .55, 1, ivory, M.Neon, false)
        box(m, 'Tail lamp', -L / 2 - .05, y, side * (W / 2 - .85), .14, .5, 1, RGB(210,40,40), M.Neon, false)
    end
end
local function plates(m: Model, L: number, y: number)
    local front = box(m, 'Front plate', L / 2 + .09, y, 0, .08, .55, 1.7, ivory, M.SmoothPlastic, false)
    label(front, Enum.NormalId.Right, 'LDN 26', ink, nil)
    local back = box(m, 'Rear plate', -L / 2 - .09, y, 0, .08, .55, 1.7, RGB(240,200,50), M.SmoothPlastic, false)
    label(back, Enum.NormalId.Left, 'CS 26', ink, nil)
end
local function seatFor(m: Model, x: number, y: number, z: number)
    local seat = Instance.new('Seat'); seat.Name = 'DriverSeat'; seat.Size = V(2, .4, 2)
    seat.CFrame = C(x, y, z) * CFrame.Angles(0, -math.pi / 2, 0); seat.Transparency = 1
    seat.Anchored = true; seat.CanCollide = false; seat.CanTouch = false; seat.CanQuery = false; seat.Parent = m
    -- The visible seat and dashboard sit inside the glass.
    box(m, 'Seat cushion', x, y - .1, z, 1.9, .5, 1.9, RGB(46,48,52), M.Fabric, false)
    box(m, 'Seat back', x - .9, y + 1, z, .4, 2, 1.9, RGB(46,48,52), M.Fabric, false)
    box(m, 'Passenger seat', x, y - .1, -z, 1.9, .5, 1.9, RGB(46,48,52), M.Fabric, false)
    box(m, 'Passenger seat back', x - .9, y + 1, -z, .4, 2, 1.9, RGB(46,48,52), M.Fabric, false)
    box(m, 'Dashboard', x + 2.2, y + .9, 0, 1, .9, 4, RGB(35,38,42), M.SmoothPlastic, false)
    cylinder(m, 'Steering wheel', x + 1.6, y + 1.5, z, .16, 1.3, ink, M.SmoothPlastic).CFrame = C(x + 1.6, y + 1.5, z) * CFrame.Angles(0, 0, math.rad(-35))
end
local function bus(m: Model, color: Color3)
    local sp = specs.bus
    local L, W, r = sp.L, sp.W, sp.wheel
    box(m, 'Lower deck', 0, 2.6, 0, L, 3.4, W, color, M.Metal, false)
    box(m, 'Upper deck', -.4, 6.0, 0, L - .8, 3.2, W - .2, color, M.Metal, false)
    box(m, 'Roof', -.4, 7.7, 0, L - 1, .35, W - .5, RGB(215,215,210), M.Metal, false)
    box(m, 'Skirt', 0, 1.0, 0, L, .6, W + .04, ink, M.Metal, false)
    for _, deck in {{4.1, 1.5}, {6.2, 1.6}} do
        for _, side in {-1, 1} do
            box(m, 'Window band', -.6, deck[1], side * (W / 2 + .03), L - 3.5, deck[2], .08, tint, M.Glass, false)
            for i = -4, 4 do box(m, 'Window pillar', -.6 + i * 2.5, deck[1], side * (W / 2 + .06), .3, deck[2], .08, color, M.Metal, false) end
        end
        box(m, 'Windscreen', L / 2 + .03, deck[1], 0, .08, deck[2], W - .8, tint, M.Glass, false)
    end
    for _, side in {-1, 1} do
        local ad = box(m, 'Side advert', -.6, 2.5, side * (W / 2 + .04), L - 8, 1.5, .08, RGB(238,228,200), M.SmoothPlastic, false)
        label(ad, if side == 1 then Enum.NormalId.Back else Enum.NormalId.Front, 'CORNER MARKET  -  OPEN LATE', RGB(26,94,87), nil)
    end
    local dest = box(m, 'Destination blind', L / 2 + .06, 7.2, 0, .08, .7, 3.4, ink, M.SmoothPlastic, false)
    label(dest, Enum.NormalId.Right, '38 VICTORIA', RGB(255,184,70), ink)
    lamps(m, L, W, 2.3, 2.1)
    box(m, 'Front bumper', L / 2 + .12, 1.0, 0, .3, .5, W, ink, M.Metal, false)
    wheels(m, {L / 2 - 4.2, -L / 2 + 4.2}, W / 2 - .2, r)
    local plate = box(m, 'Rear plate', -L / 2 - .09, 1.3, 0, .08, .55, 1.7, RGB(240,200,50), M.SmoothPlastic, false)
    label(plate, Enum.NormalId.Left, 'LT 38', ink, nil)
end
local function van(m: Model, color: Color3, bottom: number)
    local sp = specs.van
    local L, W = sp.L, sp.W
    box(m, 'Cargo box', -1.7, bottom + 2.1, 0, L - 4.4, 4.2, W, color, M.Metal, false)
    box(m, 'Cab', L / 2 - 2.2, bottom + 1.3, 0, 4.4, 2.6, W, color, M.Metal, false)
    box(m, 'Cab glass', L / 2 - 1.5, bottom + 3.0, 0, 3, 1.5, W - .7, tint, M.Glass, false).Transparency = .3
    box(m, 'Cab roof', L / 2 - 2, bottom + 3.85, 0, 3.6, .22, W - .3, color, M.Metal, false)
    box(m, 'Roof vent', -3, bottom + 4.4, 0, 1.4, .3, 1.4, steel, M.Metal, false)
    for _, side in {-1, 1} do
        box(m, 'Sliding door seam', 0, bottom + 2, side * (W / 2 + .02), .08, 3.6, .05, ink, M.Metal, false)
        box(m, 'Blue stripe', -1.7, bottom + 1.1, side * (W / 2 + .03), L - 4.5, .5, .05, RGB(26,94,87), M.SmoothPlastic, false)
    end
    box(m, 'Rear door seam', -L / 2 + .02, bottom + 2, 0, .06, 3.8, .06, ink, M.Metal, false)
    box(m, 'Front bumper', L / 2 + .12, bottom + .4, 0, .3, .6, W, ink, M.Metal, false)
    box(m, 'Rear bumper', -L / 2 - .12, bottom + .4, 0, .3, .6, W, ink, M.Metal, false)
end
-- opts: solid makes the body collide, moving welds every part to an invisible root so one CFrame drives the car, seat adds a driver seat.
function Vehicles.build(kind: string, color: Color3, opts: {solid: boolean?, moving: boolean?, seat: boolean?}?): Model
    local o = opts or {}
    local sp = specs[kind] or specs.hatch
    local m = Instance.new('Model'); m.Name = sp.name
    m:SetAttribute('Kind', kind)
    local origin = box(m, 'Origin', 0, 0, 0, .3, .3, .3, ink, M.SmoothPlastic, false)
    origin.Transparency = 1; origin.CastShadow = false; origin.CanQuery = false
    m.PrimaryPart = origin
    local L, W, r = sp.L, sp.W, sp.wheel
    local bottom = r * .9 + .15
    if kind == 'bus' then
        bus(m, color)
        origin.CanQuery = false
    else
        local top = bottom + sp.bodyH
        local body = box(m, 'Body', 0, bottom + sp.bodyH / 2, 0, L, sp.bodyH, W, color, M.Metal, o.solid == true)
        body.Name = 'Body'
        box(m, 'Sill', 0, bottom + .15, 0, L - .6, .3, W + .06, ink, M.Metal, false)
        if kind == 'van' then
            van(m, color, bottom)
        else
            box(m, 'Glass cabin', sp.cabX, top + sp.cabH / 2, 0, sp.cabL, sp.cabH, W - .7, tint, M.Glass, false).Transparency = .3
            box(m, 'Roof', sp.cabX, top + sp.cabH + .11, 0, sp.cabL + .3, .24, W - .3, color, M.Metal, false)
            for _, ex in {-1, 1} do
                for _, side in {-1, 1} do
                    box(m, 'Pillar', sp.cabX + ex * sp.cabL / 2, top + sp.cabH / 2, side * (W / 2 - .33), .34, sp.cabH, .34, color, M.Metal, false)
                end
            end
            box(m, 'Hood line', sp.cabX + sp.cabL / 2 + (L / 2 - sp.cabX - sp.cabL / 2) / 2, top + .02, 0, L / 2 - sp.cabX - sp.cabL / 2, .06, W - .4, RGB(255,255,255), M.Metal, false).Transparency = .8
        end
        lamps(m, L, W, bottom + sp.bodyH * .55, bottom + sp.bodyH * .62)
        box(m, 'Front bumper', L / 2 + .1, bottom + .4, 0, .3, .62, W, ink, M.Metal, false)
        box(m, 'Rear bumper', -L / 2 - .1, bottom + .4, 0, .3, .62, W, ink, M.Metal, false)
        box(m, 'Grille', L / 2 + .06, bottom + sp.bodyH * .4, 0, .1, .6, 1.8, RGB(18,20,22), M.Metal, false)
        plates(m, L, bottom + .45)
        for _, side in {-1, 1} do
            box(m, 'Door seam', sp.cabX, bottom + (sp.bodyH + sp.cabH) / 2, side * (W / 2 + .02), .07, sp.bodyH + sp.cabH * .9, .05, ink, M.Metal, false)
            box(m, 'Door handle', sp.cabX + .9, top - .3, side * (W / 2 + .05), .7, .1, .1, steel, M.Metal, false)
            box(m, 'Wing mirror', sp.cabX + sp.cabL / 2 - .2, top + .8, side * (W / 2 + .35), .35, .45, .55, color, M.Metal, false)
        end
        wheels(m, {L / 2 - r - .8, -L / 2 + r + .8}, W / 2 - .05, r)
        if kind == 'taxi' then
            local sign = box(m, 'Roof taxi light', sp.cabX, top + sp.cabH + .65, 0, 1.2, .7, 2.4, RGB(255,196,64), M.Neon, false)
            label(sign, Enum.NormalId.Right, 'TAXI', ink, nil); label(sign, Enum.NormalId.Left, 'TAXI', ink, nil)
            box(m, 'Luggage rack', -L / 2 + 1.3, top + .18, 0, 2, .12, W - .8, steel, M.Metal, false)
        elseif kind == 'suv' then
            for _, side in {-1, 1} do box(m, 'Roof rail', sp.cabX, top + sp.cabH + .4, side * (W / 2 - .9), sp.cabL - .4, .14, .16, steel, M.Metal, false) end
            for i = -2, 2 do box(m, 'Rail cross bar', sp.cabX + i * 1.4, top + sp.cabH + .3, 0, .14, .12, W - 1.6, steel, M.Metal, false) end
            cylinder(m, 'Spare wheel', -L / 2 - .5, bottom + sp.bodyH * .55, 0, .6, r * 1.9, RGB(24,25,27), M.Rubber).CFrame = C(-L / 2 - .5, bottom + sp.bodyH * .55, 0) * CFrame.Angles(0, 0, 0)
        elseif kind == 'sport' then
            for _, side in {-1, 1} do box(m, 'Spoiler post', -L / 2 + .6, top + .6, side * 1.5, .25, 1.0, .25, ink, M.Metal, false) end
            box(m, 'Spoiler wing', -L / 2 + .5, top + 1.18, 0, 1.3, .16, W - .5, ink, M.Metal, false)
            box(m, 'Racing stripe', 0, top + .03, .5, L - .4, .05, .5, RGB(250,250,245), M.SmoothPlastic, false)
            box(m, 'Racing stripe', 0, top + .03, -.5, L - .4, .05, .5, RGB(250,250,245), M.SmoothPlastic, false)
        elseif kind == 'sedan' then
            box(m, 'Chrome trim', 0, bottom + sp.bodyH * .75, 0, L - .5, .1, W + .08, steel, M.Metal, false)
        end
    end
    if o.seat == true and kind ~= 'bus' then
        seatFor(m, sp.cabX - .2, bottom + .45, W * .2)
    end
    if o.moving == true then
        for _, d in m:GetDescendants() do
            if d:IsA('BasePart') and d ~= origin then
                local weld = Instance.new('Weld'); weld.Name = 'CarWeld'; weld.Part0 = origin; weld.Part1 = d
                weld.C0 = origin.CFrame:ToObjectSpace(d.CFrame); weld.C1 = CFrame.new(); weld.Parent = d
                d.Anchored = false; d.Massless = true
            end
        end
    end
    return m
end
return Vehicles
