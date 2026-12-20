--!strict
local Catalog=require(script.Parent.UpgradeCatalog)
local Rules = {}
local openingCash = 42
export type Shift = {
    cash: number, startCash: number, groceries: number, frozen: number, held: number,
    sales: number, walked: number, lost: number, substitutions: number, streak: number, bestStreak: number, tips: number,
    tote: boolean, failed: boolean, emergency: boolean, repairAt: number?, holdAt: number?,
    power: string, inside: number, days: number, owned: {[string]: boolean},
}
function Rules.new(): Shift
    return {cash=openingCash,startCash=openingCash,groceries=8,frozen=6,held=0,
        sales=0,walked=0,lost=0,substitutions=0,streak=0,bestStreak=0,tips=0,tote=false,failed=false,emergency=false,repairAt=nil,
        holdAt=nil,power='cold',inside=0,days=1,owned={}}
end
function Rules.reopen(s: Shift)
    s.startCash=s.cash; s.sales=0; s.walked=0; s.lost=0; s.substitutions=0
    s.streak=0; s.bestStreak=0; s.tips=0
    s.tote=false; s.failed=false; s.emergency=false; s.repairAt=nil; s.holdAt=nil; s.power='cold'; s.inside=0
end
function Rules.capacity(s: Shift): (number, number)
    if s.owned.floor3 then return 40,26 end
    if s.owned.floor2 then return 32,20 end
    if s.owned.storage then return 24,16 end
    return 16,10
end
function Rules.quote(s: Shift, cold: boolean): (number, number)
    if cold then return (if s.owned.supplier then 11 else 14),6 end
    if s.owned.shelf then return 10,10 end
    return 12,8
end
function Rules.restock(s: Shift): (string, boolean)
    local cost,quantity=Rules.quote(s,false)
    local limit=Rules.capacity(s)
    if s.groceries+quantity>limit then return ('Shelves are nearly full (%d of %d). Sell some first.'):format(s.groceries,limit),false end
    if s.cash<cost then
        if s.groceries>0 or s.emergency then return ('A grocery delivery costs $%d. Serve a customer first.'):format(cost),false end
        s.emergency=true; s.groceries=2
        return 'Your supplier left two emergency packs for this shift.',true
    end
    s.cash-=cost; s.groceries+=quantity
    return ('Bought %d groceries from the supplier for $%d.'):format(quantity,cost),true
end
function Rules.restockFrozen(s: Shift): (string, boolean)
    local cost,quantity=Rules.quote(s,true)
    local _,limit=Rules.capacity(s)
    if s.power~='cold' then return 'The freezer is down. Fix it before taking a frozen delivery.',false end
    if s.frozen+s.held+quantity>limit then return ('The freezer is nearly full (%d of %d).'):format(s.frozen,limit),false end
    if s.cash<cost then return ('A frozen crate costs $%d. You have $%d.'):format(cost,s.cash),false end
    s.cash-=cost; s.frozen+=quantity
    return ('Bought %d frozen packs for $%d.'):format(quantity,cost),true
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
local function exactSale(s: Shift): number
    s.streak+=1; s.bestStreak=math.max(s.streak,s.bestStreak)
    local tip=if s.streak%3==0 then 2 else 0
    s.tips+=tip
    return tip
end
local wages: {[string]: number}={cashier=4,stocker=3,cleaner=3}
function Rules.rent(s: Shift): number
    return 10+(if s.owned.floor2 then 4 else 0)+(if s.owned.floor3 then 6 else 0)
end
function Rules.wage(s: Shift): number
    local total=0
    for id,pay in wages do if s.owned[id] then total+=pay end end
    return total
end
function Rules.take(s: Shift, cold: boolean, units: number): (string, boolean, number)
    if cold then
        if s.power~='cold' then return 'The freezer is down. Grab groceries or use the tote.',false,0 end
        if s.frozen<=0 then return 'No frozen packs left.',false,0 end
        local n=math.min(units,s.frozen); s.frozen-=n
        return ('Picked up %d frozen.'):format(n),true,n
    end
    if s.groceries<=0 then return 'The shelf is empty. Restock at the delivery counter.',false,0 end
    local n=math.min(units,s.groceries); s.groceries-=n
    return ('Picked up %d groceries.'):format(n),true,n
end
function Rules.give(s: Shift, asksCold: boolean, carriedCold: boolean, have: number, vip: boolean?, quantity: number?): (boolean, string, number?)
    local units=quantity or 1
    if have<units then return false,('This order needs %d packs. You carry %d.'):format(units,have),nil end
    if carriedCold and not asksCold then return false,'They asked for groceries, not frozen food.',nil end
    local markup=(if s.owned.marketing then 1 else 0)+(if s.owned.floor3 then 1 else 0)
    local premium=if vip==true and s.owned.vip then 4 else 0
    local exact=asksCold==carriedCold
    s.sales+=1
    local price=(if asksCold and exact then 9+markup else 6+markup)*units+(if exact then premium else 0)
    local tip=0
    if exact then tip=exactSale(s) else s.substitutions+=1; s.streak=0 end
    s.cash+=price+tip
    local what=if not exact then 'Substitution accepted' elseif units>1 then 'Bulk order filled' elseif asksCold then 'Frozen order sold' else 'Grocery order sold'
    return true,('%s for $%d%s.'):format(what,price,if tip>0 then (' + $%d tip'):format(tip) else ''),price+tip
end
function Rules.serve(s: Shift, asksCold: boolean, vip: boolean?, quantity: number?): (boolean, string, number?)
    local units=quantity or 1
    local markup=(if s.owned.marketing then 1 else 0)+(if s.owned.floor3 then 1 else 0)
    local premium=if vip==true and s.owned.vip then 4 else 0
    local exact=not asksCold or (s.power=='cold' and s.frozen>=units)
    if asksCold and exact then
        s.frozen-=units
    elseif s.groceries>=units then
        s.groceries-=units
    else
        return false,if units==1 then 'No groceries in stock. Check the delivery counter.' else ('This order needs %d packs. Check stock.'):format(units),nil
    end
    s.sales+=1
    local price=(if asksCold and exact then 9+markup else 6+markup)*units+(if exact then premium else 0)
    local tip=0
    if exact then tip=exactSale(s) else s.substitutions+=1; s.streak=0 end
    s.cash+=price+tip
    local what=if not exact then 'Substitution accepted' elseif units>1 then 'Bulk order filled' elseif asksCold then 'Frozen order sold' else 'Grocery order sold'
    return true,('%s for $%d%s.'):format(what,price,if tip>0 then (' + $%d tip'):format(tip) else ''),price+tip
end
function Rules.walkout(s: Shift,count: number)
    s.walked+=count
    if count>0 then s.streak=0 end
end
function Rules.stars(s: Shift): number
    local offered=s.sales+s.walked
    if s.sales==0 or offered<=0 then return 1 end
    local score=math.clamp((s.sales-.4*s.lost-.25*s.substitutions)/offered,0,1)
    return if score>=.95 then 5 elseif score>=.8 then 4 elseif score>=.62 then 3 elseif score>=.4 then 2 else 1
end
function Rules.goal(day: number): (string, number)
    if day%3==1 then return 'Fill three exact orders in a row',3 end
    if day%3==2 then return 'Serve at least eight customers',8 end
    return 'Serve six or more and lose zero frozen packs',6
end
function Rules.goalMet(s: Shift): boolean
    local _,target=Rules.goal(s.days)
    if s.days%3==1 then return s.bestStreak>=target end
    if s.days%3==2 then return s.sales>=target end
    return s.sales>=target and s.lost==0
end
function Rules.finish(s: Shift): number
    if s.power~='cold' then s.lost+=s.frozen; s.frozen=0 end
    s.frozen+=s.held; s.held=0
    s.cash=math.max(0,s.cash-Rules.rent(s)-Rules.wage(s))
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
end
return Rules
