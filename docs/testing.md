# Testing

The supplied `DataInit.server.luau` uses these defaults.

| Switch | Default | Effect |
|---|---|---|
| `USE_MOCK_TESTING` | `true` | Runs mock phases 1–17 in Studio. Check Output for each suite's totals. |
| `USE_MOCK_ADAPTER_IN_STUDIO` | `true` | Keeps normal Studio sessions in memory. Turning it off selects real test stores. |
| `USE_LIVE_TEST_STORE` | `false` | When enabled, runs live tests and overrides the mock adapter selection. Keep this off in published servers. |

`Phase 17` demonstrates schema isolation, competing writes, lost acknowledgements, migration failures and selective replication. The default real test store for players is `PlayerData_LiveTest`. Global test stores use the schema's store name with `_LiveTest` appended.

Live DataStore tests should be separate and explicitly enabled. Run them only in a dedicated test experience and with a disposable DataStore name. A throwaway place is not sufficient protection if it points at the same production store or keys as a live game.

## Before enabling live tests

- Verify the experience and DataStore name.
- Keep production keys and test keys separate.
- Test session-lock acquisition, contention, release, and recovery.
- Avoid running multiple destructive test sessions against the same test key.
- Confirm that test cleanup cannot delete or overwrite production records.

## What each suite covers

Mock phases 1–6 exercise data validation, storage, locking, handlers and the save queue. Phases 7–10 exercise the player lifecycle, secondary keys, failed releases and messaging. Phases 11–16 cover replication, requests, signals, logs and security. Phase 17 also checks global-only startup and shutdown with an outstanding write.

The six opt-in production phases use the selected real test adapter. They cover player persistence, multi-player shutdown, contention, release recovery, secondary keys and a global score round trip. Phase 6 uses a fresh `GlobalTest_` key in that test store. Mock tests cannot verify live DataStore budgets, throttling or real cross-server timing.
