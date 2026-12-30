# Logging and incidents

What gets logged, and where it goes, is set by a preset in `ErrorLogConfig.Settings`.

| Preset | Behaviour |
|---|---|
| `Diagnostic` | Everything from Info up, to every output, nothing summarised. |
| `Standard` (default) | Warning and above, kicks logged one by one. |
| `Production` | Like `Standard`, but warnings and kicks are rolled into summaries. |
| `DataLossOnly` | Only data-loss events. |

Under `Standard`, events reach the server console from Warning up. Two other outputs are opt-in.

- `DataSchema.IncidentStore.Enabled` writes incidents to a DataStore (Error and above).
- `DataSchema.IncidentWebhook` posts to a webhook (DataLoss only by default).

Bans are different. `IncidentWebhook.BanLogWebhook` receives every ban (703) and failed ban (704) under every preset, even `DataLossOnly`.

## Discord webhooks and a relay (optional)

If direct delivery fails, point the configured HTTPS webhook at a relay you control. The repository includes a sample in `Relay/Worker.js`. Keep the relay credentials and Discord webhook URL out of version control. Check [error codes](errors.md) when investigating an incident.
