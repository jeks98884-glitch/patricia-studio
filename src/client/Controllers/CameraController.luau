--!strict
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local InputController = require(script.Parent.InputController)
local Orbit = {}

function Orbit.start(initial: BasePart, onTap: (Vector2) -> ())
    local focus = initial
    local center = focus.Position
    local azimuth, elevation, distance = 0.43, 0.31, 92
    local goalAzimuth, goalElevation, goalDistance = azimuth, elevation, distance
    InputController.start(function(delta)
        goalAzimuth -= delta.X * 0.007
        goalElevation = math.clamp(goalElevation + delta.Y * 0.007, -1.43, 1.43)
    end, function(amount)
        goalDistance = math.clamp(goalDistance * math.exp(-amount), 53, 180)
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
        distance += (goalDistance - distance) * a
        local portrait = camera.ViewportSize.X > 0 and camera.ViewportSize.Y > camera.ViewportSize.X
        local aspectScale = if portrait then math.clamp(camera.ViewportSize.Y / camera.ViewportSize.X * 0.83, 1, 1.95) else 1
        local offset = Vector3.new(math.sin(azimuth) * math.cos(elevation), math.sin(elevation), math.cos(azimuth) * math.cos(elevation)) * distance * aspectScale
        camera.Focus = CFrame.new(center)
        camera.CFrame = CFrame.lookAt(center + offset, center)
    end)
    return function(nextFocus: BasePart)
        focus = nextFocus
    end
end

return Orbit
