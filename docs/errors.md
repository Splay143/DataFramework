# Error codes

Match the number in a player's kick message to the server incident. Search this page by code or name. The [logging preset](logging.md) controls which events reach each output.

| Code | Name | Meaning | Likely cause |
|---|---|---|---|
| 201 | HandlerSanitizeFailure | A handler's `Sanitize` threw or returned nil while loading. | Handler bug. Check that `Sanitize(nil)` returns the default. |
| 202 | HandlerLoadFailure | A handler's `Load` threw while loading. | Handler bug. Check the handler's `Load` and its adapters. |
| 203 | HandlerSaveFailure | A handler's `Save` threw, returned nil, or returned a value that failed `Sanitize`. The previous saved value is kept. | Handler bug. |
| 204 | HandlerUnloadFailure | A handler's `Unload` threw. It never blocks the release. | Handler bug. |
| 301 | RecordTooNew | The stored record was written by a newer version of the game. | A rollback or a rolling update where servers run different versions. |
| 302 | MigrationFailed | A schema migration failed. | Migration code. |
| 303 | RecordInvalid | The stored record failed validation. | Corrupt or hand-edited data. |
| 401 | SessionLocked | Another server held the player's session for too long. | The other server is stuck or shutting down. Usually clears by itself. The lock expires after `StaleLockSeconds`. |
| 402 | LoadFailed | The DataStore failed, or the record could not be migrated. | DataStore outage, or a migration error. Check the server log. |
| 403 | NamespaceUnavailable | A secondary namespace could not be claimed. | DataStore outage, or a corrupt secondary record. |
| 404 | SessionLost | Another server took over the player's session during a save. | The player joined elsewhere while this server still held them. |
| 405 | NamespaceSaveFailed | A secondary namespace did not save. | DataStore problem, or the session was lost. |
| 406 | SaveFailed | A save failed. The autosave tries again. | DataStore problem. |
| 407 | ReleaseFailed | Releasing the session failed. It is retried in the background. | DataStore problem. |
| 408 | ReleaseAbandoned | Gave up releasing the session. The lock expires on its own. | Repeated DataStore failures. **Data loss likely.** |
| 409 | ShutdownIncomplete | Shutdown timed out before every save and release finished. | Check pending player releases and the outstanding global write count. **Data loss likely.** |
| 601 | ReleaseWaitTimeout | A rejoining player's previous release didn't finish in time. They joined anyway. | Slow release. |
| 602 | ReleaseListenerFailed | Couldn't listen for release requests. Blocked joins wait for the lock normally. | MessagingService problem. |
| 603 | JoinBlocked | A join was blocked by another server's session lock. | Informational. |
| 701 | SecurityWouldAct | `LogOnly` logged what would have happened. | |
| 702 | SecurityKick | A player was kicked and flagged. | Tampering. |
| 703 | SecurityBan | A player was banned. Shows the tampering notice. | Tampering. |
| 704 | SecurityBanFailed | The ban failed, so the player was kicked instead. | No ban handler, or it errored. |
| 705 | SecurityMassTrigger | Many players hit the same unknown route. No action taken. | Likely a typo or version mismatch. |
