# Installation

Start with a spare place in Studio. The default setup uses in-memory storage there, so you can run the example without enabling DataStore access.

## Install with Rojo

From a terminal, clone the repository and start Rojo. Use the V3 source checkout if you are testing before the V3 release.

```bash
git clone https://github.com/Splay143/PlayerDataFramework.git DataFramework
cd DataFramework
rojo serve default.project.json
```

Connect the Rojo plugin in Studio. If you already have a Rojo project, merge the three paths below into its mapping. Keep your existing project file and review the sync preview.

## Install from a model

Use a V3 model from [GitHub Releases](https://github.com/Splay143/PlayerDataFramework/releases) once available. Insert it into Studio, then move each child to the service listed below. A V2 model does not contain the global store API.

| Source | Studio destination |
| --- | --- |
| `DataFramework` | `ServerScriptService` |
| `DataFrameworkShared` | `ReplicatedStorage` |
| `DataFrameworkClientInit` | `StarterPlayer/StarterPlayerScripts` |

Keep the server modules in ServerScriptService. The client only needs the shared folder and its own startup script.

## Verify the install

1. Open `ServerScriptService/DataFramework/DataInit`. Check that `USE_LIVE_TEST_STORE` is false.
2. Start Play and open Output. The mock suites should report zero failures through Phase 17.
3. Check that the example creates the **Points** leaderstat. Stop Play before editing the bootstrap.

The bootstrap creates one service. Replace its example registration when you add your own handlers. Starting another service would duplicate lifecycle listeners and remotes.

!!! warning "Before publishing"
    Live servers use real storage by default. Review your store names, handler registrations and [test switches](testing.md) before publishing.

Continue with [a player profile](player-profiles.md) or [a shared course record](global-records.md).
