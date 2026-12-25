# eprocure-phase1

Private repo (board#156). Questions on eProcure tenders with verified winners. See `REPORT.md`.
Contains named bidder results: keep private.

- `run.sh`: runs `sql/*.sql` in one read-only session on `scrape_hub`; writes `results/*.csv`
- `load_ws.py`: loads the result tables to `ws_trideep.eprocure_p1` (company and needs_context rows only)
