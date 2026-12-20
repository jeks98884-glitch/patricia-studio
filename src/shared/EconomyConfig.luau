--!strict
local SettlementStage, MedievalStage, ModernStage = 5, 6, 7
local CityProjectStart, PowerProject = 4, 4
local Config = {
    FirstCost = 24,
    SecondCost = 85,
    LifeCost = 145,
    LifeStage = 4,
    SettlementStage = SettlementStage,
    MedievalStage = MedievalStage,
    ModernStage = ModernStage,
    MaxStage = ModernStage,
    CityProjectStart = CityProjectStart,
    PowerProject = PowerProject,
    RailProject = 5,
    AirportProject = 6,
    SettlementCost = 270,
    MedievalCost = 460,
    ModernCost = 850,
    -- Bit positions are saved in v1 player profiles: leave the first three in place.
    Projects = table.freeze({
        table.freeze({id = "Farm", cost = 65, income = 2, stage = SettlementStage, requires = 0, en = "Terrace farms", ru = "Террасные фермы"}),
        table.freeze({id = "Harbor", cost = 95, income = 3, stage = SettlementStage, requires = 0, en = "Trade harbor", ru = "Торговая гавань"}),
        table.freeze({id = "Mill", cost = 130, income = 5, stage = SettlementStage, requires = 0, en = "Windmill", ru = "Ветряная мельница"}),
        table.freeze({id = "Power", cost = 220, income = 8, stage = ModernStage, requires = 0, en = "Power plant", ru = "Электростанция"}),
        table.freeze({id = "Rail", cost = 340, income = 12, stage = ModernStage, requires = PowerProject, en = "Rail network", ru = "Железная дорога"}),
        table.freeze({id = "Airport", cost = 480, income = 18, stage = ModernStage, requires = PowerProject, en = "Airport", ru = "Аэропорт"}),
    }),
    FirstDiscoveries = 4,
    ExpeditionCost = 32,
    ExpeditionSeconds = 35,
    MaxMatter = 999999999,
    PassiveEvery = 5,
    OfflineCap = 2 * 60 * 60,
    SaveEvery = 45,
    FragmentCount = 9,
    FragmentRespawn = 8,
    HarvestCooldown = 0.48,
}

function Config.cost(stage: number): number?
    if stage == 1 then return Config.FirstCost end
    if stage == 2 then return Config.SecondCost end
    if stage == 3 then return Config.LifeCost end
    if stage == 4 then return Config.SettlementCost end
    if stage == SettlementStage then return Config.MedievalCost end
    if stage == MedievalStage then return Config.ModernCost end
    return nil
end

function Config.hasProject(mask: number, index: number): boolean
    return bit32.band(mask, bit32.lshift(1, index - 1)) ~= 0
end

function Config.settlementProjectCount(mask: number): number
    local count = 0
    for i = 1, CityProjectStart - 1 do
        if Config.hasProject(mask, i) then count += 1 end
    end
    return count
end

function Config.canEvolve(stage: number, mask: number): boolean
    if stage == SettlementStage then return Config.settlementProjectCount(mask) >= 2 end
    if stage == MedievalStage then return Config.settlementProjectCount(mask) == CityProjectStart - 1 end
    return Config.cost(stage) ~= nil
end

function Config.projectMaskLimit(stage: number): number
    if stage < SettlementStage then return 0 end
    return 2 ^ (if stage < ModernStage then CityProjectStart - 1 else #Config.Projects) - 1
end

function Config.canBuild(stage: number, mask: number, index: number): boolean
    local p = Config.Projects[index]
    return p ~= nil and stage >= p.stage and not Config.hasProject(mask, index)
        and (p.requires == 0 or Config.hasProject(mask, p.requires))
end

function Config.passive(stage: number, mask: number?): number
    local result = math.clamp(stage - 1, 0, Config.MaxStage - 1)
    if stage >= Config.SettlementStage and mask then
        for i, project in Config.Projects do
            if stage >= project.stage and Config.hasProject(mask, i) then result += project.income end
        end
    end
    return result
end

function Config.fragmentValue(id: number): number
    return if id % 3 == 0 then 6 else 4
end

function Config.credit(matter: number, amount: number): number
    return math.min(Config.MaxMatter, matter + amount)
end

function Config.offline(stage: number, elapsed: number, mask: number?): number
    return math.floor(math.clamp(elapsed, 0, Config.OfflineCap) / Config.PassiveEvery) * Config.passive(stage, mask)
end

return table.freeze(Config)
