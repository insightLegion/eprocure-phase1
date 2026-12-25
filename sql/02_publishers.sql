-- Q1: who publishes most tenders (verified-winner tenders), by publish year.
-- tenders_all = every eprocure tender the buyer published that year (any stage), for context.
create temp table all_pub as
select org_id, extract(year from published_at)::int yr, count(*) n
from eprocure.tender_facts
where published_at >= '2012-01-01' and published_at < '2026-12-26' group by 1, 2;

create temp table r_q1_publisher_year as
select v.org_id, min(v.org_name) as org_name, v.yr_pub as yr,
       count(*) as tenders_verified,
       a.n as tenders_all,
       round(100.0 * count(*) / a.n, 1) as verified_pct,
       round(sum(v.awarded_value)) as awarded_value_sum
from vt v join all_pub a on a.org_id = v.org_id and a.yr = v.yr_pub
group by v.org_id, v.yr_pub, a.n order by yr, tenders_verified desc;
\copy r_q1_publisher_year to 'results/q1_publisher_year.csv' csv header

create temp table r_q1_top10_year as
select * from (select r.*, row_number() over (partition by yr order by tenders_verified desc) as rank,
         round(100.0 * tenders_verified / sum(tenders_verified) over (partition by yr), 1) as share_pct
       from r_q1_publisher_year r) x where rank <= 10 order by yr, rank;
\copy r_q1_top10_year to 'results/q1_top10_year.csv' csv header

create temp table r_q1_publisher_overall as
select org_id, min(org_name) as org_name, count(*) as tenders_verified,
       round(100.0 * count(*) / sum(count(*)) over (), 1) as share_pct,
       min(yr_pub) as first_yr, max(yr_pub) as last_yr, count(distinct yr_pub) as years_active,
       round(sum(awarded_value)) as awarded_value_sum
from vt group by org_id order by 3 desc;
\copy r_q1_publisher_overall to 'results/q1_publisher_overall.csv' csv header

-- concentration: share of the year's verified tenders from the top 1, top 5 and top 10 publishers
create temp table r_q1_concentration as
select yr, sum(tenders_verified) as tenders_verified, count(*) as publishers,
       round(100.0 * sum(tenders_verified) filter (where rank <= 1) / sum(tenders_verified), 1) as top1_pct,
       round(100.0 * sum(tenders_verified) filter (where rank <= 5) / sum(tenders_verified), 1) as top5_pct,
       round(100.0 * sum(tenders_verified) filter (where rank <= 10) / sum(tenders_verified), 1) as top10_pct
from (select r.*, row_number() over (partition by yr order by tenders_verified desc) as rank from r_q1_publisher_year r) x
group by yr order by yr;
\copy r_q1_concentration to 'results/q1_concentration.csv' csv header
