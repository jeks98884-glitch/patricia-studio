--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Game = require(Shared.GameConfig)
local Economy = require(Shared.EconomyConfig)
local Catalog = require(Shared.WildlifeCatalog)
local Data = require(script.Parent.DataService)
local Planets = require(script.Parent.PlanetService)

type Runtime = {nextAction: number, nextHarvest: number, ready: {number}, saveAt: number, passiveAt: number}
local states: {[Player]: Runtime} = {}
local Service = {}
local running = true

local remotes = Instance.new("Folder")
remotes.Name = Game.Remotes
local remote = Instance.new("RemoteEvent")
remote.Name = Game.Action
remote.Parent = remotes
remotes.Parent = ReplicatedStorage

local function publishLife(player: Player, anchor: BasePart?, discoveries: number, expeditionAt: number)
    player:SetAttribute("WildlifeDiscoveries", discoveries)
    player:SetAttribute("ExpeditionReadyAt", expeditionAt)
    if anchor then anchor:SetAttribute("WildlifeDiscoveries", discoveries) end
end

function Service.add(player: Player, persistent: boolean, offline: number)
    local now = os.clock()
    states[player] = {nextAction = 0, nextHarvest = 0, ready = table.create(Economy.FragmentCount, 0), saveAt = now + Economy.SaveEvery + player.UserId % 11, passiveAt = now + Economy.PassiveEvery}
    local profile = Data.get(player)
    if not profile then return end
    player:SetAttribute("Matter", profile.matter)
    player:SetAttribute("PlanetSaves", persistent)
    player:SetAttribute("OfflineMatter", offline)
    player:SetAttribute("SettlementProjects", profile.projects)
    publishLife(player, Planets.anchor(player), profile.discoveries, profile.expeditionAt)
end

function Service.remove(player: Player)
    states[player] = nil
end

function Service.stop()
    running = false
end

remote.OnServerEvent:Connect(function(player: Player, action: any, fragment: any)
    if not running then return end
    local runtime = states[player]
    if not runtime then return end
    local now = os.clock()
    if now < runtime.nextAction then return end
    runtime.nextAction = now + 0.16
    local profile = Data.get(player)
    local anchor = Planets.anchor(player)
    if not profile or not anchor then return end
    if action == "Harvest" then
        if typeof(fragment) ~= "number" or fragment ~= math.floor(fragment) or fragment < 1 or fragment > Economy.FragmentCount then return end
        local networkNow = Workspace:GetServerTimeNow()
        if now < runtime.nextHarvest or networkNow < runtime.ready[fragment] then return end
        runtime.nextHarvest = now + Economy.HarvestCooldown
        runtime.ready[fragment] = networkNow + Economy.FragmentRespawn
        anchor:SetAttribute("FragmentReady" .. fragment, runtime.ready[fragment])
        local value = Economy.fragmentValue(fragment)
        profile.matter = Economy.credit(profile.matter, value)
        player:SetAttribute("Matter", profile.matter)
        remote:FireClient(player, "Harvested", value)
    elseif action == "Evolve" and fragment == nil then
        local cost = Economy.cost(profile.stage)
        if not cost or profile.matter < cost or not Economy.canEvolve(profile.stage, profile.projects) then return end
        profile.matter -= cost
        profile.stage += 1
        runtime.passiveAt = now + Economy.PassiveEvery
        player:SetAttribute("Matter", profile.matter)
        if profile.stage == Economy.LifeStage then
            profile.discoveries = Economy.FirstDiscoveries
            publishLife(player, anchor, profile.discoveries, profile.expeditionAt)
        end
        anchor:SetAttribute("Stage", profile.stage)
        remote:FireClient(player, "Evolved", profile.stage)
        runtime.saveAt = math.min(runtime.saveAt, now + 4)
    elseif action == "BuildProject" then
        if profile.stage < Economy.SettlementStage or typeof(fragment) ~= "number" or fragment ~= math.floor(fragment) or fragment < 1 or fragment > #Economy.Projects then return end
        local project = Economy.Projects[fragment]
        if not Economy.canBuild(profile.stage, profile.projects, fragment) or profile.matter < project.cost then return end
        profile.matter -= project.cost
        profile.projects = bit32.bor(profile.projects, bit32.lshift(1, fragment - 1))
        player:SetAttribute("Matter", profile.matter)
        player:SetAttribute("SettlementProjects", profile.projects)
        anchor:SetAttribute("SettlementProjects", profile.projects)
        remote:FireClient(player, "ProjectBuilt", fragment)
        runtime.saveAt = math.min(runtime.saveAt, now + 4)
    elseif action == "Expedition" and fragment == nil then
        if profile.stage < Economy.LifeStage or profile.discoveries >= #Catalog then return end
        local wall = os.time()
        if profile.expeditionAt == 0 then
            if profile.matter < Economy.ExpeditionCost then return end
            profile.matter -= Economy.ExpeditionCost
            profile.expeditionAt = wall + Economy.ExpeditionSeconds
            player:SetAttribute("Matter", profile.matter)
        elseif wall >= profile.expeditionAt then
            profile.expeditionAt = 0
            profile.discoveries += 1
            remote:FireClient(player, "Discovered", profile.discoveries)
        else
            return
        end
        publishLife(player, anchor, profile.discoveries, profile.expeditionAt)
        runtime.saveAt = math.min(runtime.saveAt, now + 4)
    end
end)

-- One server loop, no client resource increments and no per-fragment tasks.
task.spawn(function()
    while running do
        task.wait(1)
        if not running then break end
        local now = os.clock()
        for player, runtime in states do
            local profile = Data.get(player)
            if profile then
                if now >= runtime.passiveAt then
                    local ticks = 1 + math.floor((now - runtime.passiveAt) / Economy.PassiveEvery)
                    runtime.passiveAt += ticks * Economy.PassiveEvery
                    local income = Economy.passive(profile.stage, profile.projects) * ticks
                    if income > 0 then
                        profile.matter = Economy.credit(profile.matter, income)
                        player:SetAttribute("Matter", profile.matter)
                    end
                end
                if now >= runtime.saveAt and player.Parent == Players then
                    runtime.saveAt = now + Economy.SaveEvery
                    task.spawn(function()
                        if not Data.save(player) and states[player] == runtime then
                            runtime.saveAt = math.min(runtime.saveAt, os.clock() + 9)
                        end
                    end)
                end
            end
        end
    end
end)

return Service
