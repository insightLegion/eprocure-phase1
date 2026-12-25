-- Q3: deviation from the norm for one buyer-bidder pair (a bidder that kept winning from one buyer).
-- Indicator only: a stop or a start can have normal causes (contract end, new rate contract, buyer reorganisation).
-- Thresholds: >= 6 wins; "stopped" = no win for max(365 days, 4 x the pair's median gap) while the buyer kept
-- awarding (>= 10 awards after the last win); "started" = first win >= 365 days after the buyer's first award,
-- then >= 6 wins in the next 365 days and >= 10 % of the buyer's awards in that window.
create temp table pw as
select v.org_id, w.bidder_id, v.award_date, v.tender_id
from win w join vt v using (tender_id);
create index on pw (org_id, bidder_id, award_date);

create temp table gaps as
select org_id, bidder_id, extract(epoch from award_date - lag(award_date) over (partition by org_id, bidder_id order by award_date)) / 86400 as gap
from pw;
create temp table pair as
select p.org_id, p.bidder_id, count(*) as wins, min(award_date) as first_win, max(award_date) as last_win,
       count(distinct extract(year from award_date)) as win_years,
       (select percentile_cont(0.5) within group (order by gap) from gaps g where g.org_id = p.org_id and g.bidder_id = p.bidder_id) as median_gap_days
from pw p group by 1, 2 having count(*) >= 6;
create unique index on pair (org_id, bidder_id);

create temp table org_span as
select org_id, min(award_date) as org_first, max(award_date) as org_last, count(*) as org_awards from vt group by 1;

create temp table stopped as
select p.*, s.org_last,
       round(extract(epoch from s.org_last - p.last_win) / 86400) as days_since_last_win,
       (select count(*) from vt where vt.org_id = p.org_id and vt.award_date > p.last_win) as buyer_awards_after,
       (select count(*) from pw q where q.org_id = p.org_id and q.bidder_id = p.bidder_id and q.award_date > p.last_win - interval '365 days') as wins_last_365d_before_stop,
       (select count(*) from vt where vt.org_id = p.org_id and vt.award_date > p.last_win - interval '365 days' and vt.award_date <= p.last_win) as buyer_awards_same_window
from pair p join org_span s using (org_id)
where extract(epoch from s.org_last - p.last_win) / 86400 >= greatest(365, 4 * coalesce(p.median_gap_days, 0));
delete from stopped where buyer_awards_after < 10 or wins_last_365d_before_stop < 3;

create temp table started as
select p.*, s.org_first,
       (select count(*) from pw q where q.org_id = p.org_id and q.bidder_id = p.bidder_id and q.award_date < p.first_win + interval '365 days') as wins_first_365d,
       (select count(*) from vt where vt.org_id = p.org_id and vt.award_date >= p.first_win and vt.award_date < p.first_win + interval '365 days') as buyer_awards_same_window
from pair p join org_span s using (org_id)
where p.first_win >= s.org_first + interval '365 days' and p.first_win + interval '365 days' <= s.org_last;
delete from started where wins_first_365d < 6 or 10 * wins_first_365d < buyer_awards_same_window;

-- other_pairs_*_same_year: a high number means the whole buyer changed suppliers that year (buyer-level change); a low
-- number means this pair stands out.
-- bids before / after (did the bidder keep bidding at that buyer after the last win, or bid before the first win?)
create temp table cand as select org_id, bidder_id from stopped union select org_id, bidder_id from started;
create temp table bids as
select c.org_id, b.bidder_id, f.published_at, (b.status_id = 3) as won
from (select distinct bidder_id from cand) cb
join eprocure.bid_index b on b.bidder_id = cb.bidder_id and b.pid = 1
join eprocure.tender_facts f on f.tender_id = b.tender_id
join cand c on c.bidder_id = b.bidder_id and c.org_id = f.org_id;
create index on bids (org_id, bidder_id);

create temp table r_q3_stopped as
select s.org_id, (select org_name from org_name where org_name.org_id = s.org_id) as org_name, s.bidder_id, c.name as bidder_name, c.class,
       s.wins, s.win_years, s.first_win::date, s.last_win::date, round(s.median_gap_days::numeric) as median_gap_days,
       s.days_since_last_win, s.wins_last_365d_before_stop, s.buyer_awards_same_window, s.buyer_awards_after,
       (select count(*) - 1 from stopped t where t.org_id = s.org_id and extract(year from t.last_win) = extract(year from s.last_win)) as other_pairs_stopped_same_year,
       (select count(*) from bids b where b.org_id = s.org_id and b.bidder_id = s.bidder_id and b.published_at > s.last_win) as bids_after_last_win,
       (select count(*) from bids b where b.org_id = s.org_id and b.bidder_id = s.bidder_id and b.published_at > s.last_win and b.won) as wins_after_last_win_any_stage
from stopped s join bc c using (bidder_id) order by s.wins desc;
\copy r_q3_stopped to 'results/q3_stopped_named.csv' csv header

create temp table r_q3_started as
select s.org_id, (select org_name from org_name where org_name.org_id = s.org_id) as org_name, s.bidder_id, c.name as bidder_name, c.class,
       s.wins, s.win_years, s.org_first::date as buyer_first_award, s.first_win::date, s.last_win::date,
       s.wins_first_365d, s.buyer_awards_same_window,
       round(100.0 * s.wins_first_365d / s.buyer_awards_same_window, 1) as share_of_buyer_pct,
       (select count(*) - 1 from started t where t.org_id = s.org_id and extract(year from t.first_win) = extract(year from s.first_win)) as other_pairs_started_same_year,
       (select count(*) from bids b where b.org_id = s.org_id and b.bidder_id = s.bidder_id and b.published_at < s.first_win) as bids_before_first_win
from started s join bc c using (bidder_id) order by s.wins desc;
\copy r_q3_started to 'results/q3_started_named.csv' csv header
