if not NameIsValid then return end

local EVENT = '6bl1nd9_ppshop:'
local KINDS = { vehicle = true, weapon = true, money = true, item = true }
local MAX_POINTS = math.min(Config.MaxPoints, 2000000000)
local MAX_PRICE = math.min(Config.MaxPrice, 1000000000)
local enabled = {}    -- departments that are switched on
for _, c in ipairs(Config.Categories) do enabled[c.kind] = c.enabled ~= false end

local ready = false
local products = {}   -- by id
local busy = {}       -- balances with a purchase in progress
local lastRequest = {}

-- ---------- helpers ----------

local function integer(value, min, max)
    if type(value) ~= 'number' or value ~= value or value % 1 ~= 0 or value < min or value > max then return nil end
    return math.tointeger(value)
end

-- Cuts at a whole character: half of an accented letter would make the database reject the text
local function cut(s, max)
    if #s <= max then return s end
    while max > 0 and (s:byte(max + 1) & 0xC0) == 0x80 do max = max - 1 end
    return s:sub(1, max)
end

local function points(n) return ('%s %s'):format(FormatNumber(n), Config.PointName) end
local function priceOf(p) return p.sale or p.price end
local function nameOf(p)
    if p.name ~= '' then return p.name end
    return p.kind == 'money' and FormatMoney(p.amount) or Locale.products[p.code] or p.code
end

local function accountOf(src)
    if Config.PointsBy == 'character' then return Bridge.Character(src) end
    return GetPlayerIdentifierByType(src, 'license')
end

local function mayEdit(src) return IsPlayerAceAllowed(src, 'ppshop.admin') or Bridge.InGroup(src, Config.ProductGroups) end
local function mayGive(src) return IsPlayerAceAllowed(src, 'ppshop.points') or Bridge.InGroup(src, Config.PointGroups) end

local function log(title, text)
    print(('[ppshop] %s: %s'):format(title, text:gsub('\n', ', ')))
    local url = ServerConfig.Webhook
    if url == '' then return end
    PerformHttpRequest(url, function(status)
        if status ~= 200 and status ~= 204 then print(('^3[ppshop] The Discord log could not be sent (HTTP %s).^7'):format(status)) end
    end, 'POST', json.encode({
        username = ServerConfig.LogName,
        allowed_mentions = { parse = {} },
        embeds = { { title = title, description = text, color = ServerConfig.LogColor, timestamp = os.date('!%Y-%m-%dT%H:%M:%SZ') } },
    }), { ['Content-Type'] = 'application/json' })
end

local function who(src)
    if src == 0 then return 'server console' end
    return ('%s (ID %d)'):format(GetPlayerName(src) or '?', src)
end

-- ---------- balance ----------

local function getPoints(account)
    return tonumber(MySQL.scalar.await('SELECT `points` FROM `ppshop_points` WHERE `account` = ?', { account })) or 0
end

local function history(account, change, reason)
    MySQL.insert('INSERT INTO `ppshop_points_log` (`account`, `change`, `reason`) VALUES (?, ?, ?)', { account, change, cut(tostring(reason or ''), 150) })
end

local function addPoints(account, amount, reason)
    MySQL.query.await('INSERT IGNORE INTO `ppshop_points` (`account`, `points`) VALUES (?, 0)', { account })
    local changed = MySQL.update.await('UPDATE `ppshop_points` SET `points` = `points` + ? WHERE `account` = ? AND `points` <= ?', { amount, account, MAX_POINTS - amount })
    if changed ~= 1 then return false end
    history(account, amount, reason)
    return true
end

-- A single conditional UPDATE: two purchases at the same moment cannot push the balance below zero
local function takePoints(account, amount, reason)
    local changed = MySQL.update.await('UPDATE `ppshop_points` SET `points` = `points` - ? WHERE `account` = ? AND `points` >= ?', { amount, account, amount })
    if changed ~= 1 then return false end
    history(account, -amount, reason)
    return true
end

local function pushBalance(src, account)
    TriggerClientEvent(EVENT .. 'balance', src, getPoints(account))
end

-- ---------- database ----------

local function loadProducts()
    local rows = MySQL.query.await('SELECT * FROM `ppshop_products`')
    local fresh = {}
    for _, r in ipairs(rows or {}) do
        fresh[r.id] = {
            id = r.id, kind = r.kind, name = r.name, sub = r.sub, code = r.code, amount = r.amount,
            price = r.price, sale = r.sale, image = r.image, hidden = r.hidden == 1 or r.hidden == true,
        }
    end
    products = fresh
end

local INSERT = 'INSERT INTO `ppshop_products` (`kind`, `name`, `sub`, `code`, `amount`, `price`, `sale`, `image`, `hidden`) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)'

CreateThread(function()
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `ppshop_points` (
        `account` VARCHAR(100) NOT NULL PRIMARY KEY,
        `points` INT UNSIGNED NOT NULL DEFAULT 0
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `ppshop_points_log` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `account` VARCHAR(100) NOT NULL,
        `change` INT NOT NULL,
        `reason` VARCHAR(160) NOT NULL DEFAULT '',
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        INDEX (`account`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `ppshop_products` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `kind` VARCHAR(10) NOT NULL,
        `name` VARCHAR(80) NOT NULL DEFAULT '',
        `sub` VARCHAR(80) NOT NULL DEFAULT '',
        `code` VARCHAR(60) NOT NULL DEFAULT '',
        `amount` INT UNSIGNED NOT NULL DEFAULT 1,
        `price` INT UNSIGNED NOT NULL,
        `sale` INT UNSIGNED NULL,
        `image` VARCHAR(200) NOT NULL DEFAULT '',
        `hidden` TINYINT(1) NOT NULL DEFAULT 0
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])
    MySQL.query.await([[CREATE TABLE IF NOT EXISTS `ppshop_orders` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
        `account` VARCHAR(100) NOT NULL,
        `character_id` VARCHAR(100) NOT NULL,
        `total` INT UNSIGNED NOT NULL,
        `refunded` INT UNSIGNED NOT NULL DEFAULT 0,
        `status` VARCHAR(10) NOT NULL DEFAULT 'pending',
        `text` VARCHAR(500) NOT NULL DEFAULT '',
        `note` VARCHAR(500) NOT NULL DEFAULT '',
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        INDEX (`account`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4]])

    -- The setup row marks the first start, so products that were deleted later do not come back
    if not MySQL.scalar.await("SELECT 1 FROM `ppshop_points_log` WHERE `account` = 'setup' LIMIT 1") then
        for _, p in ipairs(Config.StartProducts) do
            MySQL.insert.await(INSERT, { p.kind, p.name or '', p.sub or '', p.code or '', p.amount or 1, p.price, p.sale, p.image or '', 0 })
        end
        MySQL.insert.await("INSERT INTO `ppshop_points_log` (`account`, `change`, `reason`) VALUES ('setup', 0, 'Starting products added')")
    end
    loadProducts()

    local stuck = MySQL.scalar.await("SELECT COUNT(*) FROM `ppshop_orders` WHERE `status` = 'pending'") or 0
    if stuck > 0 then print(('^3[ppshop] %d purchase(s) were interrupted (ppshop_orders, status = pending). Check whether they were delivered.^7'):format(stuck)) end

    local framework = Bridge.Init()
    ready = true
    print(('^2[ppshop] Ready. Framework: %s, inventory: %s.^7'):format(framework, Bridge.HasOx() and 'ox_inventory' or 'built-in'))
end)

-- ---------- requests ----------

local function state(src)
    local admin = mayEdit(src)
    local list = {}
    for _, p in pairs(products) do
        if admin or (not p.hidden and enabled[p.kind]) then list[#list + 1] = p end
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    return { ok = true, products = list, balance = getPoints(accountOf(src)), admin = admin }
end

local function fail(message) return { ok = false, error = message } end

local function text(value, max)
    if value == nil then return '' end
    if type(value) ~= 'string' or #value > max * 2 or value:find('%c') then return nil end
    return value:match('^%s*(.-)%s*$')
end

local function readProduct(d)
    if type(d) ~= 'table' or not KINDS[d.kind] then return nil, T('errType') end
    local p = { kind = d.kind, hidden = d.hidden == true }
    p.name, p.sub, p.code, p.image = text(d.name, 40), text(d.sub, 40), text(d.code, 30), text(d.image, 100)
    if not (p.name and p.sub and p.code and p.image) then return nil, T('errText') end

    if p.kind == 'money' then p.code = ''
    else
        if not p.code:match('^[%w_%-]+$') then return nil, T('errCode') end
        if p.kind == 'weapon' then
            p.code = p.code:upper()
            if not p.code:find('^WEAPON_') then return nil, T('errWeaponCode') end
        elseif p.kind == 'vehicle' then p.code = p.code:lower() end
        if p.name == '' and not Locale.products[p.code] then return nil, T('errName') end
    end
    p.amount = p.kind == 'vehicle' and 1 or integer(d.amount, p.kind == 'weapon' and 0 or 1, p.kind == 'money' and 1000000000 or 10000)
    if not p.amount then return nil, T('errAmount') end
    p.price = integer(d.price, 1, MAX_PRICE)
    if not p.price then return nil, T('errPrice', { max = FormatNumber(MAX_PRICE) }) end
    if d.sale ~= nil then
        p.sale = integer(d.sale, 1, p.price - 1)
        if not p.sale then return nil, T('errSale') end
    end
    return p
end

local function deliver(src, character, p, qty)
    if p.kind == 'money' then
        if Bridge.GiveMoney(src, p.amount * qty) then return qty, T(Config.MoneyTo == 'cash' and 'gotCash' or 'gotBank') end
        return 0, T('whyMoney')
    elseif p.kind == 'item' then
        local ok, why = Bridge.GiveItem(src, p.code, p.amount * qty)
        if ok then return qty, T('gotItem') end
        return 0, why
    end
    -- vehicles and weapons are given one by one, so only the undelivered ones are refunded
    local done, plates, why = 0, {}, nil
    for _ = 1, qty do
        local success, ok, info = pcall(function()
            if p.kind == 'vehicle' then return Bridge.GiveVehicle(src, character, p.code) end
            return Bridge.GiveWeapon(src, p.code, p.amount)
        end)
        if not success then
            print(('^1[ppshop] delivering %s: %s^7'):format(p.code, ok))
            ok, info = false, T('whyError')
        end
        if not ok then why = info break end
        done = done + 1
        plates[done] = info
    end
    if done < qty then return done, why end
    if p.kind == 'vehicle' then return done, T('gotVehicle', { plate = table.concat(plates, ', ') }) end
    return done, T('gotItem')
end

local function readCart(src, d)
    if type(d) ~= 'table' or type(d.lines) ~= 'table' then return nil, T('errCart') end
    local count = #d.lines
    if count < 1 or count > Config.Limits.lines then return nil, T('errCart') end
    local lines, seen, total, admin = {}, {}, 0, mayEdit(src)
    for i = 1, count do
        local line = d.lines[i]
        local p = type(line) == 'table' and products[line.id]
        if not p or seen[p.id] or not enabled[p.kind] or (p.hidden and not admin) then return nil, T('errGone') end
        local qty = integer(line.qty, 1, Config.Limits[p.kind] or 1)
        if not qty then return nil, T('errQuantity') end
        seen[p.id] = true
        lines[i] = { product = p, qty = qty }
        total = total + priceOf(p) * qty
    end
    if total ~= d.total then return nil, T('errPriceChanged') end
    return lines, total
end

local function purchase(src, account, character, lines, total)
    local names = {}
    for i, line in ipairs(lines) do names[i] = line.qty > 1 and T('quantity', { name = nameOf(line.product), n = line.qty }) or nameOf(line.product) end
    local summary = table.concat(names, '; ')

    if getPoints(account) < total then return nil, T('errNoPoints', { unit = Config.PointName }) end

    -- The order is saved before charging, so a crash still leaves a trace
    local order = MySQL.insert.await('INSERT INTO `ppshop_orders` (`account`, `character_id`, `total`, `text`) VALUES (?, ?, ?, ?)', { account, character, total, cut(summary, 480) })
    if not order then return nil, T('errDatabase') end
    if not takePoints(account, total, ('Purchase #%d'):format(order)) then
        MySQL.update.await('DELETE FROM `ppshop_orders` WHERE `id` = ?', { order })
        return nil, T('errNoPoints', { unit = Config.PointName })
    end

    local result, notes, refund = {}, {}, 0
    for i, line in ipairs(lines) do
        local p = line.product
        local success, done, note = pcall(deliver, src, character, p, line.qty)
        if not success then
            print(('^1[ppshop] #%d, delivering %s: %s^7'):format(order, nameOf(p), done))
            done, note = 0, T('whyError')
        end
        if done < line.qty then
            local back = priceOf(p) * (line.qty - done)
            refund = refund + back
            note = T(done > 0 and 'refundPart' or 'refundNote', { done = done, reason = note or T('whyError'), points = points(back) })
            notes[#notes + 1] = ('%s: %s'):format(nameOf(p), note)
        elseif p.kind == 'vehicle' then notes[#notes + 1] = ('%s: %s'):format(nameOf(p), note) end
        result[i] = { id = p.id, qty = line.qty, ok = done == line.qty, note = note }
    end

    if refund > 0 and not addPoints(account, refund, ('Refund #%d'):format(order)) then
        log('REFUND FAILED', ('Order #%d\n%s\nMust be added by hand: %s'):format(order, account, points(refund)))
    end
    local status = refund == 0 and 'done' or refund == total and 'refunded' or 'partial'
    MySQL.update.await('UPDATE `ppshop_orders` SET `status` = ?, `refunded` = ?, `note` = ? WHERE `id` = ?', { status, refund, cut(table.concat(notes, '; '), 480), order })
    log(('Purchase #%d'):format(order), ('%s\n%s\n%s%s'):format(who(src), summary, points(total), refund > 0 and (', refunded: ' .. points(refund)) or ''))
    return result
end

local requests = {}

function requests.open(src)
    if Bridge.IsDown(src) then return fail(T('errDown')) end
    local reply = state(src)
    reply.ox = Bridge.HasOx()
    return reply
end

function requests.history(src)
    if not Config.ShowHistory then return { ok = true, rows = {} } end
    local rows = MySQL.query.await(("SELECT `text`, `note`, `status`, `total`, DATE_FORMAT(`created_at`, ?) AS `date` FROM `ppshop_orders` WHERE `account` = ? ORDER BY `id` DESC LIMIT %d"):format(math.floor(Config.HistoryRows)), { Locale.dateFormat, accountOf(src) })
    return { ok = true, rows = rows or {} }
end

function requests.buy(src, d)
    local account, character = accountOf(src), Bridge.Character(src)
    if Bridge.IsDown(src) then return fail(T('errDown')) end
    if busy[account] then return fail(T('errBusy')) end
    busy[account] = true
    local success, reply = pcall(function()
        local lines, total = readCart(src, d)
        local result, why
        if lines then result, why = purchase(src, account, character, lines, total) else why = total end
        local r = state(src)
        r.ok, r.error, r.lines = result ~= nil, why, result
        return r
    end)
    busy[account] = nil
    if success then return reply end
    print('^1[ppshop] Purchase error: ' .. tostring(reply) .. '^7')
    return fail(T('errPurchase'))
end

function requests.save(src, d)
    if not mayEdit(src) then return fail(T('errNoRight')) end
    local p, why = readProduct(d)
    if not p then return fail(why) end
    if type(d.id) == 'number' and d.id ~= 0 then
        if not products[d.id] then return fail(T('errDeleted')) end
        MySQL.update.await('UPDATE `ppshop_products` SET `kind` = ?, `name` = ?, `sub` = ?, `code` = ?, `amount` = ?, `price` = ?, `sale` = ?, `image` = ?, `hidden` = ? WHERE `id` = ?',
            { p.kind, p.name, p.sub, p.code, p.amount, p.price, p.sale, p.image, p.hidden and 1 or 0, d.id })
    else
        MySQL.insert.await(INSERT, { p.kind, p.name, p.sub, p.code, p.amount, p.price, p.sale, p.image, p.hidden and 1 or 0 })
    end
    loadProducts()
    log('Product saved', ('%s\n%s, %s'):format(who(src), nameOf(p), points(priceOf(p))))
    return state(src)
end

function requests.delete(src, d)
    if not mayEdit(src) then return fail(T('errNoRight')) end
    local p = type(d) == 'table' and products[d.id]
    if not p then return fail(T('errDeleted')) end
    MySQL.update.await('DELETE FROM `ppshop_products` WHERE `id` = ?', { p.id })
    loadProducts()
    log('Product deleted', ('%s\n%s'):format(who(src), nameOf(p)))
    return state(src)
end

function requests.publishAll(src)
    if not mayEdit(src) then return fail(T('errNoRight')) end
    MySQL.update.await('UPDATE `ppshop_products` SET `hidden` = 0')
    loadProducts()
    return state(src)
end

RegisterNetEvent(EVENT .. 'request', function(id, name, data)
    local src = source
    local handler = type(name) == 'string' and requests[name]
    if not handler or type(id) ~= 'number' then return end
    local function answer(reply) TriggerClientEvent(EVENT .. 'reply', src, id, reply) end

    local now = GetGameTimer()
    local last = lastRequest[src] or {}
    lastRequest[src] = last
    if last[name] and now - last[name] < Config.Cooldown then return answer(fail(T('errTooFast'))) end
    last[name] = now
    if not ready then return answer(fail(T('errStarting'))) end
    if not Bridge.Character(src) or not accountOf(src) then return answer(fail(T('errNoCharacter'))) end

    local success, reply = pcall(handler, src, data)
    if not success then
        print(('^1[ppshop] %s: %s^7'):format(name, reply))
        reply = fail(T('errGeneral'))
    end
    answer(reply)
end)

AddEventHandler('playerDropped', function() lastRequest[source] = nil end)

-- ---------- giving points ----------

local function pointCommand(command, sign)
    RegisterCommand(command, function(src, args)
        local function tell(target, message)
            if target == 0 then print('[ppshop] ' .. message) else TriggerClientEvent(EVENT .. 'notify', target, message) end
        end
        if not ready then return tell(src, T('errStarting')) end
        if src ~= 0 and not mayGive(src) then return tell(src, T('errNoRight')) end
        local target, amount = integer(tonumber(args[1]), 1, 65535), integer(tonumber(args[2]), 1, MAX_PRICE)
        if not target or not amount then return tell(src, T('usage', { command = command })) end
        local account = GetPlayerName(target) and accountOf(target)
        if not account then return tell(src, T('noPlayer', { id = target })) end

        local reason = ('/%s: %s'):format(command, who(src))
        local ok
        if sign > 0 then ok = addPoints(account, amount, reason) else ok = takePoints(account, amount, reason) end
        if not ok then return tell(src, T(sign > 0 and 'tooMuch' or 'notEnough')) end

        pushBalance(target, account)
        tell(src, ('%s: %s%s'):format(who(target), sign > 0 and '+' or '-', points(amount)))
        if target ~= src then tell(target, T(sign > 0 and 'received' or 'taken', { points = points(amount) })) end
        log(sign > 0 and 'Points added' or 'Points removed', ('By: %s\nPlayer: %s\n%s'):format(who(src), who(target), points(amount)))
    end, false)
end
pointCommand(Config.AddCommand, 1)
pointCommand(Config.RemoveCommand, -1)

-- ---------- for other scripts ----------
-- player: player ID, or the identifier of the balance (license:...)

local function resolve(player)
    if type(player) == 'number' then return accountOf(player), player end
    return type(player) == 'string' and player or nil
end

exports('GetPoints', function(player)
    local account = resolve(player)
    return account and getPoints(account) or 0
end)

local function exportChange(change)
    return function(player, amount, reason)
        local account, src = resolve(player)
        amount = integer(amount, 1, MAX_PRICE)
        if not account or not amount then return false end
        local ok = change(account, amount, reason or GetInvokingResource())
        if ok and src then pushBalance(src, account) end
        return ok
    end
end
exports('AddPoints', exportChange(addPoints))
exports('RemovePoints', exportChange(takePoints))
