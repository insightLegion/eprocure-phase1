#!/bin/bash
# One psql session on scrape_hub (read-only; temp tables only). Writes results/*.csv. Long run: a5 psql or a5 run.
cd "$(dirname "$0")" && mkdir -p results
PGHOST=127.0.0.1 PGDATABASE=scrape_hub psql -v ON_ERROR_STOP=1 -q <<'SQL'
\i sql/00_base.sql
\i sql/01_coverage.sql
\i sql/02_publishers.sql
\i sql/03_winners.sql
\i sql/04_deviation.sql
\i sql/05_links.sql
SQL
