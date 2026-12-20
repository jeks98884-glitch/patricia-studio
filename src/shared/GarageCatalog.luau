--!strict
-- Cars the player can own and drive, priced in gems. Gems are bought with Robux through developer products.
export type Car = {id: string, name: string, kind: string, color: Color3, gems: number, blurb: string}
export type Pack = {id: string, productId: number, gems: number, label: string}
local RGB = Color3.fromRGB
local ordered: {Car} = {
    {id='hatch', name='City Hatch', kind='hatch', color=RGB(88,150,186), gems=60, blurb='Small, easy to park, great for the high street.'},
    {id='taxi', name='Black Cab', kind='taxi', color=RGB(32,34,38), gems=120, blurb='Tall London taxi with a roof light and room to spare.'},
    {id='van', name='Delivery Van', kind='van', color=RGB(224,224,214), gems=140, blurb='Big box van for hauling the shop supplies.'},
    {id='sedan', name='Saloon', kind='sedan', color=RGB(122,34,48), gems=180, blurb='Comfortable and quick on the straights.'},
    {id='suv', name='Country SUV', kind='suv', color=RGB(52,84,66), gems=260, blurb='Tall, wide and solid, with roof rails.'},
    {id='sport', name='Sprint Coupe', kind='sport', color=RGB(236,170,40), gems=400, blurb='Low and very fast. Mind the corners.'},
}
-- Fill in each productId after you create the developer products in Creator Hub (Monetization, Developer Products).
-- 0 means "not set up yet": the pack shows as unavailable and nothing is charged.
local packs: {Pack} = {
    {id='small', productId=0, gems=100, label='Small gem pack'},
    {id='medium', productId=0, gems=300, label='Medium gem pack'},
    {id='large', productId=0, gems=700, label='Large gem pack'},
}
local byId: {[string]: Car} = {}
for _, car in ordered do byId[car.id] = table.freeze(car) end
local packById: {[string]: Pack} = {}
for _, pack in packs do packById[pack.id] = table.freeze(pack) end
-- studioGems: gems every player gets in Studio test sessions only, so the garage can be tried without Robux.
local Garage = {ordered = table.freeze(ordered), byId = table.freeze(byId), packs = table.freeze(packs), packById = table.freeze(packById), studioGems = 150}
return table.freeze(Garage)
