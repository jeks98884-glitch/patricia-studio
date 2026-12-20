--!strict
local Catalog=require(script.Parent.UpgradeCatalog)
local Rules = {}
local openingCash = 42
export type Shift = {
    cash: number, startCash: number, groceries: number, frozen: number, held: number,
    sales: number, walked: number, lost: number, substitutions: number,
    tote: boolean, failed: boolean, emergency: boolean, repairAt: number?, holdAt: number?,
    power: string, inside: number, days: number, owned: {[string]: boolean},
}
function Rules.new(): Shift
    return {cash=openingCash,startCash=openingCash,groceries=8,frozen=6,held=0,
        sales=0,walked=0,lost=0,substitutions=0,tote=false,failed=false,emergency=false,repairAt=nil,
        holdAt=nil,power='cold',inside=0,days=1,owned={}}
end
function Rules.reopen(s: Shift)
    s.startCash=s.cash; s.sales=0; s.walked=0; s.lost=0; s.substitutions=0
    s.tote=false; s.failed=false; s.emergency=false; s.repairAt=nil; s.holdAt=nil; s.power='cold'; s.inside=0
end
function Rules.restock(s: Shift): (string, boolean)
    local cost,quantity,limit=12,8,10
    if s.owned.shelf then cost,quantity,limit=10,10,14 end
    if s.groceries>limit then return 'Shelves have enough stock.',false end
    if s.cash<cost then
        if s.groceries>0 or s.emergency then return ('A delivery costs $%d. Serve a customer first.'):format(cost),false end
        s.emergency=true; s.groceries=2
        return 'Your supplier left two emergency packs for this shift.',true
    end
    s.cash-=cost; s.groceries+=quantity
    return ('Unpacked %d groceries. Delivery cost: $%d.'):format(quantity,cost),true
end
function Rules.breakdown(s: Shift, now: number)
    s.power='down'; s.failed=true; s.holdAt=now+31+(if s.owned.cooling then 9 else 0)+(if s.owned.deepFreeze then 13 else 0)
end
function Rules.tote(s: Shift): (string, boolean)
    if s.tote then return 'The insulated tote is already staged.',false end
    if s.cash<7 then return 'You need $7 for an insulated tote.',false end
    s.cash-=7; s.tote=true
    return 'Insulated tote staged for $7. Transfer stock at the freezer if it fails.',true
end
function Rules.transfer(s: Shift): (string, boolean)
    if s.power=='cold' then return 'Freezer is running. Leave stock in place.',false end
    if not s.tote then return 'Stage the insulated tote beside the freezer first.',false end
    local n=math.min(s.frozen,(if s.owned.tote then 6 else 4)-s.held)
    if n<=0 then return 'The tote is full or there is no stock left to transfer.',false end
    s.held+=n; s.frozen-=n
    return ('Moved %d frozen packs into the tote.'):format(n),true
end
function Rules.call(s: Shift, now: number): (string, boolean)
    if not s.failed or s.power=='cold' then return 'No service call needed right now.',false end
    if s.repairAt then return 'The technician is on the way.',false end
    if s.cash<15 then return 'The technician costs $15. Serve customers to raise cash.',false end
    s.cash-=15; s.repairAt=now+18
    return 'Technician called. $15 charge, 18 seconds to arrive.',true
end
function Rules.tick(s: Shift, now: number): string?
    if s.repairAt and now>=s.repairAt and (not s.holdAt or s.repairAt<=s.holdAt) then
        s.power='cold'; s.repairAt=nil; s.holdAt=nil; s.frozen+=s.held; s.held=0
        return 'The technician restored the freezer. Chilled stock is back on sale.'
    end
    if s.holdAt and now>=s.holdAt then
        local discarded=s.frozen; s.lost+=discarded; s.frozen=0; s.holdAt=nil
        s.power='hold'
        return ('Unprotected packs isolated: %d. The checkout won’t sell them.'):format(discarded)
    end
    if s.repairAt and now>=s.repairAt then
        s.power='cold'; s.repairAt=nil; s.holdAt=nil; s.frozen+=s.held; s.held=0
        return 'Freezer restored. Protected stock is back on sale.'
    end
    return nil
end
function Rules.serve(s: Shift, asksCold: boolean, vip: boolean?): (boolean, string, number?)
    local markup=if s.owned.marketing then 1 else 0
    local premium=if vip==true and s.owned.vip then 4 else 0
    if asksCold and s.power=='cold' and s.frozen>0 then
        local price=9+markup+premium
        s.frozen-=1; s.cash+=price; s.sales+=1
        return true,('Frozen order sold for $%d.'):format(price),price
    end
    if s.groceries>0 then
        local price=6+markup+(if asksCold then 0 else premium)
        s.groceries-=1; s.cash+=price; s.sales+=1
        if asksCold then
            s.substitutions+=1
            return true,('They accepted groceries instead. Sale: $%d.'):format(price),price
        end
        return true,('Grocery order sold for $%d.'):format(price),price
    end
    return false,'No groceries in stock. Check the delivery counter.',nil
end
function Rules.finish(s: Shift): number
    if s.power~='cold' then s.lost+=s.frozen; s.frozen=0 end
    s.frozen+=s.held; s.held=0
    s.cash=math.max(0,s.cash-10)
    return s.cash-s.startCash
end
function Rules.purchase(s: Shift, id: string): (string, boolean)
    local entry=Catalog.byId[id]
    if not entry then return 'That upgrade does not exist.',false end
    if s.owned[id] then return entry.name..' is already installed.',false end
    if not Catalog.unlocked(entry,s.owned,s.days) then return entry.unlock..'.',false end
    if s.cash<entry.cost then return ('%s costs $%d.'):format(entry.name,entry.cost),false end
    s.cash-=entry.cost; s.owned[id]=true
    return ('Installed %s for $%d.'):format(entry.name,entry.cost),true
end
function Rules.nextDay(s: Shift)
    s.days+=1
    Rules.reopen(s)
    local topUp=math.max(0,4-s.frozen)
    if topUp>0 and s.cash>=topUp*2 then s.cash-=topUp*2; s.frozen+=topUp end
end
return Rules
