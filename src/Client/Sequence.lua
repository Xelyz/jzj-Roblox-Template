-- Sequence - 按顺序演动画用的小工具。

local RunService = game:GetService("RunService")

local Sequence = {}

-- 按时间表演一段。beats 是 { { 秒数, 函数 } }，start 是第 0 秒的服务端时间，晚到的客户端会跟上进度。
-- 每帧先做到点的 beats，再调 onFrame(现在第几秒)。到 finish 秒或 isAlive 返回 false 才返回
function Sequence.timeline(beats: { { any } }, start: number, finish: number, onFrame: (now: number) -> (), isAlive: () -> boolean)
    table.sort(beats, function(a, b)
        return a[1] < b[1]
    end)
    local nextBeat = 1
    while isAlive() do
        local now = workspace:GetServerTimeNow() - start
        while beats[nextBeat] and now >= beats[nextBeat][1] do
            beats[nextBeat][2]()
            nextBeat += 1
        end
        onFrame(now)
        if now >= finish then
            return
        end
        RunService.PreRender:Wait()
    end
end

-- 同时做几件会让出线程的事，都做完才返回
function Sequence.together(jobs: { () -> () })
    local left = #jobs
    for _, job in jobs do
        task.spawn(function()
            job()
            left -= 1
        end)
    end
    while left > 0 do
        task.wait()
    end
end

-- 返回 push(item)：上一项没演完就排队，按先后一项项交给 show。isAlive 返回 false 后不再继续
function Sequence.queue(show: (item: any) -> (), isAlive: () -> boolean): (item: any) -> ()
    local waiting, playing = {}, false
    return function(item)
        table.insert(waiting, item)
        if playing then
            return
        end
        playing = true
        task.spawn(function()
            while #waiting > 0 and isAlive() do
                show(table.remove(waiting, 1))
            end
            playing = false
        end)
    end
end

return Sequence
