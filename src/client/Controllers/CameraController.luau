--!strict
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Geometry = require(Shared.PlanetGeometry)
local Config = require(Shared.GameConfig)
local InputController = require(script.Parent.InputController)
local Orbit = {}

function Orbit.start(initial: BasePart, onTap: (Vector2) -> ())
    local focus = initial
    local center = focus.Position
    local function openingAngles(anchor: BasePart): (number, number)
        local seed = anchor:GetAttribute("Seed")
        if typeof(seed) ~= "number" then return 0.43, 0.31 end
        local tree = Geometry.starterTree(seed, Geometry.craters(seed))
        return math.atan2(tree.X, tree.Z) + 0.24, math.clamp(math.asin(tree.Y) - 0.56, -1.1, 0.8)
    end

    local azimuth, elevation = openingAngles(focus)
    local goalAzimuth, goalElevation = azimuth, elevation
    local zoom, goalZoom = 1, 1
    InputController.start(function(delta)
        goalAzimuth -= delta.X * 0.007
        goalElevation = math.clamp(goalElevation + delta.Y * 0.007, -1.43, 1.43)
    end, function(amount)
        goalZoom = math.clamp(goalZoom * math.exp(-amount), 0.60, 2.00)
    end, onTap)
    RunService:BindToRenderStep("BuildAPlanetOrbit", Enum.RenderPriority.Camera.Value + 1, function(dt)
        local camera = Workspace.CurrentCamera
        if not camera then return end
        camera.CameraType = Enum.CameraType.Scriptable
        camera.FieldOfView = 51
        local a = 1 - math.exp(-dt * 15)
        center = center:Lerp(focus.Position, a)
        azimuth += (goalAzimuth - azimuth) * a
        elevation += (goalElevation - elevation) * a
        zoom += (goalZoom - zoom) * a
        local viewport = camera.ViewportSize
        local aspect = math.max(0.32, viewport.X / math.max(1, viewport.Y))
        -- Fit the globe to the smaller axis. Portrait screens fill the width;
        -- landscape screens leave room above and below for the safe-area HUD.
        local frame = math.min(if viewport.Y < 500 then 0.57 else 0.69, 0.86 * aspect)
        local halfAngle = math.atan(math.tan(math.rad(camera.FieldOfView / 2)) * frame)
        local fit = (Config.Radius + 4) / math.sin(halfAngle)
        local distance = math.max(Config.Radius + 18, fit * zoom)
        local offset = Vector3.new(math.sin(azimuth) * math.cos(elevation), math.sin(elevation), math.cos(azimuth) * math.cos(elevation)) * distance
        camera.Focus = CFrame.new(center)
        camera.CFrame = CFrame.lookAt(center + offset, center)
    end)
    return function(nextFocus: BasePart)
        focus = nextFocus
        local yaw, pitch = openingAngles(nextFocus)
        goalAzimuth = azimuth + math.atan2(math.sin(yaw - azimuth), math.cos(yaw - azimuth))
        goalElevation, goalZoom = pitch, 1
    end
end

return Orbit
