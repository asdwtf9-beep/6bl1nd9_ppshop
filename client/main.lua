if not NameIsValid then return end

local EVENT = '6bl1nd9_ppshop:'
local isOpen, opening = false, false
local waiting, nextId = {}, 0

local function notify(message)
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(message)
    EndTextCommandThefeedPostTicker(false, true)
end

local function request(name, data)
    nextId = nextId + 1
    local id, p = nextId, promise.new()
    waiting[id] = p
    TriggerServerEvent(EVENT .. 'request', id, name, data)
    SetTimeout(15000, function()
        if waiting[id] then
            waiting[id] = nil
            p:resolve({ ok = false, error = T(name == 'buy' and 'errNoReplyBuy' or 'errNoReply') })
        end
    end)
    return Citizen.Await(p)
end

RegisterNetEvent(EVENT .. 'reply', function(id, reply)
    local p = waiting[id]
    waiting[id] = nil
    if p then p:resolve(reply) end
end)

RegisterNetEvent(EVENT .. 'notify', notify)
RegisterNetEvent(EVENT .. 'balance', function(balance)
    if isOpen then SendNUIMessage({ action = 'update', data = { balance = balance } }) end
end)

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

local function open()
    if isOpen or opening then return end
    local ped = PlayerPedId()
    if IsEntityDead(ped) or IsPauseMenuActive() then return end
    opening = true
    -- when typed in the chat, the chat may still hold the cursor for a moment
    local tries = 0
    while IsNuiFocused() and tries < 10 do
        Wait(50)
        tries = tries + 1
    end
    if IsNuiFocused() then
        opening = false
        return
    end
    local data = request('open')
    opening = false
    if not data.ok then return notify(data.error) end
    if IsEntityDead(ped) then return end

    for key, value in pairs(UiConfig()) do data[key] = value end
    isOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'open', data = data })
    CreateThread(function()
        while isOpen do
            if IsEntityDead(PlayerPedId()) then close() end
            Wait(300)
        end
    end)
end

RegisterCommand(Config.Command, function() if isOpen then close() else open() end end, false)
RegisterKeyMapping(Config.Command, T('openHelp', { title = T('title') }), 'keyboard', Config.Key)
TriggerEvent('chat:addSuggestion', '/' .. Config.Command, T('openHelp', { title = T('title') }))

RegisterNUICallback('close', function(_, cb)
    close()
    cb({ ok = true })
end)

for _, name in ipairs({ 'buy', 'history', 'delete', 'publishAll' }) do
    RegisterNUICallback(name, function(data, cb) cb(request(name, data)) end)
end

RegisterNUICallback('save', function(data, cb)
    if data.kind == 'vehicle' and type(data.code) == 'string' then
        local model = joaat((data.code:lower():gsub('%s', '')))
        if not IsModelInCdimage(model) or not IsModelAVehicle(model) then
            return cb({ ok = false, error = T('errNoVehicle') })
        end
    end
    cb(request('save', data))
end)

exports('Open', open)
exports('Close', close)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then close() end
end)
