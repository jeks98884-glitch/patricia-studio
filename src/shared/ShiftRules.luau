--!strict
local Rules = {}
local openingCash = 42
export type Shift = {
    cash: number, startCash: number, groceries: number, frozen: number, held: number,
    sales: number, walked: number, lost: number, substitutions: number,
    tote: boolean, failed: boolean, emergency: boolean, repairAt: number?, holdAt: number?,
    power: string, inside: number, days: number, upgrades: boolean, signage: boolean,
}
function Rules.new(): Shift
    return {cash=openingCash,startCash=openingCash,groceries=8,frozen=6,held=0,
        sales=0,walked=0,lost=0,substitutions=0,tote=false,failed=false,emergency=false,repairAt=nil,
        holdAt=nil,power='cold',inside=0,days=1,upgrades=false,signage=false}
end
function Rules.reopen(s: Shift)
    s.startCash=s.cash; s.sales=0; s.walked=0; s.lost=0; s.substitutions=0
    s.tote=false; s.failed=false; s.emergency=false; s.repairAt=nil; s.holdAt=nil; s.power='cold'; s.inside=0
end
function Rules.restock(s: Shift): (string, boolean)
    if s.groceries>10 then return 'Shelves have enough stock.',false end
    if s.cash<12 then
        if s.groceries>0 or s.emergency then return 'A delivery costs $12. Serve a customer first.',false end
        s.emergency=true; s.groceries=2
        return 'Your supplier left two emergency packs for this shift.',true
    end
    s.cash-=12; s.groceries+=8
    return 'Unpacked 8 groceries. Delivery cost: $12.',true
end
function Rules.breakdown(s: Shift, now: number)
    s.power='down'; s.failed=true; s.holdAt=now+(s.upgrades and 40 or 31)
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
    local n=math.min(s.frozen,4-s.held)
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
function Rules.serve(s: Shift, asksCold: boolean): (boolean, string)
    if asksCold and s.power=='cold' and s.frozen>0 then
        s.frozen-=1; s.cash+=9; s.sales+=1; return true,'Frozen order sold for $9.'
    end
    if s.groceries>0 then
        s.groceries-=1; s.cash+=6; s.sales+=1
        if asksCold then s.substitutions+=1; return true,'They accepted groceries instead. Sale: $6.' end
        return true,'Grocery order sold for $6.'
    end
    return false,'No groceries in stock. Check the delivery counter.'
end
function Rules.finish(s: Shift): number
    if s.power~='cold' then s.lost+=s.frozen; s.frozen=0 end
    s.frozen+=s.held; s.held=0
    s.cash=math.max(0,s.cash-10)
    return s.cash-s.startCash
end
function Rules.prepare(s: Shift): (string, boolean)
    if s.upgrades then return 'The reserve cooling kit is already installed.',false end
    if s.cash<28 then return 'The reserve cooling kit costs $28.',false end
    s.cash-=28; s.upgrades=true
    return 'Reserve cooling kit installed: extra time to respond next shift.',true
end
function Rules.signage(s: Shift): (string, boolean)
    if s.signage then return 'The express checkout sign is already installed.',false end
    if s.days<2 or not s.upgrades then return 'Express checkout unlocks after shift two with the cooling kit installed.',false end
    if s.cash<42 then return 'Express checkout costs $42.',false end
    s.cash-=42; s.signage=true
    return 'Express checkout installed. Customers wait longer and scanning is faster.',true
end
function Rules.nextDay(s: Shift)
    s.days+=1
    Rules.reopen(s)
    local topUp=math.max(0,4-s.frozen)
    if topUp>0 and s.cash>=topUp*2 then s.cash-=topUp*2; s.frozen+=topUp end
end
return Rules
