--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Config = require(ReplicatedStorage:WaitForChild("Shared").GameConfig)
local Controllers = script.Parent.Controllers
local Camera = require(Controllers.CameraController)
local Planet = require(Controllers.PlanetController)
local Space = require(Controllers.SpaceEnvironment)

local universe = Workspace:WaitForChild(Config.Universe)
local worlds = universe:WaitForChild(Config.Planets)
local own = worlds:WaitForChild(tostring(Players.LocalPlayer.UserId)) :: BasePart
local visuals = Instance.new("Folder")
visuals.Name = "LocalOrbitVisuals"
visuals.Parent = Workspace
Space.start(visuals)(own.Position)
Planet.start(worlds, visuals, own)
Camera.start(own, function(_point) return end)
