--!strict
-- Car dealer and driving. Gems are bought with Robux (developer products); cars are bought with gems. Everything is server-validated.
local Players = game:GetService('Players')
local Workspace = game:GetService('Workspace')
local RunService = game:GetService('RunService')
local MarketplaceService = game:GetService('MarketplaceService')
local RS = game:GetService('ReplicatedStorage')
local Cars = require(RS.CornerShiftShared.GarageCatalog)
local Vehicles = require(script.Parent.Vehicles)
local GarageStore = require(script.Parent.GarageStore)
local Garage = {}
local V, C = Vector3.new, CFrame.new
export type Config = {state: Instance, prompt: ProximityPrompt, bay: {x: number, z: number, heading: number}, parent: Instance,
    admitted: (Player) -> boolean, onEnter: (Player) -> ()}
type Car = {owner: Player, id: string, model: Model, seat: Seat, spec: Vehicles.Spec, x: number, z: number, heading: number, speed: number,
    throttle: number, steer: number, inputAt: number, driver: Player?, idleSince: number, conn: RBXScriptConnection?}

local groundY = .08
-- Drivable ground: the main street and the cross street that leads to the bridge. Cars stay inside with a small margin.
local function inRoad(x: number, z: number): boolean
    if x >= -205 and x <= 205 and z >= -45.8 and z <= -28.2 then return true end
    return x >= 149.5 and x <= 166.5 and z >= -231 and z <= -28.2
end

function Garage.start(cfg: Config)
    local state = cfg.state
    local function remote(name: string, class: string): Instance
        local r = Instance.new(class); r.Name = name; r.Parent = state
        return r
    end
    local opened = remote('GarageOpened', 'RemoteEvent') :: RemoteEvent
    local action = remote('GarageAction', 'RemoteEvent') :: RemoteEvent
    local note = remote('GarageNote', 'RemoteEvent') :: RemoteEvent
    local input = remote('DriveInput', 'UnreliableRemoteEvent') :: UnreliableRemoteEvent
    local handles: {[Player]: GarageStore.Handle} = {}
    local cars: {[Player]: Car} = {}
    local lastAction: {[Player]: number} = {}
    local dealer = cfg.prompt.Parent :: BasePart

    local function tell(p: Player, text: string, ok: boolean) note:FireClient(p, text, ok) end
    local function refresh(p: Player)
        local handle = handles[p]
        if not handle then return end
        p:SetAttribute('Gems', handle.data.gems)
        p:SetAttribute('GaragePersistent', handle.persistent)
        for _, car in Cars.ordered do p:SetAttribute('Car_' .. car.id, handle.data.cars[car.id] == true) end
        p:SetAttribute('GarageReady', true)
    end
    local function near(p: Player, part: BasePart, distance: number): boolean
        local char = p.Character
        local root = char and char:FindFirstChild('HumanoidRootPart')
        local hum = char and char:FindFirstChildOfClass('Humanoid')
        return root ~= nil and root:IsA('BasePart') and hum ~= nil and hum.Health > 0 and (root.Position - part.Position).Magnitude <= distance
    end
    local function blocked(car: Car, x: number, z: number, heading: number): boolean
        local params = OverlapParams.new(); params.FilterType = Enum.RaycastFilterType.Exclude
        local ignore: {Instance} = {car.model}
        local ownerCharacter = car.owner.Character
        if ownerCharacter then table.insert(ignore, ownerCharacter) end
        local driver = car.driver
        if driver and driver ~= car.owner and driver.Character then table.insert(ignore, driver.Character) end
        params.FilterDescendantsInstances = ignore
        local cf = C(x, 2.7, z) * CFrame.Angles(0, heading, 0)
        return #Workspace:GetPartBoundsInBox(cf, V(car.spec.L - .8, 2.2, car.spec.W - .6), params) > 0
    end
    local function removeCar(p: Player)
        local car = cars[p]
        if not car then return end
        cars[p] = nil
        if car.conn then car.conn:Disconnect() end
        car.model:Destroy()
        p:SetAttribute('DrivingCar', '')
        p:SetAttribute('CarSpeed', 0)
    end
    local function spawnCar(p: Player, id: string)
        local def = Cars.byId[id]
        local char = p.Character
        local hum = char and char:FindFirstChildOfClass('Humanoid')
        if not def or not char or not hum or hum.Health <= 0 then return end
        removeCar(p)
        local model = Vehicles.build(def.kind, def.color, {solid = true, moving = true, seat = true})
        model.Name = p.Name .. ' | ' .. def.name
        local seat = model:FindFirstChildOfClass('Seat')
        if not seat then model:Destroy(); return end
        local car: Car = {owner = p, id = id, model = model, seat = seat, spec = Vehicles.spec(def.kind), x = cfg.bay.x, z = cfg.bay.z,
            heading = cfg.bay.heading, speed = 0, throttle = 0, steer = 0, inputAt = 0, driver = nil, idleSince = os.clock(), conn = nil}
        if blocked(car, car.x, car.z, car.heading) then
            model:Destroy(); tell(p, 'The bay in front of the dealer is blocked. Move the other car first.', false); return
        end
        model:PivotTo(C(car.x, groundY, car.z) * CFrame.Angles(0, car.heading, 0))
        model.Parent = cfg.parent
        cars[p] = car
        local prompt = Instance.new('ProximityPrompt'); prompt.Name = 'Enter car'; prompt.ObjectText = def.name; prompt.ActionText = 'Get in'
        prompt.KeyboardKeyCode = Enum.KeyCode.E; prompt.MaxActivationDistance = 9; prompt.RequiresLineOfSight = false; prompt.Parent = seat
        prompt.Triggered:Connect(function(who: Player)
            if who ~= p or car.driver ~= nil or cars[p] ~= car or not cfg.admitted(who) then return end
            local c = who.Character; local h = c and c:FindFirstChildOfClass('Humanoid')
            if h and h.Health > 0 then cfg.onEnter(who); seat:Sit(h) end
        end)
        car.conn = hum.Seated:Connect(function(active: boolean, part: Instance?)
            if active and part == seat then
                car.driver = p; car.idleSince = math.huge; prompt.Enabled = false
                p:SetAttribute('DrivingCar', def.name)
            elseif car.driver == p then
                car.driver = nil; car.throttle = 0; car.steer = 0; car.idleSince = os.clock(); prompt.Enabled = true
                p:SetAttribute('DrivingCar', ''); p:SetAttribute('CarSpeed', 0)
            end
        end)
        cfg.onEnter(p)
        char:PivotTo(seat.CFrame + V(0, 3, 0))
        seat:Sit(hum)
        tell(p, ('You are driving the %s. Jump to get out.'):format(def.name), true)
    end

    local function load(p: Player)
        local handle = GarageStore.open(p.UserId)
        if not p.Parent then return end
        handles[p] = handle
        refresh(p)
    end
    Players.PlayerAdded:Connect(function(p) task.spawn(load, p) end)
    for _, p in Players:GetPlayers() do task.spawn(load, p) end
    Players.PlayerRemoving:Connect(function(p)
        removeCar(p); handles[p] = nil; lastAction[p] = nil
    end)

    cfg.prompt.Triggered:Connect(function(p: Player)
        if not cfg.admitted(p) or not handles[p] or not near(p, dealer, 12) then return end
        refresh(p); opened:FireClient(p)
    end)

    action.OnServerEvent:Connect(function(p: Player, kind: unknown, id: unknown)
        if typeof(kind) ~= 'string' or typeof(id) ~= 'string' or #id > 32 or not cfg.admitted(p) then return end
        local handle = handles[p]
        if not handle then return end
        local now = os.clock()
        if now - (lastAction[p] or -math.huge) < .5 then return end
        lastAction[p] = now
        if kind == 'park' then
            removeCar(p); tell(p, 'Car returned to the garage.', true); return
        end
        if not near(p, dealer, 16) and not cars[p] then
            tell(p, 'Walk up to the car dealer first.', false); return
        end
        if kind == 'buy' then
            local def = Cars.byId[id]
            if not def then return end
            local outcome = GarageStore.buy(handle, id)
            refresh(p)
            if outcome == 'ok' then tell(p, ('You bought the %s for %d gems.'):format(def.name, def.gems), true)
            elseif outcome == 'owned' then tell(p, 'You already own that car.', false)
            elseif outcome == 'poor' then tell(p, ('The %s costs %d gems. You have %d.'):format(def.name, def.gems, handle.data.gems), false)
            else tell(p, 'The garage could not save that purchase. Nothing was charged.', false) end
        elseif kind == 'drive' then
            if not Cars.byId[id] or not handle.data.cars[id] then tell(p, 'Buy that car first.', false); return end
            if not near(p, dealer, 16) then tell(p, 'Walk up to the car dealer to take a car out.', false); return end
            spawnCar(p, id)
        elseif kind == 'gems' then
            local pack = Cars.packById[id]
            if not pack then return end
            if pack.productId <= 0 then tell(p, 'This gem pack is not set up yet. The owner adds its product id in GarageCatalog.', false); return end
            local ok = pcall(function() MarketplaceService:PromptProductPurchase(p, pack.productId) end)
            if not ok then tell(p, 'The Robux purchase window could not open. Try again.', false) end
        end
    end)

    input.OnServerEvent:Connect(function(p: Player, throttle: unknown, steer: unknown)
        local car = cars[p]
        if not car or car.driver ~= p or typeof(throttle) ~= 'number' or typeof(steer) ~= 'number' then return end
        if throttle ~= throttle or steer ~= steer then return end
        car.throttle = math.clamp(throttle, -1, 1); car.steer = math.clamp(steer, -1, 1); car.inputAt = os.clock()
    end)

    -- Gem packs: grant once per receipt, then confirm. Without a saved profile nothing is granted outside Studio.
    MarketplaceService.ProcessReceipt = function(info): Enum.ProductPurchaseDecision
        local pack: Cars.Pack? = nil
        for _, candidate in Cars.packs do
            if candidate.productId > 0 and candidate.productId == info.ProductId then pack = candidate end
        end
        local buyer = Players:GetPlayerByUserId(info.PlayerId)
        local handle = if buyer then handles[buyer] else nil
        if not pack or not buyer or not handle then return Enum.ProductPurchaseDecision.NotProcessedYet end
        if not handle.persistent and not RunService:IsStudio() then return Enum.ProductPurchaseDecision.NotProcessedYet end
        local outcome = GarageStore.grant(handle, tostring(info.PurchaseId), pack.gems)
        if outcome == 'ok' or outcome == 'duplicate' then
            refresh(buyer)
            if outcome == 'ok' then tell(buyer, ('%d gems added. Thank you!'):format(pack.gems), true) end
            return Enum.ProductPurchaseDecision.PurchaseGranted
        end
        return Enum.ProductPurchaseDecision.NotProcessedYet
    end

    local last = os.clock()
    RunService.Heartbeat:Connect(function()
        local now = os.clock(); local dt = math.min(now - last, .1); last = now
        for owner, car in cars do
            local spec = car.spec
            local throttle, steer = 0, 0
            if car.driver and now - car.inputAt < .5 then throttle, steer = car.throttle, car.steer end
            local speed = car.speed
            if throttle > .05 then
                if speed < -1 then speed += spec.brake * dt else speed += spec.accel * throttle * dt * (1 - math.max(speed, 0) / spec.top) end
            elseif throttle < -.05 then
                if speed > 1 then speed -= spec.brake * dt else speed += throttle * spec.accel * .6 * dt end
            else
                local drag = 10 * dt
                if math.abs(speed) <= drag then speed = 0 else speed -= drag * (if speed > 0 then 1 else -1) end
            end
            speed = math.clamp(speed, -spec.top * .3, spec.top)
            local heading = car.heading
            if math.abs(speed) > .5 then
                heading += -steer * spec.turn * math.clamp(math.abs(speed) / 12, 0, 1) / (1 + math.abs(speed) / 90) * (if speed >= 0 then 1 else -1) * dt
            end
            local fx, fz = math.cos(heading), -math.sin(heading)
            local nx, nz = car.x + fx * speed * dt, car.z + fz * speed * dt
            if inRoad(nx, nz) and not blocked(car, nx, nz, heading) then
                car.x, car.z = nx, nz
            elseif inRoad(nx, car.z) and not blocked(car, nx, car.z, heading) then
                car.x = nx; speed *= .6
            elseif inRoad(car.x, nz) and not blocked(car, car.x, nz, heading) then
                car.z = nz; speed *= .6
            else
                speed *= .25
            end
            car.speed = speed; car.heading = heading
            local root = car.model.PrimaryPart
            if root then root.CFrame = C(car.x, groundY, car.z) * CFrame.Angles(0, heading, 0) end
            if car.driver then
                local mph = math.floor(math.abs(speed) * .63 + .5)
                if owner:GetAttribute('CarSpeed') ~= mph then owner:SetAttribute('CarSpeed', mph) end
            elseif now - car.idleSince > 120 and math.abs(speed) < .5 then
                removeCar(owner)
            end
        end
    end)
end
return Garage
