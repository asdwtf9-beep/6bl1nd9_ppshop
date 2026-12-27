# 6bl1nd9_ppshop

![PP Shop](docs/cover.jpg)

An in-game shop where players spend premium points (PP) on vehicles, weapons, money and items. It has a cart, purchase history and a built-in product manager for admins.

## Screenshots

**The shop**

![The shop with vehicles, weapons, money and items](docs/shop.jpg)

**The product manager for admins**

![Editing a product in the product manager](docs/product-manager.jpg)

## Requirements

- [oxmysql](https://github.com/overextended/oxmysql)
- One of these frameworks: ESX, QBCore or Qbox (detected automatically)
- Optional: ox_inventory (used automatically when it is running)

## Installation

1. Copy the `6bl1nd9_ppshop` folder into your `resources` folder. **Do not rename it**, the script does not start under another name. If you downloaded it from GitHub as a ZIP, remove `-main` from the end of the folder name.
2. Add it to `server.cfg`, after oxmysql, the framework and the inventory:

   ```cfg
   ensure oxmysql
   ensure es_extended      # or qb-core / qbx_core
   ensure ox_inventory     # if you use it
   ensure 6bl1nd9_ppshop
   ```

3. Set up `config.lua` (see below) **before the first start**, especially `Config.PointsBy` and `Config.StartProducts`.
4. Start the server. The database tables are created automatically, there is no SQL file to import.

The console prints this line when the shop is ready:

```
[ppshop] Ready. Framework: esx, inventory: ox_inventory.
```

## Commands

| Command | Who | What it does |
| --- | --- | --- |
| `/ppshop` | everyone | Opens or closes the shop |
| `/addpp ID amount` | point groups, server console | Gives points to an online player |
| `/removepp ID amount` | point groups, server console | Takes points from an online player |

`ID` is the player's server ID. In the server console, type the commands without the slash. Players can bind a key to the shop under GTA Settings > Key Bindings > FiveM, or you can set a default with `Config.Key`.

## Permissions

`Config.ProductGroups` lists the groups that can manage products, `Config.PointGroups` the groups that can give and take points. Rights can also be given in `server.cfg`:

```cfg
add_ace group.admin ppshop.admin allow    # manage products
add_ace group.admin ppshop.points allow   # give and take points
```

## Managing products

Admins see a **Manage products** tab in the shop. There you can add, edit, hide and delete products, and set sale prices. Changes are saved to the database at once, no restart is needed. A player who already has the shop open sees them after reopening it.

- **Vehicle:** the spawn name, such as `comet6`. It is put in the buyer's garage.
- **Weapon:** the weapon code, such as `WEAPON_SMG`, and the ammo that comes with it.
- **Money:** the sum to be given.
- **Item:** the item code from your inventory, and the quantity.

`Config.StartProducts` is only used on the first start. After that, use the product manager. The item codes in the starting products must exist on your server: a purchase of an unknown item is refunded.

## Settings

| File | Contents |
| --- | --- |
| `config.lua` | Language, look, colours, departments, limits, permissions, garage |
| `config_server.lua` | Discord webhook. Players never receive this file, so keep the webhook here. |
| `locales/en.lua`, `locales/hu.lua` | All texts shown in the game |

**Language:** set `Config.Locale` to `'en'` or `'hu'`. To add a language, copy `locales/en.lua`, rename both the file and `Locales.en` inside it (for example to `de`), translate it and set `Config.Locale = 'de'`.

**Logo:** put your image in `html/img` and set its file name in `Config.Logo`.

**Product images:** put them in `html/img`, named after the product code: `comet6.webp` for vehicles, `WEAPON_SMG.png` or `radio.png` for weapons and items. A custom image can also be set for each product in the product manager.

**Balance:** `Config.PointsBy = 'license'` gives a player one balance for all characters, `'character'` gives each character its own. Do not change it once the shop is in use, because the existing balances would no longer be found.

**Garage:** if bought vehicles do not appear in your garage script, set the garage name in `Config.Garage`. On ESX, set the type of boats and aircraft in `Config.VehicleTypes`. Garage scripts that use their own database tables need a change in `Bridge.GiveVehicle` in `server/bridge.lua`.

Restart the resource after changing any of these files.

## Exports

Server side. `player` is a server ID, or the identifier of a balance (such as `license:...`).

```lua
exports['6bl1nd9_ppshop']:GetPoints(player)                    -- number
exports['6bl1nd9_ppshop']:AddPoints(player, amount, reason)    -- true or false
exports['6bl1nd9_ppshop']:RemovePoints(player, amount, reason) -- true or false
```

Client side:

```lua
exports['6bl1nd9_ppshop']:Open()
exports['6bl1nd9_ppshop']:Close()
```

## Database

The shop stores its data in the MySQL/MariaDB database of your server, through oxmysql. It creates its own tables on the first start:

| Table | Contents |
| --- | --- |
| `ppshop_points` | Balances |
| `ppshop_points_log` | Every change of a balance, with the reason |
| `ppshop_products` | Products |
| `ppshop_orders` | Purchases |

Bought vehicles are saved in the existing vehicle table of the framework: `owned_vehicles` (ESX) or `player_vehicles` (QBCore, Qbox).

If something cannot be delivered, for example because the player has no room for it, its price is refunded automatically. If the server stops in the middle of a purchase, the order stays `pending` and the console warns about it on the next start. Check these orders by hand.

## Troubleshooting

| Problem | Solution |
| --- | --- |
| `This resource was renamed to ...` | Rename the folder back to `6bl1nd9_ppshop`. |
| `No running ESX, QBCore or Qbox framework was found.` | Start the framework before the shop, or set `Config.Framework`. |
| "Load your character first." | The player has not chosen a character yet. |
| "unknown item" or "unknown weapon" | The code does not exist in your inventory. Correct it in the product manager. |
| "There is no such vehicle on the server." | The spawn name is wrong, or the vehicle resource is not running. |
| No Manage products tab | The admin's group is not in `Config.ProductGroups`. |

## Before you sell points

The shop has no real-money payment. Read the current [Cfx.re terms](https://fivem.net/terms) before offering points for real money.

## License

The code is released under the [MIT License](LICENSE). These bundled files are not covered by it:

- Font: Bricolage Grotesque, [SIL Open Font License 1.1](licenses/bricolage-OFL-1.1.txt)
- Weapon and item images (PNG files in `html/img`): from [ox_inventory](https://github.com/overextended/ox_inventory), [GPL-3.0](licenses/ox_inventory-GPL-3.0.txt)
- Vehicle images (WebP files in `html/img`): from the [Cfx.re documentation](https://docs.fivem.net/docs/game-references/vehicle-references/vehicle-models/), they belong to their owners
