--!strict
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Tween = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.EconomyConfig)
local UI = {}

local dark, violet = Color3.fromRGB(9, 15, 37), Color3.fromRGB(34, 28, 64)
local mint, white, muted, gold = Color3.fromRGB(112, 245, 210), Color3.fromRGB(243, 247, 255), Color3.fromRGB(178, 191, 223), Color3.fromRGB(255, 206, 114)
local strings = {
    en = {stages = {"COSMIC ROCK", "WORLD AWAKENING", "NATURE"}, matter = "MATTER", evolve = "Evolve", noSaves = "Studio session • saving unavailable", hint = "Drag to orbit  /  Scroll to zoom  /  Click crystals", touchHint = "Drag to orbit  /  Pinch to zoom  /  Tap crystals", home = "My planet", neighbor = "Next world", complete = "This planet has reached the current final stage", visiting = "Viewing ", offline = " from offline production", evolved = "Planet evolved"},
    ru = {stages = {"КОСМИЧЕСКИЙ КАМЕНЬ", "ЗАРОЖДЕНИЕ МИРА", "ПРИРОДА"}, matter = "МАТЕРИЯ", evolve = "Развить", noSaves = "Сессия Studio • сохранение недоступно", hint = "Тяни для вращения  /  Колесо для зума  /  Собирай кристаллы", touchHint = "Тяни для вращения  /  Своди пальцы для зума  /  Собирай кристаллы", home = "Моя планета", neighbor = "Следующий мир", complete = "Доступные этапы пройдены", visiting = "Планета игрока ", offline = " за время отсутствия", evolved = "Планета изменилась"},
}

local function style(object: GuiObject, radius: number, border: Color3, transparency: number)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius)
    corner.Parent = object
    local stroke = Instance.new("UIStroke")
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Color, stroke.Transparency, stroke.Thickness = border, transparency, 1
    stroke.Parent = object
end

local function panel(parent: Instance, name: string, size: UDim2, position: UDim2, anchor: Vector2): Frame
    local p = Instance.new("Frame")
    p.Name, p.Size, p.Position, p.AnchorPoint = name, size, position, anchor
    p.BackgroundColor3, p.BackgroundTransparency = dark, 0.10
    style(p, 16, mint, 0.68)
    local gradient = Instance.new("UIGradient")
    p.BackgroundColor3 = Color3.new(1, 1, 1)
    gradient.Color = ColorSequence.new(violet, dark)
    gradient.Rotation = 38
    gradient.Parent = p
    p.Parent = parent
    return p
end

local function label(parent: Instance, name: string, face: Enum.Font, size: number, color: Color3, position: UDim2, bounds: UDim2): TextLabel
    local l = Instance.new("TextLabel")
    l.Name, l.Position, l.Size = name, position, bounds
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextColor3, l.Font, l.TextSize, l.BackgroundTransparency = color, face, size, 1
    l.TextTruncate = Enum.TextTruncate.AtEnd
    l.Parent = parent
    return l
end

local function button(parent: Instance, name: string, size: UDim2, position: UDim2): TextButton
    local b = Instance.new("TextButton")
    b.Name, b.Position, b.Size = name, position, size
    b.Font, b.TextSize, b.TextColor3 = Enum.Font.GothamBold, 14, white
    b.BackgroundColor3 = Color3.fromRGB(31, 53, 73)
    b.BackgroundTransparency = 0.10
    b.TextTruncate = Enum.TextTruncate.AtEnd
    b.AutoButtonColor = false
    style(b, 10, mint, 0.59)
    b.MouseEnter:Connect(function()
        if b.Active then Tween:Create(b, TweenInfo.new(0.13), {BackgroundTransparency = 0.12}):Play() end
    end)
    b.MouseLeave:Connect(function() Tween:Create(b, TweenInfo.new(0.15), {BackgroundTransparency = 0.32}):Play() end)
    b.Parent = parent
    return b
end

function UI.start(own: BasePart, remote: RemoteEvent, selectWorld: (string) -> ())
    local player = Players.LocalPlayer
    local lang = if string.sub(string.lower(player.LocaleId), 1, 2) == "ru" then "ru" else "en"
    local current = own
    local stageConnection: RBXScriptConnection? = nil
    local lastToast = 0
    local gui = Instance.new("ScreenGui")
    gui.Name = "MainHUD"
    gui.ResetOnSpawn = false
    gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
    gui.Parent = player:WaitForChild("PlayerGui")
    local header = panel(gui, "Overview", UDim2.new(1, -30, 0, 70), UDim2.new(0.5, 0, 0, 12), Vector2.new(0.5, 0))
    local headerWidth = Instance.new("UISizeConstraint")
    headerWidth.MaxSize = Vector2.new(560, 70)
    headerWidth.Parent = header
    local title = label(header, "Title", Enum.Font.GothamBold, 18, white, UDim2.fromOffset(13, 10), UDim2.new(1, -155, 0, 23))
    title.Text = "BUILD A PLANET"
    local stage = label(header, "Stage", Enum.Font.GothamMedium, 11, mint, UDim2.fromOffset(14, 39), UDim2.new(1, -151, 0, 15))
    local bank = label(header, "Matter", Enum.Font.GothamBold, 20, gold, UDim2.new(1, -154, 0, 8), UDim2.fromOffset(94, 25))
    bank.TextXAlignment = Enum.TextXAlignment.Right
    local currency = label(header, "Currency", Enum.Font.GothamMedium, 10, muted, UDim2.new(1, -154, 0, 37), UDim2.fromOffset(94, 16))
    currency.TextXAlignment = Enum.TextXAlignment.Right
    local language = button(header, "Language", UDim2.fromOffset(44, 44), UDim2.new(1, -54, 0, 12))

    local dock = panel(gui, "Controls", UDim2.new(1, -22, 0, 118), UDim2.new(0.5, 0, 1, -12), Vector2.new(0.5, 1))
    local dockWidth = Instance.new("UISizeConstraint")
    dockWidth.MaxSize = Vector2.new(560, 118)
    dockWidth.Parent = dock
    local hint = label(dock, "InputHint", Enum.Font.GothamMedium, 11, muted, UDim2.fromOffset(12, 2), UDim2.new(1, -24, 0, 18))
    hint.TextWrapped, hint.TextTruncate = true, Enum.TextTruncate.None
    local evolve = button(dock, "Evolve", UDim2.new(1, -20, 0, 44), UDim2.fromOffset(10, 20))
    local home = button(dock, "Home", UDim2.new(0.5, -13, 0, 44), UDim2.fromOffset(10, 68))
    local neighbor = button(dock, "Neighbor", UDim2.new(0.5, -13, 0, 44), UDim2.new(0.5, 3, 0, 68))
    local progress = Instance.new("Frame")
    progress.Name, progress.BorderSizePixel = "EvolutionProgress", 0
    progress.BackgroundColor3 = mint
    progress.Position = UDim2.new(0, 4, 1, -5)
    progress.Parent = evolve
    local progressCorner = Instance.new("UICorner")
    progressCorner.CornerRadius = UDim.new(1, 0)
    progressCorner.Parent = progress
    local toast = label(gui, "Reward", Enum.Font.GothamBold, 17, mint, UDim2.new(0.5, 0, 0, 101), UDim2.new(1, -30, 0, 24))
    toast.AnchorPoint = Vector2.new(0.5, 0)
    toast.TextTransparency, toast.TextXAlignment = 1, Enum.TextXAlignment.Center
    local counter = Instance.new("NumberValue")
    counter.Value = (player:GetAttribute("Matter") :: number?) or 0
    local counterTween: Tween? = nil
    local rewardTween: Tween? = nil
    local shownMatter = counter.Value
    bank.Text = tostring(shownMatter)
    counter.Changed:Connect(function(value) bank.Text = tostring(math.floor(value + 0.5)) end)

    local function resize()
        local wide = gui.AbsoluteSize.X >= 570
        local short = gui.AbsoluteSize.Y < 460
        title.TextSize = if gui.AbsoluteSize.X < 350 then 14 else 18
        bank.TextSize = if gui.AbsoluteSize.X < 350 then 17 else 20
        dock.AnchorPoint = if short and wide then Vector2.new(1, 1) else Vector2.new(0.5, 1)
        dock.Position = if short and wide then UDim2.new(1, -10, 1, -7) else UDim2.new(0.5, 0, 1, -7)
        dock.Size = if short and wide then UDim2.fromOffset(315, 118) else UDim2.new(1, -22, 0, 118)
    end
    gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
    resize()

    local function update()
        local words = strings[lang]
        local currentStage = (current:GetAttribute("Stage") :: number?) or 1
        currency.Text = words.matter
        language.Text = if lang == "ru" then "EN" else "RU"
        stage.Text = words.stages[currentStage] or words.stages[1]
        home.Text, neighbor.Text = words.home, words.neighbor
        local cost = Economy.cost(currentStage)
        local saving = player:GetAttribute("PlanetSaves")
        hint.Text = if saving == false then words.noSaves elseif Input.TouchEnabled and not Input.MouseEnabled then words.touchHint else words.hint
        hint.TextWrapped, hint.TextTruncate = false, Enum.TextTruncate.AtEnd
        progress.Visible = current == own and cost ~= nil and not (shownMatter >= (cost or 0))
        local ratio = if cost then math.clamp(shownMatter / cost, 0, 1) else 0
        progress.Size = UDim2.new(ratio, -8 * ratio, 0, 2)
        if current ~= own then
            evolve.Text = words.visiting .. tostring(current:GetAttribute("OwnerName") or current.Name)
            evolve.Active = false
        elseif not cost then
            evolve.Text, evolve.Active = words.complete, false
        else
            evolve.Text = string.format("%s    %d / %d", words.evolve, shownMatter, cost)
            evolve.Active = shownMatter >= cost
        end
        evolve.BackgroundColor3 = if evolve.Active then mint else Color3.fromRGB(31, 53, 73)
        evolve.TextColor3 = if evolve.Active then dark else white
    end
    local function announce(text: string)
        lastToast += 1
        local thisToast = lastToast
        if rewardTween then rewardTween:Cancel() end
        toast.Text, toast.TextTransparency = text, 0
        task.delay(1.25, function()
            if thisToast ~= lastToast then return end
            rewardTween = Tween:Create(toast, TweenInfo.new(0.42), {TextTransparency = 1})
            rewardTween:Play()
        end)
    end
    local function setWorld(world: BasePart)
        current = world
        if stageConnection then stageConnection:Disconnect() end
        stageConnection = world:GetAttributeChangedSignal("Stage"):Connect(update)
        update()
    end
    local function updateMatter()
        shownMatter = (player:GetAttribute("Matter") :: number?) or 0
        if counterTween then counterTween:Cancel() end
        counterTween = Tween:Create(counter, TweenInfo.new(0.26, Enum.EasingStyle.Quad), {Value = shownMatter})
        counterTween:Play()
        update()
    end
    player:GetAttributeChangedSignal("Matter"):Connect(updateMatter)
    player:GetAttributeChangedSignal("PlanetSaves"):Connect(update)
    evolve.Activated:Connect(function()
        if evolve.Active and current == own then remote:FireServer("Evolve") end
    end)
    home.Activated:Connect(function() selectWorld("home") end)
    neighbor.Activated:Connect(function() selectWorld("next") end)
    language.Activated:Connect(function()
        lang = if lang == "en" then "ru" else "en"
        update()
    end)
    remote.OnClientEvent:Connect(function(event: string, value: number)
        if event == "Harvested" then announce(string.format("+%d %s", value, strings[lang].matter)) end
        if event == "Evolved" then announce(strings[lang].evolved) end
    end)
    setWorld(own)
    local function showOffline()
        local offline = player:GetAttribute("OfflineMatter")
        if typeof(offline) == "number" and offline > 0 then announce(string.format("+%d %s%s", offline, strings[lang].matter, strings[lang].offline)) end
    end
    if player:GetAttribute("OfflineMatter") == nil then
        player:GetAttributeChangedSignal("OfflineMatter"):Once(showOffline)
    else
        showOffline()
    end
    return setWorld
end

return UI
