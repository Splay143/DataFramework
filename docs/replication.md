# Replication and requests

## Choose what to publish

| Server call | Where the value goes |
| --- | --- |
| `dataService:Replicate(player, "Wins", 10)` | Public leaderstats |
| `dataService:Replicate(player, "Coins", 500, true)` | The player's `PlayerGui/PrivateData` folder |
| `dataService:Replicate(player, "CourseSummary", { Best = 42 })` | The selected player's structured client store |

A private profile controls who owns the stored record. A field placed in leaderstats is visible to other players. Keep secrets in server modules.

## Send a table

After the player loads, publish a new table containing just the fields that player can view. Avoid mutating the table after passing it to the service. The server groups changes and sends deltas after the initial snapshot.

```lua
dataService:Replicate(player, "CourseSummary", { Id = "forest-1", Best = 42 })
```

Call `Replicate` with an empty table to clear that key's display. Clearing the display cannot erase information a client already received. Reading and updating a global record never broadcasts it automatically.

## Handle a request

In the [currency example](player-profiles.md), add this route after `Start`. It reads only the caller's own section and accepts no arguments in the payload.

```lua
dataService:RegisterRequest("ReadBalance", function(player, payload)
    if next(payload) ~= nil then
        return { Success = false, Reason = "UnexpectedFields" }
    end
    local balance = dataService:Get(player, CurrencyHandler)
    if not balance then
        return { Success = false, Reason = "Unavailable" }
    end
    return { Success = true, Data = { Coins = balance.Coins } }
end)
```

This returns the framework's current section snapshot. If your game has unsaved runtime changes, read those from your server-owned gameplay state. See the [client example](client.md#send-a-request).

## Validate changes

The service checks route format, load state, rate limits and payload shape. Your handler still owns field validation, permissions, ownership, gameplay state and the cost of the operation. Never accept a player identity or a new balance as authority from the client. See [security](security/index.md).
