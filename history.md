# Bandwidth Tracker - Project History

*Created 2026-12-20 from what the repo shows (README, CHANGELOG, git log). No earlier history file existed.*

## Project Overview
A small logger that runs on an OpenWrt router and records how much of the internet connection is in use at the same moment, plus a live display for a spare tablet. It answers one question: do you use the speed you pay for, or could you drop to a cheaper plan? It samples every 5 seconds and keeps the highest reading for each hour.

## Key Context & Decisions
- **First public release, published 2026-12-04 as a single commit.**
- **Peaks, not totals.** Monthly totals and five-minute averages hide the bursts that decide which plan is enough.
- It only reads byte counters the kernel already keeps. It never inspects traffic.

## Current Status
Shipped. Current version **v1.0.0** (tag `v1.0.0`, 2026-12-04, first public release).

## Unfinished Work

### Immediate Next Steps
- None recorded in the repo.

### Future Enhancements
- None recorded.

## Important Notes
- Needs OpenWrt or firmware based on it, root SSH to the router, and `bash` plus `ssh` on a computer.
- A firmware upgrade or factory reset removes the logger; rerun `scripts/deploy.sh`.

## Technical Details
`src/wanmon.sh` (logger), `scripts/deploy.sh`, `scripts/analyze.sh`, `scripts/deploy-dashboard.sh`, `dashboard/` (live display). Version source of truth: `VERSION`.
