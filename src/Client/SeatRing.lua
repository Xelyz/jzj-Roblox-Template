-- SeatRing - 沿圆角矩形桌边等距排座位。第 1 个在正下方，其余顺时针。

export type Ring = { center: Vector2, halfWidth: number, halfHeight: number, radius: number }

-- 返回每个座位的中心，和相邻座位沿桌边的距离
return function(ring: Ring, count: number): ({ Vector2 }, number)
    local points = { ring.center + Vector2.new(0, ring.halfHeight) }
    for _, corner in { { -1, 1, 90 }, { -1, -1, 180 }, { 1, -1, 270 }, { 1, 1, 0 } } do
        for degrees = 0, 90, 2 do
            local angle = math.rad(corner[3] + degrees)
            table.insert(points, ring.center + Vector2.new(
                corner[1] * (ring.halfWidth - ring.radius) + ring.radius * math.cos(angle),
                corner[2] * (ring.halfHeight - ring.radius) + ring.radius * math.sin(angle)
            ))
        end
    end
    table.insert(points, points[1])
    local lengths = { 0 }
    for index = 2, #points do
        lengths[index] = lengths[index - 1] + (points[index] - points[index - 1]).Magnitude
    end

    local spacing = lengths[#lengths] / count
    local seats, at = {}, 1
    for index = 0, count - 1 do
        local want = spacing * index
        while lengths[at + 1] < want do
            at += 1
        end
        local span = math.max(lengths[at + 1] - lengths[at], 1e-6)
        table.insert(seats, points[at]:Lerp(points[at + 1], (want - lengths[at]) / span))
    end
    return seats, spacing
end
