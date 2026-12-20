--!strict
local Players = game:GetService("Players")
Players.CharacterAutoLoads = false
local PlanetService = require(script.Parent.Services.PlanetService)
local Data = require(script.Parent.Services.DataService)
local Economy = require(script.Parent.Services.EconomyService)
local joining: {[Player]: boolean} = {}
local closing = false

local function join(player: Player)
    if joining[player] or PlanetService.anchor(player) then return end
    joining[player] = true
    local profile, persistent, offline = Data.load(player)
    joining[player] = nil
    if closing or player.Parent ~= Players then
        Data.release(player)
        return
    end
    if not profile then
        player:Kick("Could not load your planet. Please rejoin shortly. / Не удалось загрузить планету. Войдите чуть позже.")
        return
    end
    Economy.add(player, persistent, offline)
    PlanetService.create(player, profile.seed, profile.stage, profile.discoveries, profile.projects)
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(player)
    Economy.remove(player)
    PlanetService.remove(player)
    Data.release(player)
end)
for _, player in Players:GetPlayers() do task.spawn(join, player) end

game:BindToClose(function()
    closing = true
    Economy.stop()
    Data.stop()
end)
