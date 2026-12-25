-- Q4: links between bidders. A link = two bidders accepted in the same tender (Accepted-AOC).
-- Indicator only: split awards and shared lots are normal. Tenders with more than 5 winners look like panels or rate
-- contracts and are kept out of the pair table (counted separately).
create temp table r_q4_multi_year as
select yr_award as yr, count(*) as tenders_verified,
       count(*) filter (where n_winners > 1) as multi_winner,
       round(100.0 * count(*) filter (where n_winners > 1) / count(*), 1) as multi_pct,
       count(*) filter (where n_winners between 2 and 5) as winners_2_to_5,
       count(*) filter (where n_winners > 5) as winners_over_5,
       max(n_winners) as max_winners
from vt group by 1 order by 1;
\copy r_q4_multi_year to 'results/q4_multi_year.csv' csv header

create temp table r_q4_multi_buyer as
select org_id, min(org_name) as org_name, count(*) as tenders_verified,
       count(*) filter (where n_winners > 1) as multi_winner,
       round(100.0 * count(*) filter (where n_winners > 1) / count(*), 1) as multi_pct,
       count(*) filter (where n_winners > 5) as winners_over_5
from vt group by 1 having count(*) filter (where n_winners > 1) >= 20 order by multi_winner desc;
\copy r_q4_multi_buyer to 'results/q4_multi_buyer.csv' csv header

create temp table small as select tender_id, org_id, yr_award from vt where n_winners between 2 and 5;
create temp table edge as
select least(a.bidder_id, b.bidder_id) as a, greatest(a.bidder_id, b.bidder_id) as b, s.org_id, s.yr_award, s.tender_id
from small s join win a using (tender_id) join win b on b.tender_id = a.tender_id and a.bidder_id < b.bidder_id;
create temp table wins_total as select bidder_id, count(*) n from win group by 1;
create temp table r_q4_pairs as
select e.a as bidder_a, ca.name as name_a, ca.class as class_a, e.b as bidder_b, cb.name as name_b, cb.class as class_b,
       count(*) as joint_tenders, count(distinct e.org_id) as buyers, min(e.yr_award) as first_yr, max(e.yr_award) as last_yr,
       ta.n as wins_a, tb.n as wins_b,
       round(100.0 * count(*) / least(ta.n, tb.n), 1) as joint_pct_of_smaller,
       round(100.0 * count(*) / (ta.n + tb.n - count(*)), 1) as jaccard_pct
from edge e join bc ca on ca.bidder_id = e.a join bc cb on cb.bidder_id = e.b
join wins_total ta on ta.bidder_id = e.a join wins_total tb on tb.bidder_id = e.b
group by 1, 2, 3, 4, 5, 6, ta.n, tb.n having count(*) >= 3
order by joint_tenders desc;
\copy r_q4_pairs to 'results/q4_pairs_named.csv' csv header

-- bidders with the most distinct co-winners
create temp table r_q4_degree as
select x.bidder_id, c.name as bidder_name, c.class, count(distinct x.other) as co_winners, count(*) as joint_tenders, t.n as wins
from (select a as bidder_id, b as other from edge union all select b, a from edge) x
join bc c using (bidder_id) join wins_total t using (bidder_id)
group by 1, 2, 3, t.n order by co_winners desc limit 200;
\copy r_q4_degree to 'results/q4_degree_named.csv' csv header
