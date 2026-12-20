--!strict
local Input = game:GetService("UserInputService")
local InputController = {}

function InputController.start(rotate: (Vector2) -> (), zoom: (number) -> (), tap: (Vector2) -> ())
    local mouseButton: Enum.UserInputType? = nil
    local mouseStart: Vector2? = nil
    local mouseMoved = 0
    local touches: {[InputObject]: {start: Vector2, last: Vector2, dragged: boolean}} = {}
    local function point(event: InputObject): Vector2
        return Vector2.new(event.Position.X, event.Position.Y)
    end
    local function secondTouch(current: InputObject): InputObject?
        for other in touches do
            if other ~= current then return other end
        end
        return nil
    end
    Input.InputBegan:Connect(function(event, consumed)
        if consumed then return end
        local kind = event.UserInputType
        if (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2) and not mouseButton then
            mouseButton = kind
            mouseStart = point(event)
            mouseMoved = 0
        elseif kind == Enum.UserInputType.Touch then
            local other = secondTouch(event)
            if other and secondTouch(other) then return end
            touches[event] = {start = point(event), last = point(event), dragged = other ~= nil}
            for contact, entry in touches do
                if contact ~= event then entry.dragged = true end
            end
        end
    end)
    Input.InputChanged:Connect(function(event, consumed)
        local kind = event.UserInputType
        if kind == Enum.UserInputType.MouseWheel then
            if not consumed then zoom(event.Position.Z * 0.13) end
        elseif kind == Enum.UserInputType.MouseMovement and mouseButton and mouseStart then
            local delta = Vector2.new(event.Delta.X, event.Delta.Y)
            mouseMoved += delta.Magnitude
            if mouseMoved > 5 then rotate(delta) end
        elseif kind == Enum.UserInputType.Touch then
            local entry = touches[event]
            if not entry then return end
            local nextPoint = point(event)
            local other = secondTouch(event)
            if other then
                local a = (entry.last - touches[other].last).Magnitude
                local b = (nextPoint - touches[other].last).Magnitude
                if a >= 9 and b >= 9 then zoom(math.log(b / a)) end
            else
                if (nextPoint - entry.start).Magnitude > 8 then entry.dragged = true end
                if entry.dragged then rotate(nextPoint - entry.last) end
            end
            entry.last = nextPoint
        end
    end)
    Input.InputEnded:Connect(function(event, consumed)
        if mouseButton and event.UserInputType == mouseButton then
            local collect = mouseButton == Enum.UserInputType.MouseButton1 and mouseMoved <= 5
            mouseButton, mouseStart = nil, nil
            if collect and not consumed and event.UserInputState ~= Enum.UserInputState.Cancel then tap(point(event)) end
        elseif event.UserInputType == Enum.UserInputType.Touch then
            local entry = touches[event]
            touches[event] = nil
            if entry and not entry.dragged and (point(event) - entry.start).Magnitude <= 8 and not consumed and event.UserInputState ~= Enum.UserInputState.Cancel then
                tap(point(event))
            end
        end
    end)
    Input.WindowFocusReleased:Connect(function()
        mouseButton, mouseStart = nil, nil
        table.clear(touches)
    end)
end

return InputController
