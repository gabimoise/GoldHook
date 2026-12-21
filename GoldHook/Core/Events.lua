local _, GH = ...
local Events = GH.Events

local frame = CreateFrame and CreateFrame("Frame") or nil
local eventHandlers = {}
local customCallbacks = {}

if frame then
    frame:SetScript("OnEvent", function(_, event, ...)
        local list = eventHandlers[event]
        if not list then
            return
        end
        for i = 1, #list do
            local entry = list[i]
            if entry then
                entry.fn(entry.owner, event, ...)
            end
        end
    end)
end

function Events:Register(event, fn, owner)
    if not event or type(fn) ~= "function" then
        return
    end
    if not eventHandlers[event] then
        eventHandlers[event] = {}
        if frame then
            pcall(frame.RegisterEvent, frame, event)
        end
    end
    table.insert(eventHandlers[event], { fn = fn, owner = owner })
end

function Events:Unregister(event, fn)
    local list = eventHandlers[event]
    if not list then
        return
    end
    for i = #list, 1, -1 do
        if list[i].fn == fn then
            table.remove(list, i)
        end
    end
    if #list == 0 then
        eventHandlers[event] = nil
        if frame then
            pcall(frame.UnregisterEvent, frame, event)
        end
    end
end

--- Internal pub/sub for cross-module updates (e.g. SESSION_UPDATED, PRICE_UPDATED).
function Events:Subscribe(topic, fn, owner)
    if not topic or type(fn) ~= "function" then
        return
    end
    if not customCallbacks[topic] then
        customCallbacks[topic] = {}
    end
    table.insert(customCallbacks[topic], { fn = fn, owner = owner })
end

function Events:Emit(topic, ...)
    local list = customCallbacks[topic]
    if not list then
        return
    end
    for i = 1, #list do
        local entry = list[i]
        if entry then
            entry.fn(entry.owner, ...)
        end
    end
end

--- Helper for unit testing outside the WoW client.
function Events:DispatchGameEvent(event, ...)
    local list = eventHandlers[event]
    if not list then
        return
    end
    for i = 1, #list do
        local entry = list[i]
        if entry then
            entry.fn(entry.owner, event, ...)
        end
    end
end
