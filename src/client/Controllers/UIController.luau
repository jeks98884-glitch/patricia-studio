--!strict
local Players = game:GetService("Players")
local Input = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Tween = game:GetService("TweenService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Economy = require(Shared.EconomyConfig)
local Catalog = require(Shared.WildlifeCatalog)
local UI = {}

local dark, violet = Color3.fromRGB(9, 15, 37), Color3.fromRGB(34, 28, 64)
local mint, white, muted, gold = Color3.fromRGB(112, 245, 210), Color3.fromRGB(243, 247, 255), Color3.fromRGB(178, 191, 223), Color3.fromRGB(255, 206, 114)
local strings = {
    en = {stages = {"COSMIC ROCK", "WORLD AWAKENING", "NATURE", "LIFE", "FIRST CIVILIZATION", "MEDIEVAL", "MODERN WORLD"}, matter = "MATTER", evolve = "Evolve", noSaves = "This session won’t save", hint = "Drag to orbit  /  Scroll to zoom  /  Click crystals", touchHint = "Drag to orbit  /  Pinch to zoom  /  Tap crystals", home = "My planet", neighbor = "Next world", complete = "Develop your modern city", visiting = "Viewing ", offline = " from offline production", evolved = "Planet evolved"},
    ru = {stages = {"КОСМИЧЕСКИЙ КАМЕНЬ", "ЗАРОЖДЕНИЕ МИРА", "ПРИРОДА", "ЖИЗНЬ", "ПЕРВАЯ ЦИВИЛИЗАЦИЯ", "СРЕДНЕВЕКОВЬЕ", "СОВРЕМЕННЫЙ МИР"}, matter = "МАТЕРИЯ", evolve = "Развить", noSaves = "Прогресс этой сессии не сохранится", hint = "Тяни для вращения  /  Колесо для зума  /  Собирай кристаллы", touchHint = "Тяни для вращения  /  Своди пальцы для зума  /  Собирай кристаллы", home = "Моя планета", neighbor = "Следующий мир", complete = "Развивай современный город", visiting = "Планета игрока ", offline = " за время отсутствия", evolved = "Планета изменилась"},
}

local atlasWords = {
    en = {atlas = "Atlas", title = "WILDLIFE ATLAS", close = "Close", start = "Expedition", claim = "Claim discovery", locked = "Reach the Life stage to begin expeditions", complete = "Every species discovered", unknown = "Undiscovered", active = "Expedition: %ds", found = "Discovered: "},
    ru = {atlas = "Атлас", title = "АТЛАС ЖИВОТНЫХ", close = "Закрыть", start = "Экспедиция", claim = "Забрать открытие", locked = "Дойди до эпохи жизни, чтобы начать экспедиции", complete = "Все виды открыты", unknown = "Вид не открыт", active = "Экспедиция: %d с", found = "Открытие: "},
}

local settlementWords = {
    en = {build = "Build", title = "SETTLEMENT PROJECTS", locked = "Unlock First Civilization to build", gate = "Build 2 settlement projects", modernGate = "Finish all settlement projects", modern = "CITY INFRASTRUCTURE", power = "Needs power", built = "Built", passive = "+%d every %ds", home = "Home", next = "Next world"},
    ru = {build = "Стройка", title = "ПРОЕКТЫ ПОСЕЛЕНИЯ", locked = "Открой первую цивилизацию", gate = "Построй 2 проекта поселения", modernGate = "Заверши все проекты поселения", modern = "ИНФРАСТРУКТУРА ГОРОДА", power = "Нужна энергия", built = "Готово", passive = "+%d каждые %d с", home = "Домой", next = "Другой мир"},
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
    local lang: "ru" | "en" = if string.sub(string.lower(player.LocaleId), 1, 2) == "ru" then "ru" else "en"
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
    local home = button(dock, "Home", UDim2.new(0.23, -10, 0, 44), UDim2.fromOffset(10, 68))
    local neighbor = button(dock, "Neighbor", UDim2.new(0.27, -5, 0, 44), UDim2.new(0.23, 5, 0, 68))
    local atlasButton = button(dock, "Atlas", UDim2.new(0.23, -6, 0, 44), UDim2.new(0.50, 5, 0, 68))
    local buildButton = button(dock, "Build", UDim2.new(0.27, -15, 0, 44), UDim2.new(0.73, 5, 0, 68))
    for _, tab in {home, neighbor, atlasButton, buildButton} do tab.TextSize = 12 end
    local overlay = Instance.new("Frame")
    overlay.Name, overlay.Size = "AtlasOverlay", UDim2.fromScale(1, 1)
    overlay.BackgroundColor3, overlay.BackgroundTransparency = dark, 0.20
    overlay.Active, overlay.Visible, overlay.ZIndex = true, false, 3
    overlay.Parent = gui
    local atlas = panel(overlay, "WildlifeAtlas", UDim2.new(1, -26, 1, -14), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
    atlas.ZIndex, atlas.Active, atlas.BackgroundTransparency = 4, true, 0
    local atlasSize = Instance.new("UISizeConstraint")
    atlasSize.MaxSize, atlasSize.Parent = Vector2.new(470, 490), atlas
    local atlasTitle = label(atlas, "AtlasTitle", Enum.Font.GothamBold, 17, white, UDim2.fromOffset(13, 9), UDim2.new(1, -110, 0, 28))
    local atlasStats = label(atlas, "AtlasStats", Enum.Font.GothamMedium, 13, mint, UDim2.fromOffset(13, 37), UDim2.new(1, -110, 0, 16))
    local close = button(atlas, "Close", UDim2.fromOffset(78, 44), UDim2.new(1, -90, 0, 10))
    local list = Instance.new("ScrollingFrame")
    list.Name, list.Size, list.Position = "Species", UDim2.new(1, -24, 1, -124), UDim2.fromOffset(12, 60)
    list.BackgroundColor3, list.BackgroundTransparency, list.BorderSizePixel = dark, 0.25, 0
    list.ScrollingDirection, list.ScrollBarThickness = Enum.ScrollingDirection.Y, 5
    list.CanvasSize, list.Parent = UDim2.fromOffset(0, #Catalog * 36), atlas
    local expedition = button(atlas, "Expedition", UDim2.new(1, -24, 0, 44), UDim2.new(0, 12, 1, -55))
    local rows: {TextLabel} = {}
    for i in Catalog do
        local row = label(list, "Species" .. i, Enum.Font.GothamMedium, 14, muted, UDim2.fromOffset(10, (i - 1) * 36), UDim2.new(1, -22, 0, 36))
        row.ZIndex = 6
        rows[i] = row
    end
    atlasTitle.ZIndex, atlasStats.ZIndex, close.ZIndex, list.ZIndex, expedition.ZIndex = 5, 5, 5, 5, 5
    local progress = Instance.new("Frame")
    progress.Name, progress.BorderSizePixel = "EvolutionProgress", 0
    progress.BackgroundColor3 = mint
    progress.Position = UDim2.new(0, 4, 1, -5)
    progress.Parent = evolve
    local progressCorner = Instance.new("UICorner")
    progressCorner.CornerRadius = UDim.new(1, 0)
    progressCorner.Parent = progress
    local construction = panel(gui, "Settlement", UDim2.new(1, -22, 1, -14), UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5))
    construction.Visible, construction.Active = false, true
    construction.BackgroundTransparency, construction.ZIndex = 0, 4
    local constructionSize = Instance.new("UISizeConstraint")
    constructionSize.MaxSize, constructionSize.Parent = Vector2.new(465, 250), construction
    local buildTitle = label(construction, "BuildTitle", Enum.Font.GothamBold, 15, white, UDim2.fromOffset(13, 7), UDim2.new(1, -100, 0, 29))
    local buildSummary = label(construction, "BuildSummary", Enum.Font.GothamMedium, 12, mint, UDim2.fromOffset(13, 32), UDim2.new(1, -105, 0, 24))
    local closeBuild = button(construction, "Close", UDim2.fromOffset(76, 44), UDim2.new(1, -86, 0, 10))
    buildTitle.ZIndex, buildSummary.ZIndex, closeBuild.ZIndex = 5, 5, 5
    local projectButtons: {TextButton} = {}
    local function projectForRow(row: number): number
        local stageNow = (own:GetAttribute("Stage") :: number?) or 1
        return if stageNow >= Economy.ModernStage then Economy.CityProjectStart + row - 1 else row
    end
    for row = 1, Economy.CityProjectStart - 1 do
        local item = button(construction, "Project" .. row, UDim2.new(1, -22, 0, 44), UDim2.fromOffset(11, 62 + (row - 1) * 51))
        item.ZIndex = 5
        item.TextSize = 13
        projectButtons[row] = item
        item.Activated:Connect(function()
            if item.Active and current == own then remote:FireServer("BuildProject", projectForRow(row)) end
        end)
    end
    local toast = label(gui, "Reward", Enum.Font.GothamBold, 17, mint, UDim2.new(0.5, 0, 0, 101), UDim2.new(1, -30, 0, 24))
    toast.ZIndex = 7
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

    local function updateAtlas()
        local words = (if lang == "ru" then atlasWords.ru else atlasWords.en)
        atlasButton.Text = words.atlas
        if not overlay.Visible then return end
        local count = math.clamp((player:GetAttribute("WildlifeDiscoveries") :: number?) or 0, 0, #Catalog)
        local ready = (player:GetAttribute("ExpeditionReadyAt") :: number?) or 0
        local ownStage = (own:GetAttribute("Stage") :: number?) or 1
        local remaining = math.max(0, ready - math.floor(Workspace:GetServerTimeNow()))
        atlasTitle.Text, close.Text = words.title, words.close
        atlasStats.Text = string.format("%d / %d", count, #Catalog)
        for i, entry in Catalog do
            local name = if i <= count then (if lang == "ru" then entry.ru else entry.en) else words.unknown
            rows[i].Text = string.format("%02d    %s", i, name)
            rows[i].TextColor3 = if i <= count then white else muted
        end
        expedition.Active = false
        if ownStage < Economy.LifeStage then
            expedition.Text = words.locked
        elseif count >= #Catalog then
            expedition.Text = words.complete
        elseif ready > 0 then
            expedition.Text = if remaining == 0 then words.claim else string.format(words.active, remaining)
            expedition.Active = remaining == 0
        else
            expedition.Text = string.format("%s  /  %d %s", words.start, Economy.ExpeditionCost, (if lang == "ru" then strings.ru else strings.en).matter)
            expedition.Active = shownMatter >= Economy.ExpeditionCost
        end
        expedition.BackgroundColor3 = if expedition.Active then mint else Color3.fromRGB(31, 53, 73)
        expedition.TextColor3 = if expedition.Active then dark else white
    end

    local function updateConstruction()
        local words = (if lang == "ru" then settlementWords.ru else settlementWords.en)
        buildButton.Text = words.build
        if not construction.Visible then return end
        local ownStage = (own:GetAttribute("Stage") :: number?) or 1
        local mask = (player:GetAttribute("SettlementProjects") :: number?) or 0
        buildTitle.Text = if ownStage >= Economy.ModernStage then words.modern else words.title
        closeBuild.Text = (if lang == "ru" then atlasWords.ru else atlasWords.en).close
        buildSummary.Text = if ownStage < Economy.SettlementStage then words.locked else string.format(words.passive, Economy.passive(ownStage, mask), Economy.PassiveEvery)
        local currencyWord = (if lang == "ru" then strings.ru else strings.en).matter
        for row, b in projectButtons do
            local i = projectForRow(row)
            local entry = Economy.Projects[i]
            local done = Economy.hasProject(mask, i)
            local blocked = entry.requires ~= 0 and not Economy.hasProject(mask, entry.requires)
            local name = if lang == "en" then entry.en else entry.ru
            local status = if done then words.built elseif blocked then words.power else string.format("%d %s", entry.cost, currencyWord)
            b.Text = string.format("%s  /  %s  /  +%d", name, status, entry.income)
            b.Active = current == own and Economy.canBuild(ownStage, mask, i) and shownMatter >= entry.cost
            b.BackgroundColor3 = if b.Active then mint else Color3.fromRGB(31, 53, 73)
            b.TextColor3 = if b.Active then dark else white
        end
    end

    local function update()
        local words = (if lang == "ru" then strings.ru else strings.en)
        local currentStage = (current:GetAttribute("Stage") :: number?) or 1
        currency.Text = words.matter
        language.Text = if lang == "ru" then "EN" else "RU"
        stage.Text = words.stages[currentStage] or words.stages[1]
        local buildWords = if lang == "ru" then settlementWords.ru else settlementWords.en
        home.Text, neighbor.Text = buildWords.home, buildWords.next
        local cost = Economy.cost(currentStage)
        local saving = player:GetAttribute("PlanetSaves")
        local mask = (player:GetAttribute("SettlementProjects") :: number?) or 0
        local milestone = Economy.canEvolve(currentStage, mask)
        hint.Text = if saving == false then words.noSaves elseif Input.TouchEnabled and not Input.MouseEnabled then words.touchHint else words.hint
        hint.TextWrapped, hint.TextTruncate = false, Enum.TextTruncate.AtEnd
        progress.Visible = current == own and milestone and cost ~= nil and not (shownMatter >= (cost or 0))
        local ratio = if cost then math.clamp(shownMatter / cost, 0, 1) else 0
        progress.Size = UDim2.new(ratio, -8 * ratio, 0, 2)
        if current ~= own then
            evolve.Text = words.visiting .. tostring(current:GetAttribute("OwnerName") or current.Name)
            evolve.Active = false
        elseif not cost then
            evolve.Text, evolve.Active = words.complete, false
        elseif not milestone then
            evolve.Text, evolve.Active = (if currentStage >= Economy.MedievalStage then buildWords.modernGate else buildWords.gate), false
        else
            evolve.Text = string.format("%s    %d / %d", words.evolve, shownMatter, cost)
            evolve.Active = shownMatter >= cost
        end
        evolve.BackgroundColor3 = if evolve.Active then mint else Color3.fromRGB(31, 53, 73)
        evolve.TextColor3 = if evolve.Active then dark else white
        updateAtlas()
        updateConstruction()
    end
    local function announce(text: string)
        lastToast += 1
        local thisToast = lastToast
        if rewardTween then rewardTween:Cancel() end
        toast.Text, toast.TextTransparency = text, 0
        task.delay(1.25, function()
            if thisToast ~= lastToast then return end
            local animation = Tween:Create(toast, TweenInfo.new(0.42), {TextTransparency = 1})
            rewardTween = animation
            animation:Play()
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
        local animation = Tween:Create(counter, TweenInfo.new(0.26, Enum.EasingStyle.Quad), {Value = shownMatter})
        counterTween = animation
        animation:Play()
        update()
    end
    player:GetAttributeChangedSignal("Matter"):Connect(updateMatter)
    player:GetAttributeChangedSignal("PlanetSaves"):Connect(update)
    evolve.Activated:Connect(function()
        if evolve.Active and current == own then remote:FireServer("Evolve") end
    end)
    buildButton.Activated:Connect(function()
        construction.Visible, dock.Visible = true, false
        updateConstruction()
    end)
    closeBuild.Activated:Connect(function() construction.Visible, dock.Visible = false, true end)
    player:GetAttributeChangedSignal("SettlementProjects"):Connect(update)
    atlasButton.Activated:Connect(function()
        overlay.Visible, dock.Visible = true, false
        updateAtlas()
    end)
    close.Activated:Connect(function() overlay.Visible, dock.Visible = false, true end)
    expedition.Activated:Connect(function()
        if expedition.Active then remote:FireServer("Expedition") end
    end)
    player:GetAttributeChangedSignal("WildlifeDiscoveries"):Connect(updateAtlas)
    player:GetAttributeChangedSignal("ExpeditionReadyAt"):Connect(updateAtlas)
    task.spawn(function()
        while gui.Parent do
            task.wait(0.5)
            if overlay.Visible then updateAtlas() end
        end
    end)
    home.Activated:Connect(function() selectWorld("home") end)
    neighbor.Activated:Connect(function() selectWorld("next") end)
    language.Activated:Connect(function()
        lang = if lang == "en" then "ru" else "en"
        update()
    end)
    remote.OnClientEvent:Connect(function(event: string, value: number)
        if event == "Harvested" then announce(string.format("+%d %s", value, (if lang == "ru" then strings.ru else strings.en).matter)) end
        if event == "Evolved" then announce((if lang == "ru" then strings.ru else strings.en).evolved) end
        local project = Economy.Projects[value]
        if event == "ProjectBuilt" and project then
            announce(if lang == "en" then project.en else project.ru)
        end
        local species = Catalog[value]
        if event == "Discovered" and species then
            announce((if lang == "ru" then atlasWords.ru else atlasWords.en).found .. (if lang == "ru" then species.ru else species.en))
        end
    end)
    setWorld(own)
    local function showOffline()
        local offline = player:GetAttribute("OfflineMatter")
        if typeof(offline) == "number" and offline > 0 then announce(string.format("+%d %s%s", offline, (if lang == "ru" then strings.ru else strings.en).matter, (if lang == "ru" then strings.ru else strings.en).offline)) end
    end
    if player:GetAttribute("OfflineMatter") == nil then
        player:GetAttributeChangedSignal("OfflineMatter"):Once(showOffline)
    else
        showOffline()
    end
    return setWorld
end

return UI
