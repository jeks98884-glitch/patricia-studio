--!strict
export type Entry = {id: string, name: string, cost: number, minDay: number, requires: string?, effect: string, unlock: string}
local ordered: {Entry} = {
    {id='cooling',name='Reserve cooling kit',cost=28,minDay=1,effect='+9 seconds before unprotected frozen stock spoils.',unlock='After closing shift 1'},
    {id='express',name='Express checkout',cost=42,minDay=2,requires='cooling',effect='Faster scans; customers give you 10 extra seconds.',unlock='After shift 2 + reserve cooling kit'},
    {id='tote',name='Wide insulated tote',cost=24,minDay=1,effect='Hold 6 frozen packs instead of 4.',unlock='After closing shift 1'},
    {id='shelf',name='Wholesale shelf',cost=32,minDay=2,effect='Deliveries bring 10 packs for $10 (normally 8 for $12).',unlock='After closing shift 2'},
    {id='marketing',name='Lightbox sign',cost=44,minDay=3,effect='Two extra shoppers per shift; earn $1 more per order.',unlock='After closing shift 3'},
    {id='deepFreeze',name='Deep freezer lining',cost=56,minDay=3,requires='cooling',effect='+13 seconds of protection, on top of the cooling kit.',unlock='After shift 3 + reserve cooling kit'},
    {id='vip',name='Regulars club',cost=60,minDay=4,requires='marketing',effect='A VIP arrives first each shift. Fill their exact order for $4 extra.',unlock='After shift 4 + lightbox sign'},
    {id='storage',name='Bigger stockroom',cost=38,minDay=2,effect='Shelves hold 24 groceries and the freezer 16 packs (normally 16 and 10).',unlock='After closing shift 2'},
    {id='supplier',name='Frozen supplier contract',cost=34,minDay=3,effect='Frozen crates cost $11 instead of $14.',unlock='After closing shift 3'},
    {id='shoes',name='Running shoes',cost=30,minDay=1,effect='Everyone on the crew walks faster between shelf and counter.',unlock='After closing shift 1'},
    {id='cart',name='Shopping cart',cost=36,minDay=2,effect='Carry 2 packs at once instead of 1.',unlock='After closing shift 2'},
    {id='cashier',name='Hire Lena, cashier',cost=48,minDay=2,effect='Serves a waiting customer if nobody helps in 6 seconds. Wage $4 per shift.',unlock='After closing shift 2'},
    {id='stocker',name='Hire Sofia, stocker',cost=40,minDay=3,effect='Orders a delivery on her own when shelves run low. Wage $3 per shift.',unlock='After closing shift 3'},
    {id='cleaner',name='Hire Mia, cleaner',cost=52,minDay=4,effect='Mops spills and resets the breaker for you. Wage $3 per shift.',unlock='After closing shift 4'},
}
local byId: {[string]: Entry}={}
for _,entry in ordered do
    byId[entry.id]=entry
    table.freeze(entry)
end
local Catalog={ordered=table.freeze(ordered),byId=table.freeze(byId)}
function Catalog.unlocked(entry: Entry, owned: {[string]: boolean}, completed: number): boolean
    local requirement=entry.requires
    return completed>=entry.minDay and (requirement==nil or owned[requirement]==true)
end
return table.freeze(Catalog)
