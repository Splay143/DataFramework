# First player profile

Build a currency section that loads a player's balance into leaderstats and saves the server's value. Start with the [installed example](installation.md) and leave Studio's mock adapter enabled.

## 1. Create a handler

Create a ModuleScript named `CurrencyHandler` in `ServerScriptService/DataFramework/Handlers`. This example loads a coin balance into leaderstats and reads it back when the framework saves.

```lua
--!strict

local ServerScriptService = game:GetService("ServerScriptService")
local BaseUtil = require(ServerScriptService.DataFramework.Utils.BaseUtil)
local DataSchema = require(ServerScriptService.DataFramework.Config.DataSchema)

export type CurrencyData = {
    Coins: number,
}

local CurrencyHandler = {}

function CurrencyHandler.Default(): CurrencyData
    return {
        Coins = 0,
    }
end

function CurrencyHandler.Sanitize(raw: unknown): CurrencyData
    local data = BaseUtil.AsTable(raw)

    return {
        Coins = BaseUtil.SanitizeInt(data.Coins, 0, 0, 1_000_000_000),
    }
end

function CurrencyHandler.Load(player: Player, ctx: BaseUtil.Context, value: CurrencyData)
    ctx.LeaderstatsAdapter:ShowInLeaderStats("Coins", value.Coins)
end

function CurrencyHandler.Save(player: Player, ctx: BaseUtil.Context): CurrencyData
    return {
        Coins = ctx.LeaderstatsAdapter:Get("Coins") or 0,
    }
end

local handler: BaseUtil.PrivateHandler<CurrencyData> = {
    Namespace = "Currency",
    Schema = DataSchema.Schemas.Player,
    Default = CurrencyHandler.Default,
    Sanitize = CurrencyHandler.Sanitize,
    Load = CurrencyHandler.Load,
    Save = CurrencyHandler.Save,
}

return handler
```

The first load can pass `nil` to `Sanitize`. Keep the default balance and the fallback in `SanitizeInt` consistent.

## 2. Register handlers and start the service

In `DataInit.server.luau`, remove the `ExampleHandler` import and replace its registration with the following lines just after `local dataService = DataService.new()`. Keep the existing `DataService.new()`, adapter setup and final `Start(...)` call.

```lua
local CurrencyHandler = require(DataFramework.Handlers.CurrencyHandler)
dataService:RegisterHandler(CurrencyHandler)
```

Every handler needs a unique namespace, including handlers that use different stores.

## 3. Read player data and request a save

Connect this listener before startup. It also runs for players who have already loaded.

```lua
dataService:OnPlayerLoaded(function(player)
    local currency = dataService:Get(player, CurrencyHandler)
    if currency then
        print(currency.Coins)
    end
end)
```

After changing the server-side balance, call `dataService:RequestSave(player)` to queue a save. The handler's `Save` function reads the current balance from leaderstats. Changing only the table returned by `Get` would leave that balance unchanged. A queued request does not confirm a successful write.

## Check the result

Start Play. Output should print the initial balance, and the player list should show **Coins**. The mock adapter resets when Studio stops. To verify persistence across sessions, use the [isolated test workflow](testing.md).

For an explicit schema default, add `Currency` to `PlayerSchema.SectionKeys` and `Currency = { Coins = 0 }` to `DEFAULT_DATA`. Keep any declared player type in sync. Handlers still have to accept missing values.

See [sessions and saves](sessions.md) for the save lifecycle and [replication](replication.md) to build a private UI.
