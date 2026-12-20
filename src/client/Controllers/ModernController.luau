--!strict
local RunService = game:GetService("RunService")
local UserInput = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Game = require(Shared.GameConfig)
local Geo = require(Shared.PlanetGeometry)
local Economy = require(Shared.EconomyConfig)

local Modern = {}
local compact = UserInput.TouchEnabled and not UserInput.MouseEnabled
local rgb = Color3.fromRGB
local shadow = rgb(32, 40, 57)
local concrete = rgb(102, 124, 147)
local silver = rgb(204, 221, 225)
local asphalt = rgb(45, 59, 76)
local gold = rgb(255, 210, 127)
local mint = rgb(104, 246, 221)
local darkWindow = rgb(51, 92, 117)

type Window = {pane: Part, tint: Color3, circuit: number}
type Motion = {model: Model, sample: (number) -> CFrame}
type City = {root: Folder, windows: {Window}, motions: {Motion}, powered: boolean, night: boolean?, seed: number}

local function part(parent: Instance, name: string, frame: CFrame, size: Vector3, color: Color3, material: Enum.Material?): Part
    local p = Instance.new("Part")
    p.Name, p.CFrame, p.Size, p.Color = name, frame, size, color
    p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
    p.Material = material or Enum.Material.SmoothPlastic
    p.Parent = parent
    return p
end

local function citySite(center: Vector3, seed: number): (CFrame, number)
    local craters = Geo.craters(seed)
    local tree = Geo.starterTree(seed, craters)
    local historic = Geo.settlementSite(seed, craters, tree)
    local angle = (seed % 6283) * 0.001
    local best, elevation, footing, score = tree, 0, 1, -math.huge
    for i = 1, 240 do
        local n = Geo.direction(i, 240, angle + 0.41)
        if n:Dot(historic) < 0.86 and n:Dot(tree) < 0.90 then
            local axes = Geo.surfaceFrame(Vector3.zero, n, angle)
            local high, low, land = -math.huge, math.huge, 0
            for _, x in {-7.6, 0, 7.6} do
                for _, z in {-5.9, 0, 5.9} do
                    local v = (n + (axes.RightVector * x - axes.LookVector * z) / Game.Radius).Unit
                    local h = Geo.height(v, seed, craters)
                    if h > Game.WaterHeight + 0.2 then land += 1 end
                    local tangentHeight = (Game.Radius + math.max(h, Game.WaterHeight)) * v:Dot(n) - Game.Radius
                    high, low = math.max(high, tangentHeight), math.min(low, tangentHeight)
                end
            end
            local centerHeight = Geo.height(n, seed, craters)
            local value = land * 2.7 - (high - low) - math.abs(n:Dot(tree) - 0.54) * 4
                - (if centerHeight > Game.WaterHeight + 0.2 then 0 else 12)
            if value > score then best, elevation, footing, score = n, high + 0.45, high - low + 0.8, value end
        end
    end
    return Geo.surfaceFrame(center + best * (Game.Radius + elevation), best, angle), footing
end

local function at(frame: CFrame, x: number, y: number, z: number): CFrame
    return frame * CFrame.new(x, y, z)
end

local function skyscraper(city: City, frame: CFrame, height: number, width: number, index: number, tint: Color3)
    local root = city.root
    part(root, "Tower lobby", at(frame, 0, 0.25, 0), Vector3.new(width + 0.20, 0.50, width + 0.20), concrete)
    part(root, "Skyscraper", at(frame, 0, height * 0.5 + 0.12, 0), Vector3.new(width, height, width), tint)
    part(root, "Roof crown", at(frame, 0, height + 0.14, 0), Vector3.new(width * 0.74, 0.28, width * 0.74), silver)
    local levels = if compact then 3 else 5
    for level = 1, levels do
        local floor = 0.52 + (height - 0.62) * level / (levels + 1)
        for side = 0, 3 do
            local face = frame * CFrame.Angles(0, side * math.pi / 2, 0)
            local pane = part(root, "Facade glazing", at(face, 0, floor, -width / 2 - 0.01), Vector3.new(width * 0.76, 0.16, 0.04), darkWindow)
            table.insert(city.windows, {pane = pane, tint = if (index + side) % 3 == 0 then mint else gold, circuit = (level + index + side) % 5})
        end
    end
    if index % 3 == 1 then
        part(root, "Antenna", at(frame, 0, height + 0.57, 0), Vector3.new(0.08, 0.78, 0.08), silver)
        part(root, "Antenna light", at(frame, 0, height + 0.97, 0), Vector3.new(0.10, 0.09, 0.10), rgb(255, 116, 141), Enum.Material.Neon)
    end
end

local function addMotion(city: City, model: Model, sample: (number) -> CFrame, now: number)
    model.WorldPivot = CFrame.identity
    model:PivotTo(sample(now))
    model.Parent = city.root
    table.insert(city.motions, {model = model, sample = sample})
end

local function shuttle(city: City, frame: CFrame, now: number)
    local station = at(frame, -6.23, 0, 0)
    part(city.root, "Track bed", at(station, 0, 0.06, 0), Vector3.new(1.33, 0.12, 11.4), shadow)
    for _, side in {-1, 1} do
        part(city.root, "Rail", at(station, side * 0.36, 0.145, 0), Vector3.new(0.07, 0.08, 11.4), silver, Enum.Material.Metal)
    end
    for i = -5, 5 do
        part(city.root, "Sleeper", at(station, 0, 0.11, i), Vector3.new(1.1, 0.09, 0.15), concrete)
    end
    part(city.root, "Platform", at(station, -0.84, 0.14, 1.4), Vector3.new(0.5, 0.26, 3.15), concrete)
    part(city.root, "Station canopy", at(station, -0.84, 0.88, 1.4), Vector3.new(0.61, 0.12, 2.98), silver)
    for _, offset in {-1, 1} do
        part(city.root, "Canopy support", at(station, -0.86, 0.49, 1.4 + offset), Vector3.new(0.09, 0.78, 0.11), shadow)
    end
    local model = Instance.new("Model")
    model.Name = "Electric train"
    for i = -1, 1 do
        local car = at(CFrame.identity, 0, 0, i * 1.08)
        part(model, "Railcar", at(car, 0, 0.30, 0), Vector3.new(0.66, 0.38, 1.02), silver)
        part(model, "Roof", at(car, 0, 0.53, 0), Vector3.new(0.59, 0.12, 0.95), mint)
        for _, side in {-1, 1} do
            part(model, "Passenger windows", at(car, side * 0.333, 0.36, 0), Vector3.new(0.04, 0.12, 0.68), darkWindow)
        end
    end
    addMotion(city, model, function(t)
        return at(station, 0, 0.16, 3.72 * math.cos(t * 0.48))
    end, now)
end

local function airport(city: City, frame: CFrame, now: number)
    local strip = at(frame, 6.24, 0, 0)
    part(city.root, "Runway", at(strip, 0, 0.055, 0), Vector3.new(1.90, 0.11, 11.6), asphalt)
    for i = -5, 5 do
        part(city.root, "Runway marker", at(strip, 0, 0.122, i), Vector3.new(0.10, 0.022, 0.52), silver)
        if i % 2 ~= 0 then
            for _, side in {-1, 1} do
                part(city.root, "Runway edge light", at(strip, side * 0.85, 0.15, i), Vector3.new(0.11, 0.08, 0.10), mint, Enum.Material.Neon)
            end
        end
    end
    local terminal = at(frame, 3.12, 0, 4.67)
    part(city.root, "Terminal", at(terminal, 0, 0.37, 0), Vector3.new(1.79, 0.74, 1.22), silver)
    part(city.root, "Departures glazing", at(terminal, 0, 0.45, -0.63), Vector3.new(1.54, 0.29, 0.09), darkWindow)
    part(city.root, "Control tower", at(terminal, 1.12, 1.03, 0.15), Vector3.new(0.45, 2.06, 0.45), concrete)
    part(city.root, "Control cab", at(terminal, 1.12, 2.08, 0.15), Vector3.new(0.70, 0.30, 0.70), mint)
    local plane = Instance.new("Model")
    plane.Name = "Passenger plane"
    local origin = CFrame.identity
    local body = part(plane, "Fuselage", at(origin, 0, 0.25, 0) * CFrame.Angles(0, math.pi / 2, 0), Vector3.new(1.9, 0.34, 0.34), silver)
    body.Shape = Enum.PartType.Cylinder
    part(plane, "Cockpit", at(origin, 0, 0.32, -0.72), Vector3.new(0.21, 0.15, 0.19), darkWindow)
    part(plane, "Main wing", at(origin, 0, 0.21, 0.10), Vector3.new(1.62, 0.075, 0.42), silver)
    part(plane, "Tailplane", at(origin, 0, 0.36, 0.73), Vector3.new(0.79, 0.075, 0.26), silver)
    part(plane, "Tail fin", at(origin, 0, 0.46, 0.76) * CFrame.Angles(-0.26, 0, 0), Vector3.new(0.07, 0.47, 0.30), mint)
    part(plane, "Port light", at(origin, -0.80, 0.22, 0.12), Vector3.new(0.09, 0.08, 0.12), rgb(255, 117, 133), Enum.Material.Neon)
    part(plane, "Starboard light", at(origin, 0.80, 0.22, 0.12), Vector3.new(0.09, 0.08, 0.12), mint, Enum.Material.Neon)
    local fixes = {Vector3.new(0, 0.11, 5.0), Vector3.new(0, 0.11, 0), Vector3.new(0, 0.34, -5.4), Vector3.new(0.8, 4.0, -10),
        Vector3.new(7.2, 6.4, -9), Vector3.new(11.5, 7.4, 0), Vector3.new(7.4, 6, 10), Vector3.new(0.7, 2.4, 10)}
    local function point(t: number): Vector3
        local i = math.floor(t)
        local a, b, c, d = fixes[(i - 1) % #fixes + 1], fixes[i % #fixes + 1], fixes[(i + 1) % #fixes + 1], fixes[(i + 2) % #fixes + 1]
        local u = t % 1
        local p = (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ^ 2 + (-a + 3 * b - 3 * c + d) * u ^ 3) / 2
        return Vector3.new(p.X, math.max(0.11, p.Y), p.Z)
    end
    addMotion(city, plane, function(t)
        local phase = t * 0.41
        local p = strip:PointToWorldSpace(point(phase))
        return CFrame.lookAt(p, strip:PointToWorldSpace(point(phase + 0.035)), frame.UpVector)
    end, now)
end

local function build(frame: CFrame, support: number, seed: number, mask: number, now: number): City
    local root = Instance.new("Folder")
    root.Name = "FocusedModernCity"
    local city: City = {root = root, windows = {}, motions = {}, powered = Economy.hasProject(mask, Economy.PowerProject), night = nil, seed = seed}
    part(root, "Terraced foundation", at(frame, 0, -support * 0.5 - 0.15, 0), Vector3.new(14.85, support, 11.0), shadow)
    part(root, "Public deck", at(frame, 0, -0.15, 0), Vector3.new(15.3, 0.30, 11.85), concrete)
    local boulevard = {Vector3.new(-4.75, 0.12, -3.90), Vector3.new(4.75, 0.12, -3.90), Vector3.new(4.75, 0.12, 3.90), Vector3.new(-4.75, 0.12, 3.90)}
    for i, a in boulevard do
        local b = boulevard[i % #boulevard + 1]
        local length = (b - a).Magnitude
        local mid = (a + b) / 2
        local road = frame * CFrame.lookAt(mid, b)
        part(root, "Boulevard", road, Vector3.new(1.04, 0.12, length + 1.02), asphalt)
        for j = 1, math.floor(length) - 1 do
            part(root, "Lane divider", at(road, 0, 0.067, length / 2 - j), Vector3.new(0.054, 0.018, 0.4), gold)
        end
    end
    local towers = {Vector3.new(-2.9, 4.5, -2.18), Vector3.new(-0.62, 7.1, -1.86), Vector3.new(2.18, 5.4, -1.95),
        Vector3.new(-2.58, 3.6, 0.50), Vector3.new(0.0, 5.70, 0.87), Vector3.new(2.68, 4.3, 1.14)}
    local shades = {rgb(66, 111, 139), rgb(87, 102, 155), rgb(134, 153, 183), rgb(65, 134, 145)}
    local rng = Random.new(seed)
    for i, loc in towers do
        skyscraper(city, at(frame, loc.X, 0, loc.Z), loc.Y * rng:NextNumber(0.88, 1.10), 1.42 + (i % 3) * 0.18, i, shades[(i - 1) % #shades + 1])
    end
    for i = 1, (if compact then 2 else 3) do
        local car = Instance.new("Model")
        car.Name = "Road traffic"
        local color = if i == 2 then rgb(255, 120, 120) elseif i == 3 then gold else mint
        part(car, "Car body", CFrame.new(0, 0.15, 0), Vector3.new(0.39, 0.21, 0.72), color)
        part(car, "Cabin", CFrame.new(0, 0.30, 0.05), Vector3.new(0.31, 0.14, 0.38), darkWindow)
        part(car, "Headlights", CFrame.new(0, 0.16, -0.36), Vector3.new(0.29, 0.05, 0.045), silver, Enum.Material.Neon)
        addMotion(city, car, function(t)
            local phase = t * 0.30 + 4 * i / (if compact then 2 else 3)
            local segment = math.floor(phase)
            local a, b = boulevard[segment % #boulevard + 1], boulevard[(segment + 1) % #boulevard + 1]
            local p = a:Lerp(b, phase % 1) + Vector3.new(0, 0.08, 0)
            return frame * CFrame.lookAt(p, p + (b - a))
        end, now)
    end
    if city.powered then
        local grid = at(frame, -2.25, 0, 2.48)
        part(root, "Grid plant", at(grid, 0, 0.35, 0), Vector3.new(2.48, 0.70, 1.38), silver)
        part(root, "Plant roof", at(grid, 0, 0.76, 0), Vector3.new(2.55, 0.14, 1.44), shadow)
        for i = -1, 1 do
            local chimney = part(root, "Stack", at(grid, i * 0.64, 1.19, 0) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(1.31, 0.26, 0.26), concrete)
            chimney.Shape = Enum.PartType.Cylinder
        end
        part(root, "Grid status", at(grid, 0, 0.48, -0.71), Vector3.new(1.73, 0.10, 0.08), mint, Enum.Material.Neon)
        if Economy.hasProject(mask, Economy.RailProject) then shuttle(city, frame, now) end
        if Economy.hasProject(mask, Economy.AirportProject) then airport(city, frame, now) end
    end
    return city
end

local function lights(city: City, now: number)
    local night = city.powered and math.cos(now * math.pi / 24 + city.seed % 11) < 0.05
    if city.night == night then return end
    city.night = night
    for _, window in city.windows do
        local powered = night and window.circuit ~= 0
        window.pane.Material = if powered then Enum.Material.Neon else Enum.Material.SmoothPlastic
        window.pane.Color = if powered then window.tint else darkWindow
    end
end

function Modern.start(parent: Instance, initial: BasePart): (BasePart) -> ()
    local current = initial
    local city: City? = nil
    local stageChanged: RBXScriptConnection? = nil
    local projectsChanged: RBXScriptConnection? = nil
    local frame: CFrame? = nil
    local support = 0
    local function siteFor(world: BasePart, seed: number): (CFrame, number)
        local cached = frame
        if cached then return cached, support end
        local found, depth = citySite(world.Position, seed)
        frame, support = found, depth
        return found, depth
    end
    local function refresh()
        local previous = city
        if previous then previous.root:Destroy() end
        city = nil
        local stage = (current:GetAttribute("Stage") :: number?) or 1
        local seed = current:GetAttribute("Seed")
        if stage < Game.Stages.Modern or typeof(seed) ~= "number" then return end
        local site, depth = siteFor(current, seed)
        local now = Workspace:GetServerTimeNow()
        local mask = (current:GetAttribute("SettlementProjects") :: number?) or 0
        local nextCity = build(site, depth, seed, mask, now)
        lights(nextCity, now)
        nextCity.root.Parent = parent
        city = nextCity
    end
    local function focus(world: BasePart)
        if stageChanged then stageChanged:Disconnect() end
        if projectsChanged then projectsChanged:Disconnect() end
        current = world
        frame = nil
        stageChanged = world:GetAttributeChangedSignal("Stage"):Connect(refresh)
        projectsChanged = world:GetAttributeChangedSignal("SettlementProjects"):Connect(refresh)
        refresh()
    end
    focus(initial)
    local elapsed = 0
    RunService.Heartbeat:Connect(function(dt)
        local active = city
        if not active then return end
        elapsed += dt
        if elapsed < (if compact then 1 / 24 else 1 / 40) then return end
        elapsed = 0
        local now = Workspace:GetServerTimeNow()
        for _, motion in active.motions do motion.model:PivotTo(motion.sample(now)) end
        lights(active, now)
    end)
    return focus
end

return Modern
