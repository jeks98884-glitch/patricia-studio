--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = require(Shared.GameConfig)
local Geo = require(Shared.PlanetGeometry)
local Catalog = require(Shared.WildlifeCatalog)
local Wildlife = {}

type Creature = {model: Model, center: Vector3, along: Vector3, across: Vector3, habitat: string, phase: number}

function Wildlife.start(parent: Instance, initial: BasePart): (BasePart) -> ()
    local assetFolder = Shared:FindFirstChild("Assets")
    local library = if assetFolder then assetFolder:FindFirstChild("Wildlife") else nil
    if not library then
        warn("[BUILD A PLANET] Wildlife models are absent. Sync the Shared/Assets folder.")
        return function(_world: BasePart) end
    end
    local folder = Instance.new("Folder")
    folder.Name, folder.Parent = "FocusedWildlife", parent
    local compact = Input.TouchEnabled and not Input.MouseEnabled
    local limit = if compact then 4 else 7
    local active: {Creature} = {}
    local current = initial
    local seed = 1
    local craters = Geo.craters(seed)
    local subscriptions: {RBXScriptConnection} = {}

    local function refresh()
        for _, creature in active do creature.model:Destroy() end
        table.clear(active)
        if (tonumber(current:GetAttribute("Stage")) or 0) < Game.Stages.Life then return end
        seed = (current:GetAttribute("Seed") :: number?) or 1
        craters = Geo.craters(seed)
        local unlocked = math.clamp(math.floor(tonumber(current:GetAttribute("WildlifeDiscoveries")) or 0), 0, #Catalog)
        local first = math.min(3, unlocked)
        local selected = {}
        for i = 1, first do table.insert(selected, i) end
        for i = math.max(first + 1, unlocked - (limit - first) + 1), unlocked do table.insert(selected, i) end
        local tree = Geo.starterTree(seed, craters)
        for _, i in selected do
            local entry = Catalog[i]
            local template = library:FindFirstChild(entry.id)
            if not template or not template:IsA("Model") then continue end
            local phase = Random.new(seed + 1111 * i):NextNumber(0, 2 * math.pi)
            local best, score = tree, -math.huge
            for candidate = 1, 76 do
                local direction = Geo.direction(candidate, 76, phase)
                local height = Geo.height(direction, seed, craters)
                local valid = entry.habitat == "Air" or (if entry.habitat == "Water" then height < Game.WaterHeight - 0.85 else height > Game.WaterHeight + 1.0)
                if not valid then continue end
                local quality = -math.abs(direction:Dot(tree) - 0.72) + math.sin(candidate * 4.7 + phase) * 0.16
                for _, animal in active do
                    if direction:Dot(animal.center) > 0.98 then quality -= 0.9 end
                end
                if quality > score then best, score = direction, quality end
            end
            if score == -math.huge then continue end
            local model = template:Clone()
            local _, dimensions = model:GetBoundingBox()
            local size = math.max(dimensions.X, dimensions.Y, dimensions.Z)
            if size <= 0 then model:Destroy() continue end
            local scale = math.clamp(3.4 / size, 0.30, 0.90)
            model.WorldPivot = CFrame.identity
            model:ScaleTo(scale)
            local bounds, finalSize = model:GetBoundingBox()
            model.WorldPivot = CFrame.new(0, bounds.Position.Y - finalSize.Y / 2, 0)
            for _, instance in model:GetDescendants() do
                if instance:IsA("BasePart") then instance.CastShadow = false end
            end
            local tangent = Geo.surfaceFrame(Vector3.zero, best, phase).RightVector
            table.insert(active, {model = model, center = best, along = tangent, across = best:Cross(tangent), habitat = entry.habitat, phase = phase})
        end
    end

    local function watch(anchor: BasePart)
        for _, connection in subscriptions do connection:Disconnect() end
        table.clear(subscriptions)
        current = anchor
        table.insert(subscriptions, current:GetAttributeChangedSignal("Stage"):Connect(refresh))
        table.insert(subscriptions, current:GetAttributeChangedSignal("WildlifeDiscoveries"):Connect(refresh))
        refresh()
    end
    watch(initial)
    local accumulated, clock = 0, 0
    RunService.Heartbeat:Connect(function(dt)
        if #active == 0 then return end
        accumulated += dt
        if accumulated < 1 / (if compact then 12 else 20) then return end
        clock = (clock + accumulated) % 3600
        accumulated = 0
        for _, creature in active do
            local time = clock + creature.phase
            local flying, swimming = creature.habitat == "Air", creature.habitat == "Water"
            local cycle = time % 13
            local movingClock = math.floor(time / 13) * 9 + math.min(cycle, 9)
            local path = if flying or swimming then time * 0.4 else movingClock * 0.43
            local stride = if flying then 0.24 elseif swimming then 0.085 else 0.061
            local direction = (creature.center + (creature.along * math.sin(path) + creature.across * math.cos(path)) * stride).Unit
            local h = Geo.height(direction, seed, craters)
            if not flying and (if swimming then h > Game.WaterHeight - 0.60 else h < Game.WaterHeight + 0.55) then
                direction = creature.center
                h = Geo.height(direction, seed, craters)
            end
            local tangent = creature.along * math.cos(path) - creature.across * math.sin(path)
            local forward = (tangent - direction * tangent:Dot(direction)).Unit
            local height = h - 0.32
            if flying then
                height = 8.2 + math.sin(time * 2.0) * 0.60
            elseif swimming then
                height = Game.WaterHeight - 0.33 + math.sin(time * 2.4) * 0.21
            elseif cycle < 9 then
                height += math.abs(math.sin(time * 6)) * 0.25
            end
            local frame = CFrame.fromMatrix(current.Position + direction * (Game.Radius + height), forward, direction, forward:Cross(direction))
            creature.model:PivotTo(frame)
            if not creature.model.Parent then creature.model.Parent = folder end
        end
    end)
    return watch
end

return Wildlife
