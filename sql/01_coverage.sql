-- Q0: how much of eprocure has a verified winner, by publish year.
create temp table r_q0_coverage as
select extract(year from f.published_at)::int as yr,
       count(*) as tenders_all,
       count(*) filter (where f.stage = 'AOC') as stage_aoc,
       count(*) filter (where v.tender_id is not null) as verified,
       round(100.0 * count(*) filter (where v.tender_id is not null) / count(*), 1) as verified_pct_of_all,
       round(100.0 * count(*) filter (where v.tender_id is not null) / nullif(count(*) filter (where f.stage = 'AOC'), 0), 1) as verified_pct_of_aoc
from eprocure.tender_facts f left join vt v using (tender_id)
where f.published_at >= '2012-01-01' and f.published_at < '2026-12-26'
group by 1 order by 1;
\copy r_q0_coverage to 'results/q0_coverage.csv' csv header

create temp table r_q0_totals as
select (select count(*) from eprocure.tender_facts) as tenders_all,
       (select count(*) from eprocure.tender_facts where published_at is null or published_at < '2012-01-01' or published_at >= '2026-12-26') as date_out_of_range,
       (select count(*) from eprocure.tender_facts where stage = 'AOC') as stage_aoc,
       (select count(*) from vt) as verified,
       (select count(*) from vt where n_winners > 1) as verified_multi_winner,
       (select count(*) from vt where awarded_value is not null) as verified_with_value,
       (select count(*) from win) as winner_rows,
       (select count(distinct bidder_id) from win) as winner_bidders,
       (select count(distinct org_id) from vt) as publishers;
\copy r_q0_totals to 'results/q0_totals.csv' csv header
