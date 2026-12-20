--!strict
local Players=game:GetService('Players')
local RunService=game:GetService('RunService')
local Workspace=game:GetService('Workspace')
local UserInputService=game:GetService('UserInputService')
local UpgradePanel=require(script.Parent.UpgradePanel)
local GaragePanel=require(script.Parent.GaragePanel)
local channel=game:GetService('ReplicatedStorage'):WaitForChild('CornerShift',20)
if not channel then warn('Corner Shift server state did not appear. Check server Output.'); return end
local state=channel
local feedback=channel:WaitForChild('Feedback', 10)
local player=Players.LocalPlayer
local RGB=Color3.fromRGB
local ink,paper,muted,mint,orange=RGB(26,37,43),RGB(247,230,198),RGB(198,209,204),RGB(132,221,178),RGB(255,179,120)
local gui=Instance.new('ScreenGui'); gui.Name='CornerShift'; gui.ResetOnSpawn=false
-- Respect Roblox's core UI and phone cutouts. Keep the lower corners free for native controls.
gui.ScreenInsets=Enum.ScreenInsets.CoreUISafeInsets; gui.DisplayOrder=1
local card=Instance.new('Frame'); card.Name='Shift ticket'; card.Position=UDim2.fromOffset(12,10)
card.Size=UDim2.new(1,-24,0,0); card.BackgroundColor3=ink; card.BackgroundTransparency=.06
card.AutomaticSize=Enum.AutomaticSize.Y; card.Parent=gui
local lim=Instance.new('UISizeConstraint'); lim.MaxSize=Vector2.new(370,850); lim.Parent=card
local edge=Instance.new('UIStroke'); edge.Color=RGB(89,113,107); edge.Transparency=.3; edge.Parent=card
local round=Instance.new('UICorner'); round.CornerRadius=UDim.new(0,12); round.Parent=card
local pad=Instance.new('UIPadding'); pad.PaddingTop=UDim.new(0,9); pad.PaddingBottom=UDim.new(0,10)
pad.PaddingLeft=UDim.new(0,12); pad.PaddingRight=UDim.new(0,12); pad.Parent=card
local layout=Instance.new('UIListLayout'); layout.SortOrder=Enum.SortOrder.LayoutOrder; layout.Padding=UDim.new(0,3); layout.Parent=card
local function label(name: string,order: number,size: number,height: number,col: Color3,bold: boolean,wrap: boolean?)
    local t=Instance.new('TextLabel'); t.Name=name; t.LayoutOrder=order; t.Size=UDim2.new(1,0,0,height)
    t.BackgroundTransparency=1; t.TextXAlignment=Enum.TextXAlignment.Left; t.TextYAlignment=Enum.TextYAlignment.Center
    t.Font=bold and Enum.Font.GothamBold or Enum.Font.Gotham; t.TextSize=size; t.TextColor3=col
    t.TextWrapped=wrap==true; if wrap then t.AutomaticSize=Enum.AutomaticSize.Y end
    t.Text=''; t.Parent=card; return t
end
local header=Instance.new('Frame'); header.Name='Ticket header'; header.LayoutOrder=1
header.Size=UDim2.new(1,0,0,22); header.BackgroundTransparency=1; header.Parent=card
local title=label('Shift and time',1,17,22,paper,true,nil)
title.Parent=header
local compactButton=Instance.new('TextButton'); compactButton.Name='Toggle shift details'; compactButton.Visible=false
compactButton.AnchorPoint=Vector2.new(1,0); compactButton.Position=UDim2.fromScale(1,0); compactButton.Size=UDim2.fromOffset(76,44)
compactButton.Text='Minimize'; compactButton.Font=Enum.Font.GothamBold; compactButton.TextSize=12
compactButton.TextColor3=paper; compactButton.BackgroundColor3=RGB(51,86,81); compactButton.Parent=header
local compactCorner=Instance.new('UICorner'); compactCorner.CornerRadius=UDim.new(0,8); compactCorner.Parent=compactButton
local compact=false
local stock=label('Cash and stock',2,14,19,muted,false,true)
local temp=label('Freezer and queue',3,14,19,mint,true,true)
local order=label('Next order',4,14,18,paper,true,true)
local note=label('Shift note',5,14,18,muted,false,true)
local receipt=label('Closing receipt',6,14,18,paper,true,true)
local help=label('Controls',7,12,17,muted,false,true)
local goal=label('Shift goal',9,13,17,muted,false,true)
local function get(k: string): string?
    local value=state:GetAttribute(k)
    return if typeof(value)=='string' then value else nil
end
local function n(k: string): number
    local value=state:GetAttribute(k)
    return if typeof(value)=='number' then value else 0
end
local function stamp(seconds: number) local s=math.max(0,math.ceil(seconds)); return ('%d:%02d'):format(s//60,s%60) end
local function set(t: TextLabel,s: string) if t.Text~=s then t.Text=s end end
local shop=UpgradePanel.mount(gui,card,state)
task.spawn(GaragePanel.mount,gui,state)
local personalText = ''
local personalUntil = 0
local personalSuccess = false
local personalPhase: unknown = nil
local personalDay: unknown = nil
local dirty=true; local passed=.25
compactButton.Activated:Connect(function() compact=not compact; dirty=true end)
local function show()
    local phase=get('Phase') or 'prep'; local now=Workspace:GetServerTimeNow()
    local camera=Workspace.CurrentCamera
    local touchTicket=phase=='open' and UserInputService.TouchEnabled and camera~=nil and camera.ViewportSize.Y<=520
    local minimize=touchTicket and compact
    compactButton.Visible=touchTicket
    compactButton.Text=if minimize then 'Details' else 'Minimize'
    header.Size=UDim2.new(1,0,0,if touchTicket then 44 else 22)
    title.Size=UDim2.new(1,if touchTicket then -82 else 0,1,0)
    local extra=if phase=='open' then stamp(n('CloseAt')-now)..' until close' elseif phase=='closed' then (if state:GetAttribute('HasReceipt')==true then 'receipt' else 'shop closed') else 'pre-opening'
    set(title,('SHIFT %d  /  %s'):format(math.max(1,n('Day')),extra))
    set(stock,('$%d cash  |  %d groceries  |  %d frozen'):format(n('Cash'),n('Stock'),n('Frozen')))
    local power=get('Power'); local mode
    if power=='down' then mode='Freezer down  '..stamp(n('HoldAt')-now)
    elseif power=='hold' then mode='Freezer on hold'
    else mode='Freezer cold' end
    if n('RepairAt')>0 then mode=mode..'  /  Service '..stamp(n('RepairAt')-now) end
    temp.TextColor3=(power=='cold') and mint or orange
    temp.Visible=phase=='open'; set(temp,mode..('  |  %d in line'):format(n('Line')))
    local item=get('Order') or ''; if n('Held')>0 then item=item..((#item>0) and '  ' or '')..('%d in tote.'):format(n('Held')) end
    local carry=player:GetAttribute('Carry')
    if typeof(carry)=='string' and carry~='' then item=item..((#item>0) and '  ' or '')..('You carry %s.'):format(carry) end
    order.Visible=phase=='open' and item~=''; set(order,item)
    local showPersonal=now<personalUntil and personalPhase==phase and personalDay==n('Day')
    set(note,if showPersonal then personalText else get('Note') or 'Find the shift board to open the shop.')
    note.Visible=not minimize or showPersonal or state:GetAttribute('NeedsAttention')==true
    note.TextColor3=if showPersonal then (if personalSuccess then mint else orange) else muted
    receipt.Visible=phase=='closed' and state:GetAttribute('HasReceipt')==true
    set(receipt,('%d/5 stars  |  %+d net cash\n%d served  |  %d left  |  %d packs lost\n%d substitutions  |  $%d tips  |  $%d goal bonus'):format(n('Stars'),n('Margin'),n('Served'),n('Left'),n('Lost'),n('Substitutions'),n('Tips'),n('GoalBonus')))
    goal.Visible=phase=='open' and not minimize
    set(goal,('%s  |  Streak: %d\n$5 goal: %s'):format(get('Event') or 'Shift',n('Streak'),get('Goal') or ''))
    help.Visible=phase~='open'; set(help,if phase=='prep' then 'Take groceries from the aisle or frozen from the freezer, then hand them over at checkout. Tap a prompt or press E.' elseif phase=='closed' and state:GetAttribute('HasReceipt')==true then 'Service desk: upgrades, hire staff and expand the shop. Car dealer on the sidewalk: buy and drive cars.' elseif get('SaveNotice') then get('SaveNotice') or '' elseif state:GetAttribute('Persistent')==true then 'Host progress saves after each shift and purchase. The service desk hires staff and expands the shop.' else 'Progress is kept for this session only.')
end
state.AttributeChanged:Connect(function() dirty=true end)
player:GetAttributeChangedSignal('Carry'):Connect(function() dirty=true end)
if feedback and feedback:IsA('RemoteEvent') then
    feedback.OnClientEvent:Connect(function(text: unknown,success: unknown,phase: unknown,day: unknown,isPurchase: unknown)
        if typeof(text)~='string' then return end
        personalText=text; personalSuccess=success==true; personalUntil=Workspace:GetServerTimeNow()+3
        personalPhase=phase; personalDay=day; dirty=true
        if isPurchase==true then shop.feedback(text,personalSuccess) end
    end)
end
RunService.RenderStepped:Connect(function(dt)
    passed+=dt
    if dirty or passed>=.25 then dirty=false; passed=0; show(); shop.render() end
end)
show(); gui.Parent=player:WaitForChild('PlayerGui')
