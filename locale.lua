-- Picks the language set in Config.Locale. Anything missing from it falls back to English.
local chosen = Locales[Config.Locale]
if not chosen then
    print(("^3[ppshop] There is no '%s' language in the locales folder, using English.^7"):format(tostring(Config.Locale)))
    Config.Locale, chosen = 'en', Locales.en
end

local function merged(key)
    local out = {}
    for name, value in pairs(Locales.en[key]) do out[name] = value end
    for name, value in pairs(chosen[key] or {}) do out[name] = value end
    return out
end

local function setting(value, key)
    if value and value ~= '' then return value end
    return chosen[key] or Locales.en[key]
end

Locale = {
    texts = merged('texts'),
    products = merged('products'),
    currency = setting(Config.Currency, 'currency'),
    dateFormat = setting(Config.DateFormat, 'dateFormat'),
    moneyFormat = setting(nil, 'moneyFormat'),
    thousands = setting(nil, 'thousands'),
}
if Config.Title and Config.Title ~= '' then Locale.texts.title = Config.Title end

local function fill(text, vars)
    return (text:gsub('{(%w+)}', function(name) return vars[name] ~= nil and tostring(vars[name]) or nil end))
end

-- A missing key returns the key itself, so a typo cannot stop the shop.
function T(key, vars)
    local text = Locale.texts[key] or key
    return vars and fill(text, vars) or text
end

function FormatNumber(n)
    local out = tostring(n):reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^ ', ''):gsub(' ', Locale.thousands)
    return out
end

function FormatMoney(n) return fill(Locale.moneyFormat, { amount = FormatNumber(n), currency = Locale.currency }) end
