--!strict
local Players = game:GetService("Players")
Players.CharacterAutoLoads = false
local PlanetService = require(script.Parent.Services.PlanetService)

Players.PlayerAdded:Connect(function(player)
    PlanetService.create(player)
end)
Players.PlayerRemoving:Connect(PlanetService.remove)
for _, player in Players:GetPlayers() do
    PlanetService.create(player)
end
