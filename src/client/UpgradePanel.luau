--!strict
local Players=game:GetService('Players')
local RS=game:GetService('ReplicatedStorage')
local Catalog=require(RS.CornerShiftShared.UpgradeCatalog)
local Panel={}
local RGB=Color3.fromRGB
local dark,paper,muted,mint,orange=RGB(26,37,43),RGB(247,230,198),RGB(198,209,204),RGB(132,221,178),RGB(255,179,120)

local function round(p: GuiObject,n: number)
    local c=Instance.new('UICorner'); c.CornerRadius=UDim.new(0,n); c.Parent=p
end
local function copy(p: Instance,name: string,h: number,pt: number,bold: boolean): TextLabel
    local l=Instance.new('TextLabel'); l.Name=name; l.Size=UDim2.new(1,0,0,h); l.BackgroundTransparency=1
    l.TextWrapped=true; l.TextXAlignment=Enum.TextXAlignment.Left; l.TextColor3=paper
    l.Font=if bold then Enum.Font.GothamBold else Enum.Font.Gotham; l.TextSize=pt; l.Parent=p
    return l
end
local function button(p: Instance,name: string): TextButton
    local b=Instance.new('TextButton'); b.Name=name; b.Text=name; b.TextColor3=paper; b.BackgroundColor3=RGB(51,86,81)
    b.Font=Enum.Font.GothamBold; b.TextSize=14; b.TextWrapped=true; b.Parent=p; round(b,8)
    return b
end
function Panel.mount(gui: ScreenGui,card: Frame,state: Instance)
    local player=Players.LocalPlayer
    local open=button(card,'Browse shop upgrades'); open.LayoutOrder=8; open.Size=UDim2.new(1,0,0,44); open.Visible=false
    local backdrop=Instance.new('TextButton'); backdrop.Name='Upgrade scrim'; backdrop.Text=''; backdrop.AutoButtonColor=false
    backdrop.BackgroundColor3=RGB(8,14,17); backdrop.BackgroundTransparency=.28
    backdrop.Size=UDim2.fromScale(1,1); backdrop.ZIndex=5; backdrop.Visible=false; backdrop.Parent=gui
    local panel=Instance.new('Frame'); panel.Name='Upgrade catalog'; panel.AnchorPoint=Vector2.new(.5,.5)
    panel.Position=UDim2.fromScale(.5,.5); panel.Size=UDim2.new(1,-20,1,-18); panel.BackgroundColor3=dark
    panel.ZIndex=6; panel.Parent=backdrop; round(panel,12)
    local limit=Instance.new('UISizeConstraint'); limit.MaxSize=Vector2.new(560,600); limit.Parent=panel
    local title=copy(panel,'Shop heading',36,20,true); title.Text='SHOP UPGRADES'; title.Position=UDim2.fromOffset(12,4)
    title.Size=UDim2.new(1,-112,0,42); title.ZIndex=7
    local close=button(panel,'Close'); close.Size=UDim2.fromOffset(84,44); close.Position=UDim2.new(1,-94,0,6); close.ZIndex=7
    local info=copy(panel,'Purchase feedback',44,13,false); info.Position=UDim2.fromOffset(12,52); info.Size=UDim2.new(1,-24,0,44); info.ZIndex=7; info.Text=''
    local tabs: {[string]: TextButton}={}
    local tabNames={{'upgrade','Upgrades'},{'staff','Hire staff'},{'expand','Expand shop'}}
    local activeTab='upgrade'
    local tabBar=Instance.new('Frame'); tabBar.Name='Shop tabs'; tabBar.BackgroundTransparency=1; tabBar.Position=UDim2.fromOffset(10,98)
    tabBar.Size=UDim2.new(1,-20,0,44); tabBar.ZIndex=7; tabBar.Parent=panel
    local tabLayout=Instance.new('UIListLayout'); tabLayout.FillDirection=Enum.FillDirection.Horizontal; tabLayout.Padding=UDim.new(0,6); tabLayout.Parent=tabBar
    for _,def in tabNames do
        local tab=button(tabBar,def[2]); tab.Name=def[1]; tab.Text=def[2]; tab.Size=UDim2.new(1/3,-4,1,0); tab.ZIndex=8
        tabs[def[1]]=tab
    end
    local scroll=Instance.new('ScrollingFrame'); scroll.Name='Upgrade list'; scroll.BorderSizePixel=0; scroll.BackgroundTransparency=1
    scroll.Position=UDim2.fromOffset(10,148); scroll.Size=UDim2.new(1,-20,1,-158); scroll.ZIndex=7
    scroll.CanvasSize=UDim2.new(); scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y; scroll.ScrollingDirection=Enum.ScrollingDirection.Y
    scroll.ScrollBarThickness=5; scroll.ScrollBarImageColor3=muted; scroll.Parent=panel
    local layout=Instance.new('UIListLayout'); layout.SortOrder=Enum.SortOrder.LayoutOrder; layout.Padding=UDim.new(0,6); layout.Parent=scroll
    local rows: {[string]: TextButton}={}
    local rowFrames: {[string]: Frame}={}
    local desk: BasePart?=nil
    local lastBuy=-math.huge
    local purchase=state:FindFirstChild('BuyUpgrade')
    local function deskPart(): BasePart?
        if desk and desk.Parent then return desk end
        local world=workspace:FindFirstChild('CornerShift')
        local stations=world and world:FindFirstChild('Stations')
        local p=stations and stations:FindFirstChild('Phone')
        if p and p:IsA('BasePart') then desk=p; return p end
        return nil
    end
    local function atDesk(p: BasePart?): boolean
        local character=player.Character
        local root=character and character:FindFirstChild('HumanoidRootPart')
        return p~=nil and root~=nil and root:IsA('BasePart') and (root.Position-p.Position).Magnitude<=9
    end
    for i,entry in Catalog.ordered do
        local id=entry.id
        local row=Instance.new('Frame'); row.Name=entry.name; row.Size=UDim2.new(1,-8,0,118)
        row.LayoutOrder=i; row.BackgroundColor3=RGB(36,52,58); row.ZIndex=8; row.Parent=scroll; round(row,8)
        local name=copy(row,'Name',24,15,true); name.Position=UDim2.fromOffset(10,5); name.Size=UDim2.new(1,-20,0,24); name.ZIndex=9; name.Text=entry.name
        local effect=copy(row,'Effect',34,13,false); effect.Position=UDim2.fromOffset(10,29); effect.Size=UDim2.new(1,-20,0,34); effect.ZIndex=9; effect.Text=entry.effect
        local gate=copy(row,'Unlock condition',44,12,false); gate.Position=UDim2.fromOffset(10,68); gate.Size=UDim2.new(1,-138,0,44); gate.ZIndex=9; gate.TextColor3=muted; gate.Text=entry.unlock
        local buy=button(row,'Buy $'..entry.cost); buy.Size=UDim2.fromOffset(112,44); buy.Position=UDim2.new(1,-122,0,68); buy.ZIndex=9
        rows[id]=buy
        rowFrames[id]=row
        buy.Activated:Connect(function()
            local station=deskPart()
            if not backdrop.Visible or state:GetAttribute('ShopReady')~=true or not station or not atDesk(station) or not buy.Active then return end
            if os.clock()-lastBuy<.55 then return end
            if purchase and purchase:IsA('RemoteEvent') then
                lastBuy=os.clock(); purchase:FireServer(id)
            end
        end)
    end
    local resultText=''; local resultOK=false; local untilAt=0
    local function render()
        local ready=state:GetAttribute('ShopReady')==true
        open.Visible=ready
        if not ready then backdrop.Visible=false end
        if not backdrop.Visible then return end
        local near=atDesk(deskPart())
        local raw=state:GetAttribute('Cash'); local cash=if typeof(raw)=='number' then raw else 0
        local recent=os.clock()<untilAt
        info.Text=('$%d shared cash  •  %s'):format(cash,if recent then resultText elseif near then 'Choose an upgrade.' else 'Browse here. Buy at the service desk.')
        info.TextColor3=if recent then (if resultOK then mint else orange) else muted
        for key,tab in tabs do
            tab.BackgroundColor3=if key==activeTab then RGB(40,97,81) else RGB(51,86,81)
        end
        for _,entry in Catalog.ordered do
            local id=entry.id; local buy=rows[id]
            rowFrames[id].Visible=entry.kind==activeTab
            local verb=if entry.kind=='staff' then 'Hire' elseif entry.kind=='expand' then 'Build' else 'Buy'
            local done=if entry.kind=='staff' then 'Hired' elseif entry.kind=='expand' then 'Built' else 'Installed'
            local owned=state:GetAttribute('Owned_'..id)==true
            local unlocked=state:GetAttribute('Unlocked_'..id)==true
            local available=near and unlocked and not owned and cash>=entry.cost
            buy.Active=available; buy.Selectable=available; buy.AutoButtonColor=available
            buy.BackgroundColor3=if available then RGB(40,97,81) else RGB(50,61,65)
            buy.Text=if owned then done elseif not unlocked then ('$%d · locked'):format(entry.cost)
                elseif cash<entry.cost then ('$%d needed'):format(entry.cost) else ('%s $%d'):format(verb,entry.cost)
        end
    end
    local function openPanel()
        if state:GetAttribute('ShopReady')~=true then return end
        backdrop.Visible=true; untilAt=0; render()
    end
    for key,tab in tabs do
        tab.Activated:Connect(function() activeTab=key; scroll.CanvasPosition=Vector2.zero; render() end)
    end
    open.Activated:Connect(openPanel)
    close.Activated:Connect(function() backdrop.Visible=false end)
    local event=state:WaitForChild('ShopOpened',5)
    if event and event:IsA('RemoteEvent') then event.OnClientEvent:Connect(openPanel) end
    return {render=render, feedback=function(text: string, success: boolean)
        if backdrop.Visible then resultText=text; resultOK=success; untilAt=os.clock()+3; render() end
    end}
end
return Panel
