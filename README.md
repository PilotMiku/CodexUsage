<p align="center">
  <img src="Assets/Usage-2.1.png" width="112" height="112" alt="Codex Usage app icon">
</p>

<h1 align="center">Codex Usage</h1>

<p align="center">
  <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  Track daily Codex token usage on your Mac. Pick a spike in the chart to see which models and projects accounted for it.
</p>

<p align="center">
  <strong>macOS 26+</strong> · SwiftUI and AppKit · Works offline · English and Simplified Chinese
</p>

<p align="center">
  <a href="https://github.com/PilotMiku/CodexUsage/releases">Download</a> · <a href="#install">Install</a> · <a href="#usage-recap">Usage Recap</a> · <a href="#data-and-privacy">Data and privacy</a> · <a href="#build-from-source">Build from source</a>
</p>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Docs/Images/dashboard-dark-en.webp">
  <img src="Docs/Images/dashboard-light-en.webp" width="100%" alt="The last 30 days of Codex usage with a daily trend line, a model breakdown and a ranked list of projects">
</picture>

<p align="center"><sub>All screenshots use sample data.</sub></p>

## Install

1. Download the ZIP ending in `macOS-universal.zip` from [GitHub Releases](https://github.com/PilotMiku/CodexUsage/releases). One download covers Apple silicon and Intel Macs running **macOS 26 or later**.
2. Unzip it and move **Codex Usage** to Applications.
3. Open the app. It reads your local Codex logs automatically. No API key, browser or additional runtime is required.

The app has an ad hoc signature. It has no Developer ID signature or Apple notarization, so macOS may block it. You can [build it locally](#build-from-source) if that happens.

### Choose a language

Codex Usage follows your Mac’s preferred languages by default. Choose **View → Language → English** or **显示 → 语言 → English** to switch to English. Select **简体中文** for Simplified Chinese or **System Default** to follow macOS again.

The switch takes effect immediately, preserves your filters and carries over to the next launch. It also changes number formats, recap cards and CSV headings. Project paths and model names stay as recorded.

## Find what drove a spike

1. **Pick a range.** The dashboard opens on the last 30 calendar days. Click or drag across the date presets, or press `⌘D` for a custom range.
2. **Select a day.** Hover over a line or bar to inspect input, output, reasoning and cached tokens. Click a day to update the totals, model breakdown and project rankings. The chart keeps the surrounding days visible for comparison.
3. **Narrow the results.** Select a model or project to combine filters. Use the session menu to isolate main sessions, subagents or automatic reviews. Click the × on a filter to remove it.
4. **Sort and export.** Click a column heading to sort. Press `⌘E` for a CSV of the filtered data. Searching only narrows the table, so select a project row to limit the export to that project.

The app checks for new log entries every 30 seconds while open and whenever it regains focus. Press `⌘R` to refresh immediately. Closing the window quits the app. The next launch picks up new records.

## Usage Recap

Press `⌘Y` for a five-page recap of your token totals, activity streaks, favorite models, top projects and usage style. Pick a year to include all local sessions from that year, or choose **Current filters** to review a single project or date range.

<p align="center">
  <img src="Docs/Images/recap-en.webp" width="49%" alt="Activity grid with a ten-day streak and a summary of the busiest day">
  <img src="Docs/Images/verdict-en.webp" width="49%" alt="The Marathoner title and the activity streak that earned it">
</p>

The app uses local rules to choose a title and explain it using your activity. Select **Save Card** on the last page to export a **1200 × 1560 PNG**. The card includes your dates, title, summary and totals. It leaves out project names, paths and model names.

## Data and privacy

Codex Usage processes JSONL logs on your Mac and works offline. Only records available on this Mac contribute to the totals. Local logs cannot tell you the remaining quota on your account or the amount on your bill.

| Data | Location and use |
| --- | --- |
| Session logs | Read-only access to `~/.codex/sessions/` and `~/.codex/archived_sessions/`. When the app starts with `CODEX_HOME` set, it looks in the corresponding folders under that directory. |
| Local index | `~/Library/Caches/local.codex.usage/index-v1.json` stores file metadata, read offsets, project paths, models and usage counts. Conversation text stays out of the index. To rebuild it, quit the app and remove this file. |
| CSV export | Groups rows by day, project, model and session type. **Review the file before sharing it. It includes project paths.** |

### How to read the numbers

- **Total tokens** equal input plus output. Input already includes cached input, and output includes reasoning tokens.
- **Cache hit rate** is the fraction of input tokens served from cache. Daily averages include days with zero usage.
- **Session counts** are unique within each group. A session spanning several days or models can appear in multiple groups, so the counts may add up to more than the overall total.
- **Dates** use your local time zone. Each turn contributes to its recorded model. Each session belongs to the folder where it started.
- **Duplicate records** are handled by counting changes in cumulative totals and counting sessions found in both active and archived folders once. For forks, the first record’s per-turn usage helps exclude inherited history when available.

## Appearance and shortcuts

Choose **View → Glass Appearance** for Clear, Standard or Frosted glass. The dashboard follows light and dark mode and respects Reduce Motion, Reduce Transparency and Increase Contrast. A soft highlight follows the pointer across the overview cards and disappears when it leaves.

| Shortcut | Action |
| --- | --- |
| `⌘R` | Refresh usage |
| `⌘D` | Choose a custom date range |
| `⌘E` | Export CSV |
| `⌘Y` | Open Usage Recap |
| `⌘/` | Open the usage guide |
| `←` / `→` | Move between days in the focused chart or pages in the recap |
| `Return` / `Esc` | Apply or clear the selected day in the chart |

## Build from source

Use an Xcode toolchain with Swift and the macOS 26 SDK or later.

```sh
git clone https://github.com/PilotMiku/CodexUsage.git
cd CodexUsage
bash build.sh install
open "$HOME/Applications/Codex 用量.app"
```

The installer builds for the current Mac, signs the app locally and keeps the original Chinese filename for existing installations. It stops if the destination already exists. To try a build without installing it, run `bash build.sh` and open `.build/Codex 用量.app`.

Run `bash Tests/run.sh` to check log indexing, both languages, filters, CSV, recaps and automatic refresh with temporary data. Use `bash build.sh release` to build the universal ZIP and `SHA256SUMS.txt` in `.build/release/assets/`.

The app uses AppKit for the window and menus and SwiftUI for the dashboard. [Liquid Glass UI](https://liquidglass.onemorethink.dev/docs/ai) inspired the native date selector animation.

[Development and native UI checks (in Chinese) →](Docs/Development.md)
