--!strict
-- Car dealer panel, gem packs, driving input and the speedometer.
local Players = game:GetService('Players')
local RunService = game:GetService('RunService')
local UserInputService = game:GetService('UserInputService')
local Workspace = game:GetService('Workspace')
local RS = game:GetService('ReplicatedStorage')
local Cars = require(RS.CornerShiftShared.GarageCatalog)
local Panel = {}
local RGB = Color3.fromRGB
local dark, paper, muted, mint, orange = RGB(26,37,43), RGB(247,230,198), RGB(198,209,204), RGB(132,221,178), RGB(255,179,120)

local function round(p: GuiObject, n: number)
    local c = Instance.new('UICorner'); c.CornerRadius = UDim.new(0, n); c.Parent = p
end
local function text(parent: Instance, name: string, h: number, size: number, bold: boolean, color: Color3): TextLabel
    local l = Instance.new('TextLabel'); l.Name = name; l.Size = UDim2.new(1, 0, 0, h); l.BackgroundTransparency = 1; l.TextWrapped = true
    l.TextXAlignment = Enum.TextXAlignment.Left; l.TextColor3 = color; l.Text = ''
    l.Font = if bold then Enum.Font.GothamBold else Enum.Font.Gotham; l.TextSize = size; l.Parent = parent
    return l
end
local function button(parent: Instance, name: string): TextButton
    local b = Instance.new('TextButton'); b.Name = name; b.Text = name; b.TextColor3 = paper; b.BackgroundColor3 = RGB(51,86,81)
    b.Font = Enum.Font.GothamBold; b.TextSize = 14; b.TextWrapped = true; b.Parent = parent; round(b, 8)
    return b
end

function Panel.mount(gui: ScreenGui, state: Instance)
    local player = Players.LocalPlayer
    local opened = state:WaitForChild('GarageOpened', 15)
    local action = state:WaitForChild('GarageAction', 15)
    local note = state:WaitForChild('GarageNote', 15)
    local input = state:WaitForChild('DriveInput', 15)
    if not (opened and opened:IsA('RemoteEvent') and action and action:IsA('RemoteEvent') and note and note:IsA('RemoteEvent') and input and input:IsA('UnreliableRemoteEvent')) then
        warn('Corner Shift garage remotes did not appear. Check server Output.'); return
    end
    local scrim = Instance.new('TextButton'); scrim.Name = 'Garage scrim'; scrim.Text = ''; scrim.AutoButtonColor = false
    scrim.BackgroundColor3 = RGB(8,14,17); scrim.BackgroundTransparency = .28; scrim.Size = UDim2.fromScale(1, 1); scrim.ZIndex = 5
    scrim.Visible = false; scrim.Parent = gui
    local panel = Instance.new('Frame'); panel.Name = 'Garage'; panel.AnchorPoint = Vector2.new(.5, .5); panel.Position = UDim2.fromScale(.5, .5)
    panel.Size = UDim2.new(1, -20, 1, -18); panel.BackgroundColor3 = dark; panel.ZIndex = 6; panel.Parent = scrim; round(panel, 12)
    local limit = Instance.new('UISizeConstraint'); limit.MaxSize = Vector2.new(560, 600); limit.Parent = panel
    local title = text(panel, 'Garage heading', 36, 20, true, paper); title.Text = 'CAR DEALER'; title.Position = UDim2.fromOffset(12, 4)
    title.Size = UDim2.new(1, -112, 0, 42); title.ZIndex = 7
    local close = button(panel, 'Close'); close.Size = UDim2.fromOffset(84, 44); close.Position = UDim2.new(1, -94, 0, 6); close.ZIndex = 7
    local info = text(panel, 'Garage feedback', 44, 13, false, muted); info.Position = UDim2.fromOffset(12, 52); info.Size = UDim2.new(1, -24, 0, 44); info.ZIndex = 7
    local list = Instance.new('ScrollingFrame'); list.Name = 'Garage list'; list.BorderSizePixel = 0; list.BackgroundTransparency = 1
    list.Position = UDim2.fromOffset(10, 100); list.Size = UDim2.new(1, -20, 1, -110); list.ZIndex = 7; list.CanvasSize = UDim2.new()
    list.AutomaticCanvasSize = Enum.AutomaticSize.Y; list.ScrollBarThickness = 5; list.ScrollBarImageColor3 = muted; list.Parent = panel
    local layout = Instance.new('UIListLayout'); layout.SortOrder = Enum.SortOrder.LayoutOrder; layout.Padding = UDim.new(0, 6); layout.Parent = list
    local function row(name: string, order: number, desc: string): (Frame, TextButton, TextButton?)
        local r = Instance.new('Frame'); r.Name = name; r.Size = UDim2.new(1, -8, 0, 100); r.LayoutOrder = order
        r.BackgroundColor3 = RGB(36,52,58); r.ZIndex = 8; r.Parent = list; round(r, 8)
        local n = text(r, 'Name', 24, 15, true, paper); n.Position = UDim2.fromOffset(10, 5); n.Size = UDim2.new(1, -20, 0, 24); n.ZIndex = 9; n.Text = name
        local d = text(r, 'Description', 34, 13, false, muted); d.Position = UDim2.fromOffset(10, 29); d.Size = UDim2.new(1, -20, 0, 34); d.ZIndex = 9; d.Text = desc
        local main = button(r, 'Action'); main.Size = UDim2.fromOffset(120, 44); main.Position = UDim2.new(1, -130, 0, 52); main.ZIndex = 9
        return r, main, nil
    end
    local carButtons: {[string]: TextButton} = {}
    local packButtons: {[string]: TextButton} = {}
    local order = 0
    local lastPress = -math.huge
    local function send(kind: string, id: string)
        if os.clock() - lastPress < .55 then return end
        lastPress = os.clock(); action:FireServer(kind, id)
    end
    local carsHeading = text(list, 'Cars heading', 24, 15, true, mint); carsHeading.Text = 'CARS (PAID IN GEMS)'; carsHeading.LayoutOrder = 1; carsHeading.ZIndex = 8
    order = 1
    for _, car in Cars.ordered do
        order += 1
        local _, main = row(car.name, order, car.blurb)
        carButtons[car.id] = main
        main.Activated:Connect(function()
            if not main.Active then return end
            if player:GetAttribute('Car_' .. car.id) == true then send('drive', car.id) else send('buy', car.id) end
        end)
    end
    local packHeading = text(list, 'Gems heading', 24, 15, true, mint); packHeading.Text = 'GEMS (BOUGHT WITH ROBUX)'; packHeading.LayoutOrder = order + 1; packHeading.ZIndex = 8
    order += 1
    for _, pack in Cars.packs do
        order += 1
        local _, main = row(pack.label, order, ('%d gems added to your account.'):format(pack.gems))
        packButtons[pack.id] = main
        main.Activated:Connect(function() if main.Active then send('gems', pack.id) end end)
    end
    local parkRow, parkButton = row('Return car', order + 1, 'Send your current car back to the garage.')
    parkRow.LayoutOrder = order + 1
    parkButton.Text = 'Return'
    parkButton.Activated:Connect(function() send('park', 'car') end)

    local resultText, resultOK, untilAt = '', false, 0
    local function render()
        if not scrim.Visible then return end
        local gems = player:GetAttribute('Gems'); local count = if typeof(gems) == 'number' then gems else 0
        local saved = player:GetAttribute('GaragePersistent') == true
        local recent = os.clock() < untilAt
        local base = ('%d gems  |  %s'):format(count, if saved then 'saved to your account' else 'this session only')
        info.Text = if recent then base .. '  |  ' .. resultText else base
        info.TextColor3 = if recent then (if resultOK then mint else orange) else muted
        for _, car in Cars.ordered do
            local owned = player:GetAttribute('Car_' .. car.id) == true
            local button = carButtons[car.id]
            local can = owned or count >= car.gems
            button.Active = can; button.AutoButtonColor = can
            button.BackgroundColor3 = if can then RGB(40,97,81) else RGB(50,61,65)
            button.Text = if owned then 'Drive' elseif can then ('Buy %d gems'):format(car.gems) else ('%d gems needed'):format(car.gems)
        end
        for _, pack in Cars.packs do
            local button = packButtons[pack.id]
            local ready = pack.productId > 0
            button.Active = ready; button.AutoButtonColor = ready
            button.BackgroundColor3 = if ready then RGB(40,97,81) else RGB(50,61,65)
            button.Text = if ready then 'Buy with Robux' else 'Not set up yet'
        end
    end
    close.Activated:Connect(function() scrim.Visible = false end)
    opened.OnClientEvent:Connect(function() scrim.Visible = true; untilAt = 0; render() end)
    note.OnClientEvent:Connect(function(message: unknown, ok: unknown)
        if typeof(message) ~= 'string' then return end
        resultText = message; resultOK = ok == true; untilAt = os.clock() + 4
        if resultOK and message:find('driving') then scrim.Visible = false end
        render()
    end)
    player:GetAttributeChangedSignal('Gems'):Connect(render)

    -- Speedometer while driving.
    local speedo = Instance.new('TextLabel'); speedo.Name = 'Speedometer'; speedo.AnchorPoint = Vector2.new(.5, 1); speedo.Position = UDim2.new(.5, 0, 1, -16)
    speedo.Size = UDim2.fromOffset(260, 40); speedo.BackgroundColor3 = dark; speedo.BackgroundTransparency = .1; speedo.TextColor3 = paper
    speedo.Font = Enum.Font.GothamBold; speedo.TextSize = 15; speedo.Visible = false; speedo.ZIndex = 3; speedo.Parent = gui; round(speedo, 10)

    -- Driving input: the move stick or WASD becomes throttle and steering, sent a few times a second. The server clamps and decides everything.
    local controls: any = nil
    local function moveVector(): Vector3
        if controls == nil then
            local ok, module = pcall(function(): any
                local scripts = player:WaitForChild('PlayerScripts', 2)
                local found = scripts and scripts:WaitForChild('PlayerModule', 2)
                return if found then require(found :: ModuleScript) else nil
            end)
            if ok and module then controls = module:GetControls() else controls = false end
        end
        if controls then return controls:GetMoveVector() end
        local x = (if UserInputService:IsKeyDown(Enum.KeyCode.D) then 1 else 0) - (if UserInputService:IsKeyDown(Enum.KeyCode.A) then 1 else 0)
        local z = (if UserInputService:IsKeyDown(Enum.KeyCode.S) then 1 else 0) - (if UserInputService:IsKeyDown(Enum.KeyCode.W) then 1 else 0)
        return Vector3.new(x, 0, z)
    end
    local passed = 0
    RunService.Heartbeat:Connect(function(dt: number)
        local name = player:GetAttribute('DrivingCar')
        local driving = typeof(name) == 'string' and name ~= ''
        if speedo.Visible ~= driving then speedo.Visible = driving end
        if not driving then return end
        local mph = player:GetAttribute('CarSpeed')
        speedo.Text = ('%s  |  %d mph  |  jump to get out'):format(name :: string, if typeof(mph) == 'number' then mph else 0)
        passed += dt
        if passed < .066 then return end
        passed = 0
        local move = moveVector()
        input:FireServer(math.clamp(-move.Z, -1, 1), math.clamp(move.X, -1, 1))
    end)
    -- Close the dealer if the player walks away.
    RunService.Heartbeat:Connect(function()
        if not scrim.Visible then return end
        local world = Workspace:FindFirstChild('CornerShift')
        local stations = world and world:FindFirstChild('Stations')
        local dealer = stations and stations:FindFirstChild('Dealer')
        local root = player.Character and player.Character:FindFirstChild('HumanoidRootPart')
        if dealer and dealer:IsA('BasePart') and root and root:IsA('BasePart') and (root.Position - dealer.Position).Magnitude > 22 and player:GetAttribute('DrivingCar') == '' then
            scrim.Visible = false
        end
    end)
end
return Panel
