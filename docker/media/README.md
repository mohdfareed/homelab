# Media

**Services:**

| App    | Address                           | Role                      |
| ------ | --------------------------------- | ------------------------- |
| Plex   | `https://plex.<tailnet>.ts.net`   | Playback and organization |
| Scryer | `https://scryer.<tailnet>.ts.net` | Acquisition and subtitles |
| Weaver | `https://weaver.<tailnet>.ts.net` | Usenet downloader         |

**Internal networking:**

| App    | Host     | Port    | Credentials    |
| ------ | -------- | ------- | -------------- |
| Weaver | `weaver` | `9090`  | API Key        |
| Scryer | `scryer` | `8080`  | API Key        |
| Plex   | `plex`   | `32400` | Online Account |

---

```mermaid
flowchart TD
    Lists["Plex and Trakt watchlists"] --> Scryer
    Sync["watchlist-sync"] -.->|Trigger syncs| Scryer
    PlexServer["Plex Media Server"] -->|Watch history| Scryer
    Indexers["Usenet indexer"] -->|Metadata| Scryer
    Scryer -->|Requests| Weaver

    Weaver -->|Downloads| Import["Shared Folder"]
    Import -->|Files| PlexServer
    PlexServer -->|Movie| Infuse["Infuse"]
```

## Kickstart

1. Run `homelab deploy` in PowerShell on the host or a configured client.
2. For a new server, open [Plex Claim](https://www.plex.tv/claim) **when
   prompted** and paste the short-lived token into the hidden prompt.
   If the token expires, run `homelab deploy` again with a new token.

## Services Setup

### Weaver

In **Settings → Providers**, use the same NewsDemon credentials for both
servers. Enable SSL/TLS on port `563` and leave **Retention** at `0` days.

| Host                 | Connections | Priority | Backfill server |
| -------------------- | ----------- | -------- | --------------- |
| `news.newsdemon.com` | 40          | 0        | Off             |
| `eu.newsdemon.com`   | 10          | 1        | On              |

Test and save the primary server first to stay within the 50-connection limit.
Select **Add provider** for the EU server, then test and save it. Weaver uses
it only for articles missing from the primary server.

- In **Settings -> Security**, create an **integration** API key for Scryer.
- Set download path in settings to `/data/downloads`.

### Scryer

Create the admin account, then configure:

- Libraries: `/data/movies`, `/data/series`, and `/data/anime` if used.
- Connect Weaver at `http://weaver:9090` with the API key created above.
  Set NZBGet type to Weaver.
- Add `api.nzbgeek.info` as a Usenet indexer in Scryer and route downloads to Weaver.
- OpenSubtitles: wanted languages.
  - Enable timing correction and set thresholds to 100% with 180s max offset.
- Set `Import Behavior` of all catalogs to `Move`.
- In **Integrations → Media Servers**, set the Plex base URL to `http://plex:32400`
  on the shared `homelab` network.
- Enable Telegram and Plex notifications.
  - Telegram:
    - Download Failed
    - Import Completed
    - Import Blocked
    - Upgrade Imported
    - Subtitle Search Failed
    - Media Request Submitted
  - Plex:
    - Import Completed
    - Upgrade Imported
    - File Renamed
    - File Deleted

### Plex

- Add the same library folders as Scryer, scan, and connect
  [Infuse](https://firecore.com/infuse).
- Use direct play or software transcoding. The Ubuntu VM has no physical GPU.

### watchlist-sync

Follow the desired Plex and Trakt watchlists in **Scryer → Lists → Personal**.
Supply the list owner's `SCRYER_API_KEY` through the launcher's secret
references. The owner needs **Manage System Settings** for watch history.

[watchlist-sync](https://github.com/mohdfareed/watchlist-sync) asks Scryer to
refresh all enabled personal lists every 15 seconds and watch history from
all enabled media servers every 15 minutes.
