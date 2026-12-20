--!strict
local DataStoreService=game:GetService('DataStoreService')
local RunService=game:GetService('RunService')
local Catalog=require(game:GetService('ReplicatedStorage').CornerShiftShared.UpgradeCatalog)

export type Checkpoint = {cash: number, groceries: number, frozen: number, day: number, owned: {[string]: boolean}}
type Saved = {version: number, revision: number, cash: number, groceries: number, frozen: number, day: number, owned: {[string]: boolean}}
export type Session = {
    store: GlobalDataStore?, key: string, revision: number, enabled: boolean,
    writing: boolean, queued: Checkpoint?,
}
local ProfileStore={}

local function bounded(value: unknown, lo: number, hi: number): number?
    if typeof(value)~='number' or value~=value or value<lo or value>hi or value%1~=0 then return nil end
    return value
end

local function parse(value: unknown): (Checkpoint?, number?)
    if type(value)~='table' then return nil,nil end
    local data=value :: {[string]: unknown}
    if data.version~=1 and data.version~=2 then return nil,nil end
    local rev=bounded(data.revision,1,1e12)
    local cash=bounded(data.cash,0,1e9)
    local groceries=bounded(data.groceries,0,100)
    local frozen=bounded(data.frozen,0,100)
    local day=bounded(data.day,1,1e8)
    if not rev or not cash or not groceries or not frozen or not day then return nil,nil end
    local owned: {[string]: boolean}={}
    if data.version==1 then
        local cooling,express=data.cooling,data.express
        if type(cooling)~='boolean' or type(express)~='boolean' then return nil,nil end
        if cooling then owned.cooling=true end
        if express then owned.express=true end
    else
        local saved=data.owned
        if type(saved)~='table' then return nil,nil end
        for id,flag in (saved :: {[string]: unknown}) do
            if type(id)~='string' or Catalog.byId[id]==nil or flag~=true then return nil,nil end
            owned[id]=true
        end
    end
    return {cash=cash,groceries=groceries,frozen=frozen,day=day,owned=owned},rev
end

function ProfileStore.load(ownerId: number): (Session, Checkpoint?)
    local session: Session={store=nil,key=('shop:%d'):format(ownerId),revision=0,enabled=false,writing=false,queued=nil}
    if RunService:IsStudio() or game.PlaceId==0 or ownerId<=0 then return session,nil end
    local ready,store=pcall(function(): GlobalDataStore return DataStoreService:GetDataStore('CornerShift_Shop_v1') end)
    if not ready then return session,nil end
    local ok,raw=pcall(function(): unknown
        local value=store:GetAsync(session.key)
        return value
    end)
    if not ok then return session,nil end
    local result,revision=parse(raw)
    -- Never overwrite an unreadable or newer-format profile.
    if raw~=nil and not revision then return session,nil end
    session.store=store; session.revision=revision or 0; session.enabled=true
    return session,result
end

function ProfileStore.save(session: Session, checkpoint: Checkpoint, onState: (boolean) -> ())
    local store=session.store
    if not store or not session.enabled then return end
    session.queued=checkpoint
    if session.writing then return end
    session.writing=true
    task.spawn(function()
        while session.enabled do
            local nextCheckpoint=session.queued
            if not nextCheckpoint then break end
            session.queued=nil
            local expected=session.revision
            local ok,result=pcall(function(): unknown
                local value=store:UpdateAsync(session.key,function(current: unknown): Saved?
                    local _,currentRevision=parse(current)
                    if (current~=nil and currentRevision==nil) or (currentRevision or 0)~=expected then return nil end
                    return {version=2,revision=expected+1,cash=nextCheckpoint.cash,groceries=nextCheckpoint.groceries,
                        frozen=nextCheckpoint.frozen,day=nextCheckpoint.day,owned=nextCheckpoint.owned}
                end)
                return value
            end)
            if not ok or result==nil then
                session.enabled=false; session.queued=nil; onState(false)
            else
                session.revision=expected+1; onState(true)
            end
        end
        session.writing=false
    end)
end

function ProfileStore.flush(session: Session)
    local deadline=os.clock()+8
    while session.writing and os.clock()<deadline do task.wait(.1) end
end

return ProfileStore
