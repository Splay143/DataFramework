# DataFramework V3

Roblox persistence for private player profiles and shared records. Use one server-side `DataService` to manage player sessions, validate stored data and update individual keys across servers.

**[Documentation](https://splay143.github.io/DataFramework/)** · [Installation](docs/installation.md) · [API reference](docs/data-service.md) · [Upgrade from V2](docs/upgrade.md)

| Store | Use it for | How it saves |
| --- | --- | --- |
| [Private](docs/player-profiles.md) | Currency, inventory and progression | A session owns the profile. Handlers load on join and save during play and on release. |
| [Global](docs/global-records.md) | Shared course records and community goals | Server code creates or updates one named record at a time. |

## Quick start

Run `rojo serve default.project.json` in the project root and connect Studio. The bundled `DataInit` runs the mock tests and registers `ExampleHandler`. In Studio, the default adapter keeps data in memory.

Add this listener in `DataInit` after registration, before the existing `Start` call.

```lua
dataService:OnPlayerLoaded(function(player)
    local section = dataService:Get(player, ExampleHandler)
    if section then
        print(player.Name, section.Points)
    end
end)
```

`Get` returns a copy. Change the server state your handler reads in `Save`, then call `RequestSave` to queue a save.

## License

[MIT](LICENSE) · Splay143
