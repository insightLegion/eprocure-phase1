-- Q2: who wins, by award year. A "win" = one verified tender where the bidder is Accepted-AOC.
-- Tender value is counted only for single-winner tenders (no split of a shared award).
create temp table wy as
select w.bidder_id, c.name as bidder_name, c.class, v.yr_award as yr,
       count(*) as wins,
       count(distinct v.org_id) as buyers,
       round(sum(v.awarded_value) filter (where v.n_winners = 1)) as awarded_value_single
from win w join vt v using (tender_id) join bc c using (bidder_id)
group by 1, 2, 3, 4;

create temp table r_q2_winner_year as select * from wy order by yr, wins desc;
\copy r_q2_winner_year to 'results/q2_winner_year_named.csv' csv header

-- top 15 private winners per year (class <> needs_context) and top 10 labelled needs_context
create temp table r_q2_top_year as
select * from (select wy.*, row_number() over (partition by yr, (class = 'needs_context') order by wins desc) as rank,
         (class = 'needs_context') as needs_context from wy) x
where (not needs_context and rank <= 15) or (needs_context and rank <= 10) order by yr, needs_context, rank;
\copy r_q2_top_year to 'results/q2_top_year_named.csv' csv header

-- class mix and concentration per year
create temp table r_q2_class_year as
select yr, class, count(distinct bidder_id) as winners, sum(wins) as wins
from wy group by 1, 2 order by 1, 2;
\copy r_q2_class_year to 'results/q2_class_year.csv' csv header

create temp table r_q2_concentration as
select yr, count(*) as winners, sum(wins) as wins,
       round(100.0 * sum(wins) filter (where rk <= 1) / sum(wins), 2) as top1_pct,
       round(100.0 * sum(wins) filter (where rk <= 10) / sum(wins), 2) as top10_pct,
       round(100.0 * sum(wins) filter (where rk <= 100) / sum(wins), 2) as top100_pct
from (select wy.*, row_number() over (partition by yr order by wins desc) rk from wy where class <> 'needs_context') x
group by yr order by yr;
\copy r_q2_concentration to 'results/q2_concentration.csv' csv header

-- all-time private winners: wins, buyers, years, and the share of wins that come from the single biggest buyer
create temp table pb as
select w.bidder_id, v.org_id, count(*) n from win w join vt v using (tender_id) group by 1, 2;
create index on pb (bidder_id, n desc);
create temp table r_q2_overall as
select c.bidder_id, c.name as bidder_name, c.class, a.wins, a.buyers, a.first_yr, a.last_yr, a.years_active,
       round(100.0 * t.n / a.wins, 1) as top_buyer_pct, t.org_id as top_buyer_id,
       (select org_name from org_name where org_name.org_id = t.org_id) as top_buyer_name
from (select w.bidder_id, count(*) wins, count(distinct v.org_id) buyers, min(v.yr_award) first_yr, max(v.yr_award) last_yr,
             count(distinct v.yr_award) years_active
      from win w join vt v using (tender_id) group by 1) a
join bc c using (bidder_id)
join lateral (select org_id, n from pb where pb.bidder_id = a.bidder_id order by n desc limit 1) t on true
order by a.wins desc;
\copy (select * from r_q2_overall where wins >= 20) to 'results/q2_overall_named.csv' csv header

-- strongest buyer-bidder ties: the bidder's wins at one buyer as a share of that buyer's verified tenders
create temp table org_n as select org_id, count(*) n from vt group by 1;
create temp table r_q2_buyer_tie as
select pb.org_id, (select org_name from org_name where org_name.org_id = pb.org_id) as org_name, c.bidder_id, c.name as bidder_name, c.class,
       pb.n as wins_at_buyer, o.n as buyer_verified_tenders, round(100.0 * pb.n / o.n, 1) as share_of_buyer_pct
from pb join org_n o using (org_id) join bc c using (bidder_id)
where pb.n >= 20 order by share_of_buyer_pct desc;
\copy r_q2_buyer_tie to 'results/q2_buyer_tie_named.csv' csv header
