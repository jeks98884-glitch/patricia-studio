--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.EconomyConfig)
local Geometry = require(Shared.PlanetGeometry)
local Catalog = require(Shared.WildlifeCatalog)

export type Profile = {seed: number, stage: number, matter: number, lastSeen: number, discoveries: number, expeditionAt: number, projects: number}
type Session = {profile: Profile, transient: boolean, saving: boolean, releasing: boolean, lost: boolean}
local Data = {}
local sessions: {[Player]: Session} = {}
local ok, result = pcall(function()
    return DataStoreService:GetDataStore("BuildAPlanet_Profile_v1")
end)
local store: GlobalDataStore? = if ok then result else nil
local owner = HttpService:GenerateGUID(false)
local leaseSeconds = 180
local closing = false

local function int(value: any, default: number, min: number, max: number): number
    if type(value) ~= "number" or value ~= value or value == math.huge or value == -math.huge then return default end
    return math.clamp(math.floor(value), min, max)
end

local function normalize(userId: number, raw: any): Profile
    local now = os.time()
    local value = if type(raw) == "table" then raw else {}
    local seed = Geometry.seedForUser(userId)
    local stage = int(value.stage, 1, 1, Economy.MaxStage)
    return {
        projects = if stage < Economy.SettlementStage then 0 else int(value.projects, 0, 0, 2 ^ #Economy.Projects - 1),
        discoveries = if stage < Economy.LifeStage then 0 else int(value.discoveries, Economy.FirstDiscoveries, Economy.FirstDiscoveries, #Catalog),
        expeditionAt = if stage < Economy.LifeStage then 0 else int(value.expeditionAt, 0, 0, now + Economy.ExpeditionSeconds),
        seed = int(value.seed, seed, 1, 2147483646),
        stage = stage,
        matter = int(value.matter, 0, 0, Economy.MaxMatter),
        lastSeen = int(value.lastSeen, now, 0, now),
    }
end

local function record(profile: Profile, release: boolean)
    local now = os.time()
    return {
        version = 1,
        seed = profile.seed,
        stage = profile.stage,
        matter = profile.matter,
        projects = profile.projects,
        discoveries = profile.discoveries,
        expeditionAt = profile.expeditionAt,
        lastSeen = now,
        leaseOwner = if release then "" else owner,
        leaseUntil = if release then 0 else now + leaseSeconds,
    }
end

local function key(player: Player): string return ("planet:%d"):format(player.UserId) end

local function loadTransient(player: Player): (Profile?, boolean, number)
    if closing or player.Parent ~= Players then return nil, false, 0 end
    local profile = normalize(player.UserId, nil)
    sessions[player] = {profile = profile, transient = true, saving = false, releasing = false, lost = false}
    return profile, false, 0
end

function Data.load(player: Player): (Profile?, boolean, number)
    local activeStore = store
    if not activeStore then return loadTransient(player) end
    local offline = 0
    for attempt = 1, 3 do
        if closing or player.Parent ~= Players then return nil, false, 0 end
        local reason = "transport"
        local ok, result = pcall(function()
            return activeStore:UpdateAsync(key(player), function(raw: any)
                if raw ~= nil and (type(raw) ~= "table" or raw.version ~= 1) then
                    reason = "schema"
                    return nil
                end
                local now = os.time()
                if raw and raw.leaseOwner ~= owner and (tonumber(raw.leaseUntil) or 0) > now then
                    reason = "locked"
                    return nil
                end
                reason = ""
                local profile = normalize(player.UserId, raw)
                offline = Economy.offline(profile.stage, now - profile.lastSeen, profile.projects)
                profile.matter = Economy.credit(profile.matter, offline)
                return record(profile, false)
            end)
        end)
        if ok and type(result) == "table" then
            local session: Session = {profile = normalize(player.UserId, result), transient = false, saving = false, releasing = false, lost = false}
            sessions[player] = session
            if closing or player.Parent ~= Players then
                Data.release(player)
                return nil, false, 0
            end
            return session.profile, true, offline
        end
        if ok and reason == "schema" then break end
        if RunService:IsStudio() and not ok then
            warn("[BUILD A PLANET] Studio DataStore unavailable; this play session will not save.", result)
            return loadTransient(player)
        end
        if attempt < 3 then task.wait(attempt * 1.4) end
    end
    warn("[BUILD A PLANET] Unable to open player profile " .. tostring(player.UserId))
    return nil, false, 0
end

function Data.get(player: Player): Profile?
    local session = sessions[player]
    return if session and not session.releasing and not session.lost then session.profile else nil
end

local function write(player: Player, session: Session, release: boolean): boolean
    if session.transient then return true end
    local activeStore = store
    if not activeStore or session.lost then return false end
    local attempts = if release then 3 else 2
    local lastError: any = nil
    for attempt = 1, attempts do
        local taken = false
        local ok, result = pcall(function()
            return activeStore:UpdateAsync(key(player), function(raw: any)
                if type(raw) ~= "table" or raw.version ~= 1 or raw.leaseOwner ~= owner then
                    taken = true
                    return nil
                end
                taken = false
                return record(session.profile, release)
            end)
        end)
        if ok and result then return true end
        lastError = result
        if ok and taken then
            session.lost = true
            warn("[BUILD A PLANET] Profile lease lost for " .. tostring(player.UserId))
            if player.Parent == Players and not release and not closing then
                player:Kick("Your planet session expired. Please rejoin. / Сессия планеты истекла. Войдите снова.")
            end
            return false
        end
        if attempt < attempts then task.wait(attempt * 1.4) end
    end
    warn("[BUILD A PLANET] Profile save failed for " .. tostring(player.UserId), lastError)
    return false
end

function Data.save(player: Player): boolean
    local session = sessions[player]
    if not session or session.releasing or session.saving then return false end
    session.saving = true
    local saved = write(player, session, false)
    session.saving = false
    return saved
end

function Data.release(player: Player)
    local session = sessions[player]
    if not session or session.releasing then return end
    session.releasing = true
    local deadline = os.clock() + 12
    while session.saving and os.clock() < deadline do task.wait(0.15) end
    -- Never race two writes to the same profile if Roblox is still processing a save.
    if not session.saving then
        write(player, session, true)
    else
        warn("[BUILD A PLANET] Final save exceeded its wait limit for " .. tostring(player.UserId))
    end
    sessions[player] = nil
end

function Data.stop()
    closing = true
    for player, session in sessions do
        if not session.releasing then task.spawn(Data.release, player) end
    end
    local deadline = os.clock() + 24
    while next(sessions) and os.clock() < deadline do task.wait(0.15) end
end

return Data
