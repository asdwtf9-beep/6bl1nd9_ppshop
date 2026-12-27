Config = {}

-- Language of the shop in the game: 'en' or 'hu'
-- The texts are in the locales folder. To add a language, copy en.lua and translate it.
Config.Locale = 'en'

-- The Discord log is set in config_server.lua.

-- ==================== Look ====================

Config.ServerName = '6BL1ND9'  -- server name, next to the logo
Config.ServerSub = 'Roleplay'  -- smaller text under the server name
Config.Title = ''              -- shop name in the key bindings and bank statements. If empty, the language file decides.
Config.ShowTitle = false       -- true: the shop name is also shown in the sidebar, under the server name
Config.Logo = 'logo.svg'       -- your own logo: put the image in html/img and write its file name here ('logo.png'), or use a web address
                               -- PNG, WebP or SVG with a transparent background looks best. Empty ('') means no logo.

Config.PointName = 'PP'        -- short name of the points
Config.Coin = 'PP'             -- text on the coin, up to 3 letters
Config.Currency = ''           -- sign of the in-game money, such as '$' or 'Ft'. If empty, the language file decides.

Config.Window = {
    scale = 0.84,              -- window size from 0.5 to 1, 1 = almost full screen
    radius = 28,               -- rounding of the corners, 0 = square
    dim = 0.0,                 -- darkening of the game behind the window: 0 = none, 1 = black
}

Config.Font = ''               -- name of another font, such as 'Arial'. If empty, the shop's own font is used.

Config.Colors = {
    -- shared
    accent = '#ffc21f',            -- highlight: buttons, coin, products in the cart
    accentText = '#10232e',        -- text on the highlight colour
    danger = '#b3261e',            -- errors, missing points
    success = '#1f8a4c',           -- the "Paid" stamp

    -- left side: the sidebar. For a single colour, set top, bottom and glow to the same value.
    sidebar = {
        top = '#17303d',           -- background at the top
        bottom = '#0d1c24',        -- background at the bottom
        glow = '#2b5063',          -- light behind the logo
        checkout = '#0a171e',      -- background of the checkout
        text = '#ffffff',          -- text
        muted = '#b9cad2',         -- faint text
        receipt = '#fbfdfd',       -- paper of the receipt
        receiptText = '#10232e',   -- text on the receipt
        receiptMuted = '#4b5f6a',  -- faint text on the receipt
        receiptLine = '#aebfc7',   -- dashed line on the receipt
        receiptImage = '#dbe4e8',  -- background of images and buttons on the receipt
    },

    -- right side: the shelves
    shelves = {
        background = '#dbe4e8',    -- background of the shelves
        tag = '#f6f9fa',           -- price tags, search box, input fields
        edge = '#aebfc7',          -- edge of the shelf
        text = '#10232e',          -- text
        muted = '#4b5f6a',         -- faint text
        balance = '#17303d',       -- background of the balance
        balanceText = '#ffffff',   -- text of the balance
    },
}

-- Departments are shown in this order. enabled = false: it disappears and nothing can be bought from it.
-- The names come from the language file. To use your own, add label = '...' (department) and single = '...' (one piece).
Config.Categories = {
    { kind = 'vehicle', enabled = true },
    { kind = 'weapon', enabled = true },
    { kind = 'money', enabled = true },
    { kind = 'item', enabled = true },
}
Config.PerCategory = 6         -- products shown per department on the All page (a multiple of 3)
Config.ShowSearch = true       -- show the search box
Config.ShowHistory = true      -- show the My purchases tab
Config.HistoryRows = 50        -- number of past purchases shown
Config.DateFormat = ''         -- such as '%Y-%m-%d %H:%i'. If empty, the language file decides.

Config.Images = {
    money = 'money.svg',       -- image of the money in html/img, or a web address
    vehicleUrl = 'https://docs.fivem.net/vehicles/{code}.webp', -- used when html/img has no image of the vehicle. If empty, nothing is downloaded.
    inventory = true,          -- use the images of ox_inventory when it is running
}

-- ==================== Behaviour ====================

Config.Command = 'ppshop'      -- opens the shop
Config.Key = ''                -- default key, such as 'F7'. If empty there is only the command, and players can bind a key in the GTA settings

-- 'auto', 'esx', 'qb' or 'qbx'
Config.Framework = 'auto'

-- 'license': all characters of a player share one balance
-- 'character': every character has its own balance. Do not change this once the shop is in use!
Config.PointsBy = 'license'

-- These groups can manage the products. Rights can also be given without a group, in server.cfg:
--   add_ace group.admin ppshop.admin allow
--   add_ace group.admin ppshop.points allow
Config.ProductGroups = { 'owner', 'superadmin', 'admin', 'god' }
-- These groups can give and take points (/addpp, /removepp)
Config.PointGroups = { 'owner', 'superadmin', 'admin', 'god' }

Config.AddCommand = 'addpp'        -- /addpp ID amount
Config.RemoveCommand = 'removepp'  -- /removepp ID amount

Config.MoneyTo = 'bank'        -- 'bank' or 'cash'

-- How many of one product can be bought at once, and how many different products fit in the cart
Config.Limits = { vehicle = 1, weapon = 3, money = 10, item = 20, lines = 8 }

Config.PlateFormat = 'AAA 111' -- A = letter, 1 = number, up to 8 characters
-- Garage the vehicle is put in. Only matters if the garage script stores vehicles by garage name.
Config.Garage = { esx = 'SanAndreasAvenue', qb = 'pillboxgarage', qbx = 'pillboxgarage' }
-- ESX: set the type of anything that is not a car or a motorcycle
Config.VehicleTypes = {
    -- ['dinghy'] = 'boat',
    -- ['frogger'] = 'aircraft',
}

Config.MaxPrice = 100000000    -- highest price, and the most points that can be given at once
Config.MaxPoints = 2000000000  -- highest balance
Config.Cooldown = 150          -- milliseconds that must pass between two requests of the same kind

-- Starting products. Only added on the first start, after that edit them in the shop under Manage products.
-- amount: quantity of an item, ammo of a weapon, sum of money
-- Without a name, the name in the language file is used, so it follows Config.Locale.
Config.StartProducts = {
    { kind = 'vehicle', name = 'Comet S2', sub = 'Pfister', code = 'comet6', price = 3200 },
    { kind = 'vehicle', name = 'Calico GTF', sub = 'Karin', code = 'calico', price = 1900, sale = 1500 },
    { kind = 'vehicle', name = 'Itali RSX', sub = 'Grotti', code = 'italirsx', price = 5000 },
    { kind = 'vehicle', name = 'Jester RR', sub = 'Dinka', code = 'jester4', price = 2800 },
    { kind = 'vehicle', name = 'Shotaro', sub = 'Nagasaki', code = 'shotaro', price = 3600 },
    { kind = 'vehicle', name = 'Bati 801', sub = 'Pegassi', code = 'bati', price = 1200 },
    { kind = 'vehicle', name = 'ZR350', sub = 'Annis', code = 'zr350', price = 2100 },
    { kind = 'vehicle', name = 'Vectre', sub = 'Emperor', code = 'vectre', price = 2400 },
    { kind = 'vehicle', name = 'Cypher', sub = 'Übermacht', code = 'cypher', price = 2600 },
    { kind = 'vehicle', name = 'Krieger', sub = 'Benefactor', code = 'krieger', price = 6500 },
    { kind = 'vehicle', name = 'Turismo Omaggio', sub = 'Grotti', code = 'turismo3', price = 5800 },
    { kind = 'vehicle', name = '10F', sub = 'Obey', code = 'tenf', price = 4400 },

    { kind = 'weapon', code = 'WEAPON_PISTOL_MK2', amount = 24, price = 900 },
    { kind = 'weapon', code = 'WEAPON_REVOLVER', amount = 12, price = 1300 },
    { kind = 'weapon', code = 'WEAPON_SMG', amount = 60, price = 1600 },
    { kind = 'weapon', code = 'WEAPON_PUMPSHOTGUN', amount = 16, price = 1900 },
    { kind = 'weapon', code = 'WEAPON_CARBINERIFLE_MK2', amount = 60, price = 2600 },
    { kind = 'weapon', code = 'WEAPON_KNIFE', amount = 0, price = 200 },
    { kind = 'weapon', code = 'WEAPON_BAT', amount = 0, price = 150 },

    { kind = 'money', amount = 250000, price = 220 },
    { kind = 'money', amount = 500000, price = 420 },
    { kind = 'money', amount = 1000000, price = 800 },
    { kind = 'money', amount = 2500000, price = 1900 },
    { kind = 'money', amount = 5000000, price = 3600 },
    { kind = 'money', amount = 10000000, price = 6800 },

    { kind = 'item', code = 'parachute', price = 120 },
    { kind = 'item', code = 'armour', price = 300 },
    { kind = 'item', code = 'radio', price = 150 },
    { kind = 'item', code = 'lockpick', amount = 5, price = 200 },
    { kind = 'item', code = 'bandage', amount = 10, price = 100 },
    { kind = 'item', code = 'phone', price = 90 },
}
