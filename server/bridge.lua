if not NameIsValid then return end

-- Framework and inventory. Everything that differs between servers is in this file.
Bridge = { ready = false }

local framework, ESX, QB
local columns = {}

local function started(name) return GetResourceState(name) == 'started' end

local function detect()
    local want = Config.Framework
    if (want == 'auto' or want == 'esx') and started('es_extended') then
        ESX = exports['es_extended']:getSharedObject()
        return 'esx'
    end
    if (want == 'auto' or want == 'qbx') and started('qbx_core') then return 'qbx' end
    if (want == 'auto' or want == 'qb') and started('qb-core') then
        QB = exports['qb-core']:GetCoreObject()
        return 'qb'
    end
end

function Bridge.Init()
    local waited = 0
    while not framework do
        framework = detect()
        if not framework then
            Wait(500)
            waited = waited + 1
            if waited == 60 then print('^1[ppshop] No running ESX, QBCore or Qbox framework was found.^7') end
        end
    end
    local rows = MySQL.query.await('SELECT COLUMN_NAME AS name FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?',
        { framework == 'esx' and 'owned_vehicles' or 'player_vehicles' })
    for _, row in ipairs(rows or {}) do columns[row.name] = true end
    Bridge.ready = true
    return framework
end

function Bridge.HasOx() return started('ox_inventory') end

local function player(src)
    if framework == 'esx' then return ESX.GetPlayerFromId(src) end
    if framework == 'qbx' then return exports.qbx_core:GetPlayer(src) end
    return QB.Functions.GetPlayer(src)
end

-- Identifier of the character, or nil while no character is loaded
function Bridge.Character(src)
    local p = player(src)
    if not p then return nil end
    if framework == 'esx' then return p.identifier end
    return p.PlayerData and p.PlayerData.citizenid
end

-- Dead or downed players cannot use the shop
function Bridge.IsDown(src)
    local state = Player(src).state
    if state.isDead or state.dead then return true end
    local p = framework ~= 'esx' and player(src)
    local meta = p and p.PlayerData and p.PlayerData.metadata
    return meta and (meta.isdead or meta.inlaststand) and true or false
end

function Bridge.InGroup(src, groups)
    if framework == 'esx' then
        local p = player(src)
        local group = p and (p.getGroup and p.getGroup() or p.group)
        for _, name in ipairs(groups) do if group == name then return true end end
        return false
    end
    for _, name in ipairs(groups) do if IsPlayerAceAllowed(src, name) then return true end end
    return false
end

function Bridge.GiveMoney(src, amount)
    local p = player(src)
    if not p then return false end
    if framework == 'esx' then
        p.addAccountMoney(Config.MoneyTo == 'cash' and 'money' or 'bank', amount, T('title'))
        return true
    end
    return p.Functions.AddMoney(Config.MoneyTo == 'cash' and 'cash' or 'bank', amount, T('title')) ~= false
end

function Bridge.GiveItem(src, name, count)
    if Bridge.HasOx() then
        if not exports.ox_inventory:Items(name) then return false, T('whyUnknownItem') end
        if not exports.ox_inventory:CanCarryItem(src, name, count) then return false, T('whyNoRoom') end
        return exports.ox_inventory:AddItem(src, name, count) and true or false, T('whyNoRoom')
    end
    local p = player(src)
    if not p then return false, T('whyLeft') end
    if framework == 'esx' then
        if not p.getInventoryItem(name) then return false, T('whyUnknownItem') end
        if p.canCarryItem and not p.canCarryItem(name, count) then return false, T('whyNoRoom') end
        p.addInventoryItem(name, count)
        return true
    end
    return p.Functions.AddItem(name, count) and true or false, T('whyNoRoom')
end

function Bridge.GiveWeapon(src, name, ammo)
    if Bridge.HasOx() then
        name = name:upper()
        if not exports.ox_inventory:Items(name) then return false, T('whyUnknownWeapon') end
        if not exports.ox_inventory:CanCarryItem(src, name, 1) then return false, T('whyNoRoom') end
        return exports.ox_inventory:AddItem(src, name, 1, ammo > 0 and { ammo = ammo } or nil) and true or false, T('whyNoRoom')
    end
    local p = player(src)
    if not p then return false, T('whyLeft') end
    if framework == 'esx' then
        name = name:upper()
        if p.hasWeapon(name) then return false, T('whyHasWeapon') end
        p.addWeapon(name, ammo)
        return true
    end
    local serial = ('%s%06d'):format(string.char(math.random(65, 90), math.random(65, 90)), math.random(0, 999999))
    return p.Functions.AddItem(name:lower(), 1, false, { serie = serial, ammo = ammo, quality = 100 }) and true or false, T('whyNoRoom')
end

local function newPlate(tableName)
    for _ = 1, 20 do
        local plate = Config.PlateFormat:sub(1, 8):gsub('[A1]', function(c)
            return c == 'A' and string.char(math.random(65, 90)) or tostring(math.random(0, 9))
        end)
        if not MySQL.scalar.await(('SELECT 1 FROM `%s` WHERE `plate` = ? LIMIT 1'):format(tableName), { plate }) then return plate end
    end
end

-- The columns of this table differ between servers, so only the existing ones are filled in.
function Bridge.GiveVehicle(src, character, model)
    local esx = framework == 'esx'
    local tableName = esx and 'owned_vehicles' or 'player_vehicles'
    local plate = newPlate(tableName)
    if not plate then return false, T('whyPlate') end

    local hash = joaat(model)
    if hash >= 2147483648 then hash = hash - 4294967296 end
    local garage = Config.Garage[framework]
    local props = json.encode({ model = hash, plate = plate })
    local wanted
    if esx then
        wanted = {
            { 'owner', character }, { 'plate', plate }, { 'vehicle', props },
            { 'type', Config.VehicleTypes[model] or 'car' }, { 'stored', 1 }, { 'parking', garage },
        }
    else
        wanted = {
            { 'license', GetPlayerIdentifierByType(src, 'license') }, { 'citizenid', character }, { 'vehicle', model },
            { 'hash', tostring(hash) }, { 'mods', props }, { 'plate', plate }, { 'state', 1 }, { 'garage', garage },
        }
    end
    wanted[#wanted + 1] = { 'in_garage', 1 }
    wanted[#wanted + 1] = { 'garage_id', garage }

    local names, marks, values = {}, {}, {}
    for _, pair in ipairs(wanted) do
        if columns[pair[1]] and pair[2] ~= nil then
            names[#names + 1] = ('`%s`'):format(pair[1])
            marks[#marks + 1] = '?'
            values[#values + 1] = pair[2]
        end
    end
    local affected = MySQL.update.await(('INSERT INTO `%s` (%s) VALUES (%s)'):format(tableName, table.concat(names, ','), table.concat(marks, ',')), values)
    if affected ~= 1 then return false, T('whyVehicle') end
    return true, plate
end
