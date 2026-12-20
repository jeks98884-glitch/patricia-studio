--!strict
local Config = require(script.Parent.GameConfig)
local Geometry = {}
local GOLDEN_ANGLE = math.pi * (3 - math.sqrt(5))

function Geometry.seedForUser(userId: number): number
    return ((userId % 104729) * 7919 + 17) % 2147483646 + 1
end

function Geometry.direction(index: number, count: number, angle: number): Vector3
    local y = 1 - 2 * (index - 0.5) / count
    local r = math.sqrt(math.max(0, 1 - y * y))
    local a = angle + index * GOLDEN_ANGLE
    return Vector3.new(r * math.cos(a), y, r * math.sin(a))
end

function Geometry.craters(seed: number): {{normal: Vector3, width: number, depth: number}}
    local list = {}
    for i = 1, 8 do
        list[i] = {
            normal = Geometry.direction(i, 8, (seed % 6283) * 0.001),
            width = 0.022 + ((seed + i * 53) % 80) * 0.001,
            depth = 0.65 + ((seed + i * 31) % 105) * 0.01,
        }
    end
    return list
end

function Geometry.height(n: Vector3, seed: number, craters: {{normal: Vector3, width: number, depth: number}}): number
    local sx = (seed % 433) / 27
    local sy = (math.floor(seed / 433) % 419) / 23
    local sz = (math.floor(seed / 181427) % 257) / 19
    local continental = math.noise(n.X * 2.15 + sx, n.Y * 2.15 + sy, n.Z * 2.15 + sz)
    local islands = math.noise(n.X * 4.8 + sz, n.Y * 4.8 + sx, n.Z * 4.8 + sy)
    local ridge = 1 - math.abs(math.noise(n.X * 8.5 + sy, n.Y * 8.5 + sz, n.Z * 8.5 + sx) * 2)
    local height = continental * 11 + islands * 3.9 - 0.30
    height += math.max(0, continental) * ridge ^ 3 * 8
    for _, crater in craters do
        local d = (1 - n:Dot(crater.normal)) / crater.width
        if d < 1.18 then
            height -= crater.depth * (math.max(0, 1 - d) ^ 1.8)
            height += crater.depth * 0.29 * math.max(0, 1 - math.abs(d - 0.82) / 0.36)
        end
    end
    return math.max(-5, height)
end

-- Shared by the scene and the initial camera so the signature tree is visible at spawn.
function Geometry.starterTree(seed: number, craters: {{normal: Vector3, width: number, depth: number}}): (Vector3, number)
    local phase = Random.new(seed):NextNumber(0, 6.28)
    local normal, height = Vector3.yAxis, -math.huge
    for i = 1, 34 do
        local candidate = Geometry.direction(i, 85, phase)
        local elevation = Geometry.height(candidate, seed, craters)
        if elevation > height then normal, height = candidate, elevation end
    end
    return normal, height
end

-- Preserve the historic village coordinates as new eras add their own districts.
function Geometry.settlementSite(seed: number, craters: {{normal: Vector3, width: number, depth: number}}, tree: Vector3): Vector3
    local phase = (seed % 6283) * 0.001
    local village, score = tree, -math.huge
    for i = 1, 296 do
        local n = Geometry.direction(i, 296, phase)
        local h = Geometry.height(n, seed, craters)
        if h > 1.40 and h < 4.5 and tree:Dot(n) < 0.97 then
            local value = -math.abs(tree:Dot(n) - 0.69) - math.abs(h - 2.65) * 0.12
            if value > score then village, score = n, value end
        end
    end
    return village
end

function Geometry.surfaceFrame(position: Vector3, normal: Vector3, yaw: number): CFrame
    local axis = if math.abs(normal.Y) > 0.96 then Vector3.xAxis else Vector3.yAxis
    local right = axis:Cross(normal).Unit
    return CFrame.fromMatrix(position, right, normal, right:Cross(normal)) * CFrame.Angles(0, yaw, 0)
end

function Geometry.slotPosition(slot: number): Vector3
    if slot == 1 then return Vector3.new(0, Config.WorldHeight, 0) end
    local ring = math.floor((slot - 2) / Config.SlotsPerRing) + 1
    local angle = ((slot - 2) % Config.SlotsPerRing) * (2 * math.pi / Config.SlotsPerRing) + ring * 0.23
    return Vector3.new(math.cos(angle) * Config.SlotSpacing * ring, Config.WorldHeight + math.sin(angle * 2) * 28, math.sin(angle) * Config.SlotSpacing * ring)
end

return Geometry
