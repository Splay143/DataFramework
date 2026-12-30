# Security

The server validates incoming client requests before they reach your handlers. A route mismatch can also be a deployment error. Investigate the matching incident before changing your policy.

## Modes

Choose a value for `DataSchema.Security.Mode`.

| Mode | Behaviour |
|---|---|
| `Off` | Disables security scoring and enforcement. Request validation still applies. |
| `LogOnly` (default) | Logs what would happen (code 701) and does nothing. |
| `Enforce` | Kicks and bans. |

Run `LogOnly` first and check your logs for false positives before switching to `Enforce`.

## What counts as tampering

| Reason | What happened | Action in `Enforce` |
|---|---|---|
| Honeypot | A call to a trap route you registered | Ban |
| Malformed route or payload | A route name or payload the real client can't send | Ban |
| Extra arguments | More arguments than `Request` or `Send` ever send | Ban |
| Unknown route | A route with no handler | Kick and flag |
| Rate limited | Too many calls (looks like lag or double clicks) | Adds strike points |
| Invalid payload | NaN, infinity or an oversized payload | Adds strike points |

Strike points add up per player and drain over time. Reaching `StrikeThreshold` kicks and flags the player. A player who reaches `BanAfterFlags` flags is banned. Flags are kept in server memory, per server, and aren't saved.

If `InstantActions` is `false`, the first three rows add `InstantFallbackWeight` strike points instead of acting at once. Use this if your own client code calls the remotes directly.

If several different players hit the same unknown route within a short window, it's treated as a typo or version mismatch. It's logged (code 705) and nobody is punished.

## Limits and exemptions

- The place creator and anyone in `ExemptUserIds` are never acted on. The creator exemption works only for places owned by a user, so group-owned places should list their developers in `ExemptUserIds`.
- Studio never bans. A would-be ban becomes a kick.
- A player is acted on once per join.

## Bans

> Bans default to one day. Review potential false positives in `LogOnly` before enabling enforcement.

Bans use Roblox's `Players:BanAsync` and apply to the whole experience. `BanAltAccounts` (on by default) also bans the player's alt accounts. `ApplyDeviceBlock` (off by default) asks Roblox to also block the device; see Roblox's `BanAsync` documentation for what that does.

The player sees the tampering notice and an `Error Code`. The ban's private reason in Creator Hub starts with an incident Id such as `[INC-...]`, so you can match a ban to its log line.

To use your own ban system, call `SetBanHandler` before `Start`.

```lua
dataService:SetBanHandler(function(userId, reason, durationSeconds, incidentId)
    applyBan(userId, reason, durationSeconds, incidentId)
end)
-- Keep the existing Start call below this registration.
```

Implement `applyBan` in your server code and raise an error if the ban fails. If the handler errors, the ban fails (code 704) and the player is kicked instead.

## Honeypots (opt-in)

The framework registers none. A honeypot is a route your own game registers that no real client should ever call.

```lua
dataService:RegisterHoneypot("GiveCoins")
```

Pick names that look like real routes. A route that already has a handler can't be a honeypot, and registering a handler on a honeypot route fails.

## Reporting your own detections

For cheating only your game can see, such as using an item the player doesn't own.

```lua
dataService:ReportViolation(player, "UsedUnownedItem", "High", "BlueHat")
```

| Severity | Effect |
|---|---|
| `Low` / `Medium` / `High` | Adds strike points (`SeverityWeights`) |
| `Critical` | Acts at once, like a honeypot |

An invalid `kind` or `severity` is a programming error and fails in every mode.

## Security settings

| Setting | Default | Meaning |
|---|---|---|
| `Mode` | `"LogOnly"` | `Off`, `LogOnly` or `Enforce`. |
| `BanAfterFlags` | `3` | Flags before a ban. |
| `BanDurationSeconds` | `86400` | Ban length in seconds. `-1` is permanent. |
| `BanAltAccounts` | `true` | Also ban alt accounts. |
| `ApplyDeviceBlock` | `false` | Pass Roblox's device block option to `BanAsync`. |
| `ExemptUserIds` | `{}` | Users who are never acted on. |
| `MassTriggerPlayers` / `MassTriggerWindowSeconds` | `3` / `60` | The unknown-route typo guard. |
| `InstantActions` | `true` | `false` turns instant reasons into strike points. |
| `Weights` | 2 / 2 / 25 | Points for `RateLimited`, `SnapshotRateLimited`, `InvalidPayload`. |
| `SeverityWeights` | 5 / 25 / 50 | Points for `Low`, `Medium`, `High`. |
| `StrikeThreshold` / `StrikeDecayPerSecond` | `100` / `0.5` | When strikes act, and how fast they drain. |
