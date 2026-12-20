--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage:WaitForChild("Shared").GameConfig)
local Controllers = script.Parent.Controllers
local Camera = require(Controllers.CameraController)
local Planet = require(Controllers.PlanetController)
local Space = require(Controllers.SpaceEnvironment)
local Fragments = require(Controllers.FragmentController)
local UI = require(Controllers.UIController)
local Wildlife = require(Controllers.WildlifeController)
local Settlement = require(Controllers.SettlementController)
local Modern = require(Controllers.ModernController)

local universe = Workspace:WaitForChild(Config.Universe)
local worlds = universe:WaitForChild(Config.Planets)
local own = worlds:WaitForChild(tostring(Players.LocalPlayer.UserId)) :: BasePart
local remote = ReplicatedStorage:WaitForChild(Config.Remotes):WaitForChild(Config.Action) :: RemoteEvent
local visuals = Instance.new("Folder")
visuals.Name = "LocalOrbitVisuals"
visuals.Parent = Workspace
local moveSky = Space.start(visuals)
moveSky(own.Position)
local showPlanet = Planet.start(worlds, visuals, own)
local showWildlife = Wildlife.start(visuals, own)
local showSettlement = Settlement.start(visuals, own)
local showModern = Modern.start(visuals, own)
local showFragments, collect = Fragments.start(visuals, own, remote)
local aimCamera = Camera.start(own, collect)
local current = own
local updateHud: ((BasePart) -> ())? = nil

local function focus(target: BasePart)
    if target == current then return end
    current = target
    showFragments(target == own)
    aimCamera(target)
    showPlanet(target)
    showWildlife(target)
    showSettlement(target)
    showModern(target)
    moveSky(target.Position)
    if updateHud then updateHud(target) end
end

updateHud = UI.start(own, remote, function(action)
    if action == "home" then
        focus(own)
        return
    end
    local targets: {BasePart} = {own}
    for _, candidate in worlds:GetChildren() do
        if candidate:IsA("BasePart") and candidate ~= own then table.insert(targets, candidate) end
    end
    table.sort(targets, function(a: BasePart, b: BasePart) return a.Name < b.Name end)
    local index = table.find(targets, current) or 0
    focus(targets[index % #targets + 1])
end)
worlds.ChildRemoved:Connect(function(item)
    if item == current and item ~= own then focus(own) end
end)
