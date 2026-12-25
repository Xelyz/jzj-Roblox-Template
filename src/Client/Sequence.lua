-- Sequence - 按顺序演动画用的两个小工具。

local Sequence = {}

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
