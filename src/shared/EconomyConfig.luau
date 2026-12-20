--!strict
local Config = {
    FirstCost = 24,
    SecondCost = 85,
    MaxStage = 3,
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
    return nil
end

function Config.passive(stage: number): number
    return math.clamp(stage - 1, 0, 2)
end

function Config.fragmentValue(id: number): number
    return if id % 3 == 0 then 6 else 4
end

function Config.credit(matter: number, amount: number): number
    return math.min(Config.MaxMatter, matter + amount)
end

function Config.offline(stage: number, elapsed: number): number
    return math.floor(math.clamp(elapsed, 0, Config.OfflineCap) / Config.PassiveEvery) * Config.passive(stage)
end

return table.freeze(Config)
