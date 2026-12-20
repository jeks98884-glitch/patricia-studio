--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Input = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared.EconomyConfig)
local Geometry = require(Shared.PlanetGeometry)
local Config = require(Shared.GameConfig)
local Fragments = {}

function Fragments.start(parent: Instance, anchor: BasePart, remote: RemoteEvent)
    local seed = anchor:GetAttribute("Seed") :: number
    local folder = Instance.new("Folder")
    folder.Name = "MatterFragments"
    folder.Parent = parent
    local markers: {BasePart} = {}
    local cooling: {number} = {}
    local requested: {number} = {}
    local visible = true
    for id = 1, Economy.FragmentCount do
        local p = Instance.new("Part")
        p.Name = "Fragment" .. id
        p.Anchored, p.CastShadow, p.CanCollide, p.CanTouch = true, false, false, false
        p.Material = Enum.Material.Neon
        p.Color = if Economy.fragmentValue(id) == 6 then Color3.fromRGB(255, 206, 114) else Color3.fromRGB(112, 245, 210)
        p.Size = Vector3.new(1.52, 2.52, 1.52)
        p:SetAttribute("FragmentId", id)
        local attr = "FragmentReady" .. id
        local initial = anchor:GetAttribute(attr)
        cooling[id] = if typeof(initial) == "number" then initial else 0
        requested[id] = 0
        anchor:GetAttributeChangedSignal(attr):Connect(function()
            local value = anchor:GetAttribute(attr)
            if typeof(value) == "number" then cooling[id] = value end
        end)
        p.Transparency, p.CanQuery = 1, false
        p.Parent = folder
        markers[id] = p
    end
    local budget = 0
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    params.FilterDescendantsInstances = {parent}
    RunService.Heartbeat:Connect(function(dt)
        budget += dt
        if budget < 1 / 30 then return end
        budget = 0
        local now = Workspace:GetServerTimeNow()
        for id, p in markers do
            local ready = visible and now >= cooling[id] and now >= requested[id]
            local transparency = if ready then 0 else 1
            if p.Transparency ~= transparency then p.Transparency, p.CanQuery = transparency, ready end
            if ready then
                local phase = (now % 120) * (2 * math.pi / 120) + (seed % 6283) * 0.001
                local n = Geometry.direction(id, Economy.FragmentCount, phase)
                local radius = Config.Radius + 11 + math.sin(phase * 4 + id) * 1.25
                p.CFrame = Geometry.surfaceFrame(anchor.Position + n * radius, n, phase * 5 + id) * CFrame.Angles(0.42, 0, 0.58)
            end
        end
    end)
    local function setVisible(nextVisible: boolean) visible = nextVisible end
    local function collect(point: Vector2)
        local camera = Workspace.CurrentCamera
        if not camera or not visible then return end
        local ray = camera:ViewportPointToRay(point.X, point.Y)
        local result = Workspace:Raycast(ray.Origin, ray.Direction * 420, params)
        local now = Workspace:GetServerTimeNow()
        local id: number? = nil
        if result and result.Instance.Parent == folder then
            local value = result.Instance:GetAttribute("FragmentId")
            if typeof(value) == "number" then id = value end
        elseif Input.TouchEnabled then
            -- A phone tap near a small crystal can still pick it, provided it
            -- is visible and is not behind a globe or another opaque surface.
            local best = 25
            for index, marker in markers do
                if not marker.CanQuery or now < cooling[index] or now < requested[index] then continue end
                local projected, onScreen = camera:WorldToViewportPoint(marker.Position)
                local distance = (Vector2.new(projected.X, projected.Y) - point).Magnitude
                if onScreen and distance < best then
                    local pick = camera:ViewportPointToRay(projected.X, projected.Y)
                    local visibleHit = Workspace:Raycast(pick.Origin, (marker.Position - pick.Origin) * 1.01, params)
                    if visibleHit and visibleHit.Instance == marker then best, id = distance, index end
                end
            end
        end
        if not id or now < cooling[id] or now < requested[id] then return end
        requested[id] = now + 0.5
        remote:FireServer("Harvest", id)
    end
    return setVisible, collect
end

return Fragments
