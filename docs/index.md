---
title: Overview
hide:
  - toc
---

<div class="intro" markdown>
<div class="intro-copy" markdown>

<div class="eyebrow">v3.0.0</div>

# DataFramework

A Luau framework for persistent data in Roblox. Use one API to save player progress, update shared records across servers and control what each client sees.

[Get started →](installation.md){ .md-button .md-button--primary }
[API reference](data-service.md){ .md-button }

</div>
<img class="stack" src="assets/stack.svg" alt="" width="400" height="320">
</div>

## Choose a starting point

<div class="paths" markdown>
<div class="path" markdown>

![Private profile](assets/user.svg){ width="26" height="26" }

[Player profiles](player-profiles.md)

Load a player's coins on join, update leaderstats and save the balance when they leave.

</div>
<div class="path" markdown>

![Shared record](assets/globe.svg){ width="26" height="26" }

[Global records](global-records.md)

Keep a course high score across servers with an atomic update to one shared key.

</div>
</div>

## Read your data

Use the same service instance and handler you registered in `DataInit`.

=== "Player profile"

    ```lua
    dataService:OnPlayerLoaded(function(player)
        local currency = dataService:Get(player, CurrencyHandler)
        if currency then
            print(player.Name, currency.Coins)
        end
    end)
    ```

    The server returns a copy of the loaded section. Read more about [sessions and saves](sessions.md).

=== "Global record"

    ```lua
    local status, course = dataService:GetGlobal(courseHandler, "forest-1")
    if status == "Ok" and course then
        print(course.Best)
    else
        warn("Course unavailable", status)
    end
    ```

    Global reads can yield. Check the [operation status](global-records.md#operation-status) before using the result.

## Moving from V2?

Keep your existing keys and profile versions. The [upgrade guide](upgrade.md) explains how to move your schema and verify an old save before deployment.
