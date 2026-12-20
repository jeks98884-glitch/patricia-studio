--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInput = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.GameConfig)
local Geo = require(Shared.PlanetGeometry)
local Planet = {}

local function rgb(r: number, g: number, b: number): Color3 return Color3.fromRGB(r, g, b) end
local slate, stone, peak = rgb(72, 54, 90), rgb(164, 107, 120), rgb(231, 181, 145)
local sand, meadow, ridge = rgb(214, 174, 112), rgb(76, 128, 101), rgb(113, 115, 132)
local oceanDeep, oceanLight = rgb(22, 63, 133), rgb(51, 183, 184)
local sunlight = Vector3.new(0.37, 0.77, 0.52).Unit
local compact = UserInput.TouchEnabled and not UserInput.MouseEnabled

local function primitive(parent: Instance, kind: string, size: Vector3, cf: CFrame, tint: Color3, material: Enum.Material?): BasePart
    local p: BasePart
    if kind == "wedge" then
        p = Instance.new("WedgePart")
    else
        local part = Instance.new("Part")
        if kind == "ball" then part.Shape = Enum.PartType.Ball end
        p = part
    end
    p.Anchored = true
    p.CanCollide, p.CanTouch, p.CanQuery = false, false, kind == "wedge" or kind == "block"
    p.CastShadow = false
    p.Material = material or Enum.Material.SmoothPlastic
    p.Color, p.Size, p.CFrame = tint, size, cf
    p.Parent = parent
    return p
end

local function tint(height: number, n: Vector3, seed: number, wet: boolean): Color3
    local light = math.clamp((height + 4) / 10, 0, 1)
    local hash = (seed % 399) / 19
    local variation = math.clamp(0.5 + math.noise(n.X * 9 + hash, n.Y * 9, n.Z * 9) * 0.7, 0.1, 0.9)
    if not wet then return slate:Lerp(stone:Lerp(peak, variation), light) end
    if height < Config.WaterHeight - 0.24 then
        return oceanDeep:Lerp(oceanLight, math.clamp((height + 5) / 5.15, 0, 1) * 0.85)
    elseif height < 1.05 then return sand:Lerp(meadow, math.clamp((height - 0.43) / 0.85, 0, 0.70))
    elseif height > 4.8 then return ridge:Lerp(rgb(213, 217, 231), math.clamp((height - 4.8) / 3.8, 0, 1)) end
    return rgb(38, 91, 77):Lerp(meadow, variation + 0.1):Lerp(ridge, math.clamp((height - 2.5) / 4, 0, 0.6))
end

local function triangle(parent: Instance, a: Vector3, b: Vector3, c: Vector3, color: Color3)
    local ab, ac, bc = b - a, c - a, c - b
    local lab, lac, lbc = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
    if lab > lac and lab > lbc then
        a, c = c, a
    elseif lac > lbc and lac > lab then
        a, b = b, a
    end
    ab, ac, bc = b - a, c - a, c - b
    local cross = ac:Cross(ab)
    if cross.Magnitude < 0.01 then return end
    local right = cross.Unit
    local up, back = bc:Cross(right).Unit, bc.Unit
    local height = math.abs(ab:Dot(up))
    if height < 0.05 then return end
    local u, v = math.abs(ab:Dot(back)), math.abs(ac:Dot(back))
    if u > 0.05 then primitive(parent, "wedge", Vector3.new(0.08, height, u), CFrame.fromMatrix((a + b) * 0.5, right, up, back), color) end
    if v > 0.05 then primitive(parent, "wedge", Vector3.new(0.08, height, v), CFrame.fromMatrix((a + c) * 0.5, -right, up, -back), color) end
end

local function tree(parent: Instance, base: Vector3, normal: Vector3, variant: number, scale: number)
    local cf = Geo.surfaceFrame(base, normal, variant * 1.61)
    local trunk = rgb(105, 72, 74)
    local dark = if variant % 3 == 0 then rgb(80, 128, 125) else rgb(37, 111, 82)
    local light = if variant % 3 == 0 then rgb(152, 216, 178) else rgb(113, 176, 104)
    primitive(parent, "block", Vector3.new(0.66, 2.45, 0.62) * scale, cf * CFrame.new(0, 1.17 * scale, 0) * CFrame.Angles(0, 0, 0.12), trunk)
    if variant % 2 == 0 then
        for i = 1, 3 do
            local width = (4.0 - i * 0.67) * scale
            primitive(parent, "block", Vector3.new(width, 0.95 * scale, width), cf * CFrame.new(0, (1.4 + i * 0.78) * scale, 0) * CFrame.Angles(0.12, i * 0.75, -0.1), dark:Lerp(light, i * 0.24))
        end
    else
        for i = 1, 4 do
            local angle = i * 1.72
            local height = (if i == 4 then 3.3 else 2.55) * scale
            local offset = if i == 4 then 0.16 else 0.85
            primitive(parent, "block", Vector3.new(1.7, 1.85, 1.75) * scale, cf * CFrame.new(math.cos(angle) * offset * scale, height, math.sin(angle) * offset * scale) * CFrame.Angles(angle * 0.3, angle, 0.30), dark:Lerp(light, i * 0.21))
        end
    end
end

local function globe(anchor: BasePart, stage: number, high: boolean): (Model, Model?)
    local seed = anchor:GetAttribute("Seed") :: number
    local world = Instance.new("Model")
    world.Name = "World_" .. anchor.Name
    local wet = stage >= Config.Stages.Hydrated
    local center = anchor.Position
    local craters = Geo.craters(seed)
    local subdivisions = if not high then 0 elseif compact then 7 else 10
    local coreRadius = if high then Config.Radius - 5.8 else Config.Radius
    local sphere = primitive(world, "ball", Vector3.one * coreRadius * 2, CFrame.new(center), if wet then rgb(32, 95, 147) else rgb(112, 84, 103))
    sphere.Name = "Core"
    sphere.CanQuery = true
    if wet and high then
        local seaRadius = Config.Radius + Config.WaterHeight - 0.12
        local sea = primitive(world, "ball", Vector3.one * (seaRadius * 2), CFrame.new(center), oceanDeep:Lerp(oceanLight, 0.18))
        sea.Name = "Ocean"
        sea.CanQuery = true
        sea.Reflectance = 0.055
    end
    if not high then
        local far = Random.new(seed)
        for i = 1, 14 do
            local n = Geo.direction(i, 14, far:NextNumber(0, 0.27))
            local h = Geo.height(n, seed, craters)
            if not wet or h > 1 then
                primitive(world, "ball", Vector3.new(12, 5, 9) * far:NextNumber(0.72, 1.42), Geo.surfaceFrame(center + n * (Config.Radius - 0.9), n, i * 0.8), tint(h, n, seed, wet))
            end
        end
        return world, nil
    end

    local faces = {
        {Vector3.xAxis, Vector3.yAxis, Vector3.zAxis}, {-Vector3.xAxis, Vector3.yAxis, Vector3.zAxis},
        {Vector3.yAxis, Vector3.xAxis, Vector3.zAxis}, {-Vector3.yAxis, Vector3.xAxis, Vector3.zAxis},
        {Vector3.zAxis, Vector3.xAxis, Vector3.yAxis}, {-Vector3.zAxis, Vector3.xAxis, Vector3.yAxis},
    }
    local function vertex(n: Vector3, u: Vector3, v: Vector3, ix: number, iy: number): Vector3
        local direction = (n + u * (2 * ix / subdivisions - 1) + v * (2 * iy / subdivisions - 1)).Unit
        return direction * (Config.Radius + Geo.height(direction, seed, craters))
    end
    local function face(a: Vector3, b: Vector3, c: Vector3)
        local n = (a + b + c).Unit
        local h = (a.Magnitude + b.Magnitude + c.Magnitude) / 3 - Config.Radius
        if not wet or math.max(a.Magnitude, b.Magnitude, c.Magnitude) > Config.Radius + Config.WaterHeight - 0.65 then
            local slope = (b - a):Cross(c - a).Unit
            if slope:Dot(n) < 0 then slope = -slope end
            local key = math.clamp(slope:Dot(sunlight) * 0.5 + 0.5, 0, 1)
            local color = tint(h, n, seed, wet)
            color = color:Lerp(rgb(34, 31, 67), (1 - key) * 0.34):Lerp(rgb(255, 223, 196), key * 0.14)
            triangle(world, center + a, center + b, center + c, color)
        end
    end
    for _, axes in faces do
        local vertices: {{Vector3}} = {}
        for x = 0, subdivisions do
            vertices[x + 1] = {}
            for y = 0, subdivisions do
                vertices[x + 1][y + 1] = vertex(axes[1], axes[2], axes[3], x, y)
            end
        end
        for x = 1, subdivisions do
            for y = 1, subdivisions do
                local a, b, c, d = vertices[x][y], vertices[x + 1][y], vertices[x][y + 1], vertices[x + 1][y + 1]
                face(a, b, c)
                face(b, d, c)
            end
        end
    end

    local random = Random.new(seed)
    local phase = random:NextNumber(0, 6.28)
    local treeNormal, treeHeight = Geo.starterTree(seed, craters)
    tree(world, center + treeNormal * (Config.Radius + treeHeight - 0.8), treeNormal, 7, 1.25)
    local plants = if stage >= Config.Stages.Verdant then 47 elseif wet then 13 else 0
    for i = 1, 65 do
        local n = Geo.direction(i, 65, phase + 0.38)
        local h = Geo.height(n, seed, craters)
        local cf = Geo.surfaceFrame(center + n * (Config.Radius + h - 0.75), n, i * 0.83)
        if h > 1.9 and h < 4.9 and i <= plants and n:Dot(treeNormal) < 0.98 then
            tree(world, cf.Position, n, i, Random.new(seed + i * 3299):NextNumber(0.60, 1.08))
        elseif i % 3 == 0 and (not wet or h > 0.75) then
            local scale = Random.new(seed + i * 9931):NextNumber(0.57, 1.65)
            primitive(world, "wedge", Vector3.new(2.1, 1.5, 2.6) * scale, cf * CFrame.Angles(0, i * 0.09, 0.12), tint(h + 0.7, n, seed, wet))
            if i % 4 == 0 and not wet then
                primitive(world, "block", Vector3.new(0.65, 1.6, 0.57) * scale, cf * CFrame.new(0.42, 0.88, -0.22) * CFrame.Angles(0.24, 0.5, 0.38), rgb(139, 231, 246), Enum.Material.Neon)
            end
        end
    end
    if wet then
        -- Keep shallow water accents on actual seeded coastlines, not open ocean.
        local count = 0
        for i = 1, 260 do
            local n = Geo.direction(i, 260, phase + 1.23)
            local h = Geo.height(n, seed, craters)
            if h > Config.WaterHeight - 0.58 and h < Config.WaterHeight - 0.18 then
                local wave = primitive(world, "ball", Vector3.new(2.5, 0.11, 0.27), Geo.surfaceFrame(center + n * (Config.Radius + Config.WaterHeight), n, i * 1.41), oceanLight)
                wave.Name, wave.Transparency = "Shoal", 0.30
                count += 1
                if count == (if compact then 13 else 24) then break end
            end
        end
    end
    local clouds = Instance.new("Model")
    clouds.Name = "OrbitingWeather"
    if wet then
        for layer = 1, 2 do
            local halo = primitive(world, "ball", Vector3.one * (56 + layer * 2.7), CFrame.new(center), rgb(84, 183, 255), Enum.Material.Neon)
            halo.Name, halo.Transparency, halo.CanQuery = "Atmosphere", 0.945 + layer * 0.016, false
        end
        local cloudCount = if compact then 8 else 14
        for i = 1, cloudCount do
            local n = Geo.direction(i, cloudCount, phase * 0.43)
            local pivot = Geo.surfaceFrame(center + n * (34 + i % 3), n, i * 1.3)
            for j = 1, 3 do
                local p = primitive(clouds, "ball", Vector3.new(4.5 + j * 1.4, 1.04 + j * 0.37, 4.0 + j * 0.71), pivot * CFrame.new(j * 2.15 - 4.1, j % 2 * 0.7, math.sin(j * 1.8) * 1.5), rgb(216, 234, 249))
                p.Transparency = 0.17 + j * 0.07
            end
        end
    else
        for i = 1, 15 do
            local n = Geo.direction(i, 15, phase)
            local p = primitive(clouds, "wedge", Vector3.new(1.1, 1.5, 2.0) * random:NextNumber(0.38, 1.43), Geo.surfaceFrame(center + n * (38 + i % 6), n, phase + i * 0.9), rgb(122, 99, 126))
            p.Name = "Asteroid"
            p.CanQuery = false
        end
    end
    clouds.WorldPivot = CFrame.new(center)
    clouds.Parent = world
    return world, clouds
end

function Planet.start(folder: Instance, parent: Instance, own: BasePart)
    type View = {model: Model, weather: Model?, connection: RBXScriptConnection, high: boolean}
    local views: {[BasePart]: View} = {}
    local focus = own
    local function build(anchor: BasePart, animate: boolean)
        local existing = views[anchor]
        local high = anchor == focus
        local stage = anchor:GetAttribute("Stage")
        if typeof(stage) ~= "number" or typeof(anchor:GetAttribute("Seed")) ~= "number" then return end
        local model, weather = globe(anchor, stage, high)
        model.Parent = parent
        if animate and high then
            local ring = primitive(model, "ball", Vector3.one * 53, CFrame.new(anchor.Position), rgb(112, 245, 210), Enum.Material.Neon)
            ring.Transparency = 0.85
            local tween = TweenService:Create(ring, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = Vector3.one * 78, Transparency = 1})
            tween.Completed:Once(function() ring:Destroy() end)
            tween:Play()
        end
        if existing then existing.model:Destroy() end
        local connection = if existing then existing.connection else anchor:GetAttributeChangedSignal("Stage"):Connect(function() build(anchor, true) end)
        views[anchor] = {model = model, weather = weather, connection = connection, high = high}
    end
    local function onAdded(instance: Instance)
        if instance:IsA("BasePart") then build(instance, false) end
    end
    folder.ChildAdded:Connect(onAdded)
    folder.ChildRemoved:Connect(function(instance)
        if not instance:IsA("BasePart") then return end
        local view = views[instance]
        if not view then return end
        view.connection:Disconnect()
        view.model:Destroy()
        views[instance] = nil
    end)
    for _, anchor in folder:GetChildren() do onAdded(anchor) end
    local angle = 0
    local elapsed = 0
    RunService.Heartbeat:Connect(function(dt)
        elapsed += dt
        if elapsed < 1 / 25 then return end
        angle = (angle + elapsed * 0.09) % (2 * math.pi)
        elapsed = 0
        local view = views[focus]
        if view and view.weather then
            view.weather:PivotTo(CFrame.new(focus.Position) * CFrame.Angles(0, angle, 0))
        end
    end)
    return function(nextFocus: BasePart)
        if nextFocus == focus then return end
        local previous = focus
        focus = nextFocus
        if previous.Parent == folder then build(previous, false) end
        if focus.Parent == folder then build(focus, false) end
    end
end

return Planet
