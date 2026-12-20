--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.GameConfig)
local Geometry = require(Shared.PlanetGeometry)

local PlanetService = {}
local slots: {[number]: boolean} = {}
local records: {[Player]: {anchor: Part, slot: number}} = {}

local function folder(parent: Instance, name: string): Folder
    local current = parent:FindFirstChild(name)
    if current then
        assert(current:IsA("Folder"), name .. " must be a Folder")
        return current
    end
    local instance = Instance.new("Folder")
    instance.Name = name
    instance.Parent = parent
    return instance
end

local universe = folder(Workspace, Config.Universe)
local planets = Instance.new("Model")
planets.Name = Config.Planets
planets.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
planets.Parent = universe
folder(universe, "SpaceEnvironment")

function PlanetService.create(player: Player, seed: number?, stage: number?, discoveries: number?, projects: number?): Part
    if records[player] then return records[player].anchor end
    local slot = 1
    while slots[slot] do slot += 1 end
    slots[slot] = true
    local anchor = Instance.new("Part")
    anchor.Name = tostring(player.UserId)
    anchor.Size = Vector3.one
    anchor.Position = Geometry.slotPosition(slot)
    anchor.Transparency = 1
    anchor.Anchored = true
    anchor.CanCollide = false
    anchor.CanTouch = false
    anchor.CanQuery = false
    anchor.CastShadow = false
    anchor:SetAttribute("OwnerId", player.UserId)
    anchor:SetAttribute("OwnerName", player.DisplayName)
    anchor:SetAttribute("Seed", seed or Geometry.seedForUser(player.UserId))
    anchor:SetAttribute("Stage", stage or Config.Stages.Rock)
    anchor:SetAttribute("WildlifeDiscoveries", discoveries or 0)
    anchor:SetAttribute("SettlementProjects", projects or 0)
    anchor.Parent = planets
    records[player] = { anchor = anchor, slot = slot }
    if Workspace.StreamingEnabled then
        -- A player has no avatar in the orbital view; stream around their world.
        player.ReplicationFocus = anchor
    end
    return anchor
end

function PlanetService.anchor(player: Player): Part?
    local record = records[player]
    return if record then record.anchor else nil
end

function PlanetService.remove(player: Player)
    local record = records[player]
    if not record then return end
    records[player] = nil
    slots[record.slot] = nil
    record.anchor:Destroy()
end

return PlanetService
