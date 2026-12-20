--!strict
local Config = {
    FirstCost = 24,
    SecondCost = 85,
    LifeCost = 145,
    LifeStage = 4,
    SettlementStage = 5,
    MaxStage = 6,
    SettlementCost = 270,
    MedievalCost = 460,
    Projects = table.freeze({
        table.freeze({id = "Farm", cost = 65, income = 2, en = "Terrace farms", ru = "Террасные фермы"}),
        table.freeze({id = "Harbor", cost = 95, income = 3, en = "Trade harbor", ru = "Торговая гавань"}),
        table.freeze({id = "Mill", cost = 130, income = 5, en = "Windmill", ru = "Ветряная мельница"}),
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
    if stage == 5 then return Config.MedievalCost end
    return nil
end

function Config.hasProject(mask: number, index: number): boolean
    return bit32.band(mask, bit32.lshift(1, index - 1)) ~= 0
end

function Config.projectCount(mask: number): number
    local count = 0
    for i in Config.Projects do
        if Config.hasProject(mask, i) then count += 1 end
    end
    return count
end

function Config.canEvolve(stage: number, mask: number): boolean
    return stage ~= Config.SettlementStage or Config.projectCount(mask) >= 2
end

function Config.passive(stage: number, mask: number?): number
    local result = math.clamp(stage - 1, 0, Config.MaxStage - 1)
    if stage >= Config.SettlementStage and mask then
        for i, project in Config.Projects do
            if Config.hasProject(mask, i) then result += project.income end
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
