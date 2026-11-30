local _,ns=...
local M={}
ns.EventQueue=M
local function before(left,right)
    if left.at~=right.at then return left.at<right.at end
    if left.priority~=right.priority then return left.priority>right.priority end
    return left.sequence<right.sequence
end
function M.new(startMs)
    local heap,sequence,lastTime={},0,startMs or 0
    local queue={}
    function queue:push(at,priority,kind,payload)
        assert(type(at)=="number" and at==math.floor(at) and at>=lastTime and at<=600000,"invalid event time")
        assert(type(priority)=="number" and priority>=-100 and priority<=100,"invalid event priority")
        assert(type(kind)=="string" and #heap<50000,"invalid event or queue limit")
        sequence=sequence+1
        local event={at=at,priority=priority,kind=kind,payload=payload,sequence=sequence}
        local index=#heap+1
        while index>1 do
            local parent=math.floor(index/2)
            if not before(event,heap[parent]) then break end
            heap[index]=heap[parent];index=parent
        end
        heap[index]=event
        return event
    end
    function queue:peek() return heap[1] end
    function queue:count() return #heap end
    function queue:clear() heap={} end
    function queue:pop()
        local event=heap[1]
        if not event then return nil end
        local tail=table.remove(heap)
        if #heap>0 then
            local index=1
            while index*2<=#heap do
                local child=index*2
                if child<#heap and before(heap[child+1],heap[child]) then child=child+1 end
                if not before(heap[child],tail) then break end
                heap[index]=heap[child];index=child
            end
            heap[index]=tail
        end
        lastTime=event.at
        return event
    end
    return queue
end