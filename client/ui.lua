-- Everything from config.lua and the language file that reaches the screen
function UiConfig()
    local categories = {}
    for i, c in ipairs(Config.Categories) do
        categories[i] = { kind = c.kind, enabled = c.enabled, label = c.label or T(c.kind .. 's'), single = c.single or T(c.kind) }
    end
    return {
        locale = Config.Locale, texts = Locale.texts, names = Locale.products,
        currency = Locale.currency, moneyFormat = Locale.moneyFormat, thousands = Locale.thousands,
        serverName = Config.ServerName, serverSub = Config.ServerSub, title = Config.ShowTitle and T('title') or nil, logo = Config.Logo,
        pointName = Config.PointName, coin = Config.Coin,
        window = Config.Window, colors = Config.Colors, font = Config.Font,
        categories = categories, perCategory = Config.PerCategory,
        showSearch = Config.ShowSearch, showHistory = Config.ShowHistory,
        images = Config.Images, limits = Config.Limits,
    }
end
