--!strict
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local RunService = game:GetService("RunService")
local Geo = require(Shared.PlanetGeometry)
local Game = require(Shared.GameConfig)
local Economy = require(Shared.EconomyConfig)
local Settlement = {}
local function rgb(r: number, g: number, b: number): Color3 return Color3.fromRGB(r, g, b) end
local timber, plaster, stone = rgb(91, 62, 61), rgb(234, 204, 155), rgb(153, 150, 170)
local darkStone, window, harborWood = rgb(87, 90, 115), rgb(255, 198, 122), rgb(138, 96, 75)

local function block(parent: Instance, name: string, frame: CFrame, size: Vector3, color: Color3, neon: boolean?): Part
    local p = Instance.new("Part")
    p.Name, p.Size, p.CFrame, p.Color = name, size, frame, color
    p.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
    p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
    p.Parent = parent
    return p
end

local function house(parent: Instance, frame: CFrame, width: number, height: number, roof: Color3, upgraded: boolean)
    local walls = if upgraded then stone else plaster
    block(parent, "Foundation", frame * CFrame.new(0, -0.14, 0), Vector3.new(width + 0.28, 0.52, 2.95), darkStone)
    block(parent, "Dwelling", frame * CFrame.new(0, height / 2, 0), Vector3.new(width, height, 2.65), walls)
    for _, side in {-1, 1} do
        block(parent, "Roof", frame * CFrame.new(side * width / 4, height + 0.34, 0) * CFrame.Angles(0, 0, -side * 0.46), Vector3.new(width * 0.65, 0.20, 3.06), roof)
        block(parent, "Window", frame * CFrame.new(side * width * 0.28, height * 0.60, -1.34), Vector3.new(0.36, 0.42, 0.08), window, true)
    end
    block(parent, "Door", frame * CFrame.new(0, 0.45, -1.35), Vector3.new(0.50, 0.9, 0.09), timber)
    block(parent, "Chimney", frame * CFrame.new(width * 0.23, height + 0.53, 0.62), Vector3.new(0.33, 1.0, 0.35), darkStone)
end

local function tower(parent: Instance, frame: CFrame, width: number, height: number, accent: Color3)
    block(parent, "Tower", frame * CFrame.new(0, height / 2, 0), Vector3.new(width, height, width), stone)
    block(parent, "Parapet", frame * CFrame.new(0, height + 0.10, 0), Vector3.new(width + 0.30, 0.40, width + 0.30), darkStone)
    for _, x in {-1, 1} do
        for _, z in {-1, 1} do
            block(parent, "Merlon", frame * CFrame.new(x * width / 2, height + 0.41, z * width / 2), Vector3.new(0.40, 0.5, 0.4), stone)
        end
    end
    block(parent, "Lantern", frame * CFrame.new(0, height * 0.68, -width / 2 - 0.03), Vector3.new(0.36, 0.68, 0.08), window, true)
    block(parent, "BannerPole", frame * CFrame.new(0, height + 1.08, 0), Vector3.new(0.09, 1.8, 0.09), timber)
    block(parent, "Banner", frame * CFrame.new(0.42, height + 1.49, 0), Vector3.new(0.86, 0.43, 0.08), accent)
end

function Settlement.start(parent: Instance, initial: BasePart): (BasePart) -> ()
    local built: Folder? = nil
    local fan: Model? = nil
    local rotor: CFrame? = nil
    local focused = initial
    local stageChanged: RBXScriptConnection? = nil
    local projectsChanged: RBXScriptConnection? = nil
    local function refresh()
        if built then built:Destroy() end
        built, fan, rotor = nil, nil, nil
        local stage = (focused:GetAttribute("Stage") :: number?) or 1
        if stage < Game.Stages.Settlement then return end
        local isCastle = stage >= Game.Stages.Medieval
        local projects = (focused:GetAttribute("SettlementProjects") :: number?) or 0
        local seed = (focused:GetAttribute("Seed") :: number?) or 1
        local craters = Geo.craters(seed)
        local tree = Geo.starterTree(seed, craters)
        local center = focused.Position
        local phase = (seed % 6283) * 0.001
        local village, score = tree, -math.huge
        local seaside, shoreScore = tree, -math.huge
        local function surface(n: Vector3, yaw: number, offset: number): CFrame
            return Geo.surfaceFrame(center + n * (Game.Radius + Geo.height(n, seed, craters) + offset), n, yaw)
        end
        for i = 1, 296 do
            local n = Geo.direction(i, 296, phase)
            local h = Geo.height(n, seed, craters)
            if h > 1.40 and h < 4.5 and tree:Dot(n) < 0.97 then
                local value = -math.abs(tree:Dot(n) - 0.69) - math.abs(h - 2.65) * 0.12
                if value > score then village, score = n, value end
            end
            if math.abs(h - Game.WaterHeight) < 0.65 then
                local value = -math.abs(tree:Dot(n) - 0.57) - math.abs(h - Game.WaterHeight) * 0.34
                if value > shoreScore then seaside, shoreScore = n, value end
            end
        end
        local root = Instance.new("Folder")
        root.Name = "FocusedSettlement"
        local tangent = Geo.surfaceFrame(Vector3.zero, village, phase)
        local function here(x: number, z: number, yaw: number?): (CFrame, boolean)
            local n = (village + tangent.RightVector * (x / Game.Radius) + tangent.LookVector * (z / Game.Radius)).Unit
            return surface(n, phase + (yaw or 0), -0.50), Geo.height(n, seed, craters) > Game.WaterHeight + 0.42
        end
        local townFrame = here(0, 0)
        house(root, townFrame, 2.95, 1.85, rgb(174, 82, 88), isCastle)
        for i = 1, 7 do
            local a = i * 2.39996
            local distance = 3.3 + i % 3
            local home, solid = here(math.cos(a) * distance, math.sin(a) * distance, a)
            if solid then
                house(root, home, 2.08 + i % 3 * 0.23, 1.24 + i % 2 * 0.39, if i % 2 == 0 then rgb(82, 120, 141) else rgb(169, 100, 82), isCastle)
                local road, dry = here(math.cos(a) * 1.9, math.sin(a) * 1.9, a)
                if dry then block(root, "Stone path", road * CFrame.new(0, 0.56, 0), Vector3.new(0.62, 0.12, 1.75), stone) end
            end
        end
        if isCastle then
            local keep, stable = here(-3.4, 2.7, 0.6)
            if not stable then keep = townFrame * CFrame.new(2.0, 0, 0) end
            tower(root, keep, 2.40, 4.7, rgb(112, 245, 210))
            local gate, dry = here(3.5, -3.5, 0.6)
            if dry then tower(root, gate, 1.72, 2.9, rgb(255, 206, 114)) end
        end
        if Economy.hasProject(projects, 1) then
            local plot, solid = here(0.5, 6.6)
            if not solid then plot = townFrame * CFrame.new(-2.85, 0, 1.8) end
            for terrace = 1, 3 do
                local bed = plot * CFrame.new(0, (terrace - 1) * 0.23, terrace - 1.4)
                block(root, "Terrace", bed, Vector3.new(2.6, 0.27, 0.82), harborWood)
                for i = 1, 5 do
                    block(root, "Crops", bed * CFrame.new((i - 3) * 0.44, 0.20, 0), Vector3.new(0.27, 0.35, 0.53), if i % 2 == 0 then rgb(152, 185, 79) else rgb(204, 183, 81))
                end
            end
        end
        if Economy.hasProject(projects, 2) then
            local coast = if shoreScore > -math.huge then surface(seaside, phase, 0.30) else townFrame * CFrame.new(2.0, 0.3, 2.0)
            for i = 0, 5 do
                block(root, "Boardwalk", coast * CFrame.new(0, 0.08, i * 0.58), Vector3.new(2.05, 0.24, 0.52), harborWood)
            end
            for _, side in {-1, 1} do
                block(root, "Pier piles", coast * CFrame.new(side * 0.83, -0.25, 2.4), Vector3.new(0.22, 1.40, 0.23), timber)
            end
            block(root, "Hull", coast * CFrame.new(1.74, -0.11, 2.48) * CFrame.Angles(0, 0.27, 0), Vector3.new(0.98, 0.40, 2.28), darkStone)
            block(root, "Mast", coast * CFrame.new(1.74, 0.78, 2.48), Vector3.new(0.11, 1.72, 0.11), timber)
            block(root, "Sail", coast * CFrame.new(1.74, 1.08, 2.48) * CFrame.Angles(0, 0.45, -0.1), Vector3.new(1.12, 0.88, 0.07), plaster)
        end
        if Economy.hasProject(projects, 3) then
            local mill, solid = here(-4.6, -4.8)
            if not solid then mill = townFrame * CFrame.new(-2.9, 0, -1.3) end
            house(root, mill, 1.95, 2.6, rgb(90, 104, 144), isCastle)
            local blades = Instance.new("Model")
            blades.Name = "Mill sails"
            local centerFrame = mill * CFrame.new(0, 2.95, -1.64)
            for i = 0, 3 do
                local radial = centerFrame * CFrame.Angles(0, 0, math.pi / 2 * i)
                block(blades, "Arm", radial * CFrame.new(0, 0.69, 0), Vector3.new(0.13, 1.42, 0.13), timber)
                block(blades, "Canvas", radial * CFrame.new(0.13, 0.99, 0.06), Vector3.new(0.36, 0.78, 0.10), plaster)
            end
            blades.WorldPivot = centerFrame
            blades.Parent = root
            fan, rotor = blades, centerFrame
        end
        root.Parent = parent
        built = root
    end
    local function watch(next: BasePart)
        if stageChanged then stageChanged:Disconnect() end
        if projectsChanged then projectsChanged:Disconnect() end
        focused = next
        stageChanged = focused:GetAttributeChangedSignal("Stage"):Connect(refresh)
        projectsChanged = focused:GetAttributeChangedSignal("SettlementProjects"):Connect(refresh)
        refresh()
    end
    watch(initial)
    local spin, interval = 0, 0
    RunService.Heartbeat:Connect(function(dt)
        if not fan or not rotor then return end
        interval += dt
        if interval < 0.045 then return end
        spin = (spin + interval * 0.69) % (2 * math.pi)
        interval = 0
        fan:PivotTo(rotor * CFrame.Angles(0, 0, spin))
    end)
    return watch
end

return Settlement
