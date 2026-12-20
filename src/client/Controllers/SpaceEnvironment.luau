--!strict
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Space = {}

local function dot(parent: Instance, position: Vector3, size: number, tint: Color3): Part
    local part = Instance.new("Part")
    part.Shape = Enum.PartType.Ball
    part.Material = Enum.Material.Neon
    part.Color = tint
    part.Anchored = true
    part.CastShadow = false
    part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
    part.Size = Vector3.one * size
    part.Position = position
    part.Parent = parent
    return part
end

function Space.start(parent: Instance)
    Lighting.ClockTime = 14.4
    Lighting.Brightness = 2.2
    Lighting.Ambient = Color3.fromRGB(73, 70, 105)
    Lighting.OutdoorAmbient = Color3.fromRGB(94, 100, 137)
    Lighting.FogColor = Color3.fromRGB(6, 8, 21)
    Lighting.FogStart, Lighting.FogEnd = 4400, 13000
    local sky = Instance.new("Sky")
    sky.Name = "OrbitalSky"
    sky.SkyboxBk, sky.SkyboxDn, sky.SkyboxFt = "", "", ""
    sky.SkyboxLf, sky.SkyboxRt, sky.SkyboxUp = "", "", ""
    sky.CelestialBodiesShown = false
    sky.StarCount = 0
    sky.Parent = Lighting
    local bloom = Instance.new("BloomEffect")
    bloom.Name = "OrbitalBloom"
    bloom.Intensity, bloom.Size, bloom.Threshold = 0.34, 26, 1.18
    bloom.Parent = Lighting
    local grade = Instance.new("ColorCorrectionEffect")
    grade.Name = "OrbitalGrade"
    grade.Contrast, grade.Saturation = 0.045, 0.085
    grade.TintColor = Color3.fromRGB(249, 248, 255)
    grade.Parent = Lighting
    local model = Instance.new("Model")
    model.Name = "LocalStarfield"
    local random = Random.new(71403)
    local colors = {Color3.fromRGB(197, 219, 255), Color3.fromRGB(119, 154, 240), Color3.fromRGB(246, 209, 186), Color3.fromRGB(153, 121, 222)}
    local n = if game:GetService("UserInputService").TouchEnabled then 285 else 670
    for i = 1, n do
        local direction = random:NextUnitVector()
        local cluster = i % 3 == 0
        if cluster then
            direction = Vector3.new(direction.X, direction.Y * 0.16 + direction.X * 0.31, direction.Z).Unit
        end
        local far = random:NextNumber(1400, 2600)
        local size = random:NextNumber(1.25, 4.5) * (far / 2000) * (if i % 23 == 0 then 1.95 else 1)
        dot(model, direction * far, size, colors[random:NextInteger(1, #colors)])
    end
    local trail = dot(model, Vector3.zero, 3.2, Color3.fromRGB(163, 212, 255))
    trail.Shape = Enum.PartType.Block
    trail.Size = Vector3.new(0.85, 0.85, 38)
    trail.Transparency = 1
    local center = Vector3.zero
    local clock = 0
    RunService.Heartbeat:Connect(function(dt)
        clock = (clock + dt) % 22
        if clock > 1.6 then
            if trail.Transparency < 1 then trail.Transparency = 1 end
            return
        end
        local p = center + Vector3.new(360 - clock * 390, 550 - clock * 110, -1050)
        trail.CFrame = CFrame.lookAt(p, p + Vector3.new(-390, -110, 0))
        trail.Transparency = 0.12 + math.abs(clock / 0.8 - 1) * 0.85
    end)
    model.WorldPivot = CFrame.identity
    model.Parent = parent
    return function(position: Vector3)
        center = position
        model:PivotTo(CFrame.new(position))
    end
end

return Space
