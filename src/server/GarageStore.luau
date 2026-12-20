--!strict
-- Per-player gems and owned cars. Every change goes through one transform so purchases and Robux receipts apply once.
local DataStoreService = game:GetService('DataStoreService')
local RunService = game:GetService('RunService')
local Cars = require(game:GetService('ReplicatedStorage').CornerShiftShared.GarageCatalog)
export type Data = {gems: number, cars: {[string]: boolean}, receipts: {string}}
export type Handle = {userId: number, key: string, data: Data, store: GlobalDataStore?, persistent: boolean, busy: boolean}
local Store = {}
local maxReceipts = 60

local function clean(value: unknown): Data
    local out: Data = {gems=0, cars={}, receipts={}}
    if type(value) ~= 'table' then return out end
    local raw = value :: {[string]: unknown}
    local gems = raw.gems
    if type(gems) == 'number' and gems == gems and gems >= 0 and gems <= 1e8 then out.gems = math.floor(gems) end
    local cars = raw.cars
    if type(cars) == 'table' then
        for id, flag in (cars :: {[string]: unknown}) do
            if type(id) == 'string' and Cars.byId[id] ~= nil and flag == true then out.cars[id] = true end
        end
    end
    local receipts = raw.receipts
    if type(receipts) == 'table' then
        for _, id in (receipts :: {unknown}) do
            if type(id) == 'string' and #id <= 64 then table.insert(out.receipts, id) end
        end
    end
    return out
end

local function copy(d: Data): Data
    return {gems=d.gems, cars=table.clone(d.cars), receipts=table.clone(d.receipts)}
end

function Store.open(userId: number): Handle
    local handle: Handle = {userId=userId, key=('garage:%d'):format(userId), data=clean(nil), store=nil, persistent=false, busy=false}
    if RunService:IsStudio() or game.PlaceId == 0 or userId <= 0 then
        -- Studio has no persistence, so test sessions start with a few gems to try the garage.
        if RunService:IsStudio() then handle.data.gems = Cars.studioGems end
        return handle
    end
    local ok, store = pcall(function(): GlobalDataStore return DataStoreService:GetDataStore('CornerShift_Garage_v1') end)
    if not ok then return handle end
    local read, raw = pcall(function(): unknown
        local value = store:GetAsync(handle.key)
        return value
    end)
    if not read then return handle end
    handle.store = store; handle.persistent = true; handle.data = clean(raw)
    return handle
end

-- Runs transform on a copy of the stored data. Returning nil as the first value cancels the write; the second value is the outcome.
local function apply(handle: Handle, transform: (Data) -> (Data?, string)): string
    while handle.busy do task.wait(.05) end
    handle.busy = true
    local outcome = 'error'
    local store = handle.store
    if store then
        local seen: Data? = nil
        local final: Data? = nil
        local ok = pcall(function()
            store:UpdateAsync(handle.key, function(current: unknown): {[string]: unknown}?
                local data = clean(current)
                seen = data
                local nextData, result = transform(copy(data))
                outcome = result; final = nextData
                if nextData then return {version=1, gems=nextData.gems, cars=nextData.cars, receipts=nextData.receipts} end
                return nil
            end)
        end)
        if not ok then outcome = 'error'
        elseif final then handle.data = final
        elseif seen then handle.data = seen end
    else
        local nextData, result = transform(copy(handle.data))
        outcome = result
        if nextData then handle.data = nextData end
    end
    handle.busy = false
    return outcome
end

function Store.buy(handle: Handle, id: string): string
    local car = Cars.byId[id]
    if not car then return 'missing' end
    return apply(handle, function(d: Data): (Data?, string)
        if d.cars[id] then return nil, 'owned' end
        if d.gems < car.gems then return nil, 'poor' end
        d.gems -= car.gems; d.cars[id] = true
        return d, 'ok'
    end)
end

function Store.grant(handle: Handle, receiptId: string, gems: number): string
    return apply(handle, function(d: Data): (Data?, string)
        if table.find(d.receipts, receiptId) then return nil, 'duplicate' end
        d.gems = math.min(1e8, d.gems + gems)
        table.insert(d.receipts, receiptId)
        while #d.receipts > maxReceipts do table.remove(d.receipts, 1) end
        return d, 'ok'
    end)
end

return Store
