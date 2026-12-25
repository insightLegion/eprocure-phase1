# eProcure phase one: tenders with verified winners

Board card: #156. Repo: insightLegion/eprocure-phase1 (private). Date: 25 Dec 2026.
This report holds indicators. An indicator is not a finding of wrongdoing.
The report names no person. Firm names and public buyers appear only when needed.

## 1. Method

- Source: `scrape_hub`, schema `eprocure`. Tables: `tender_facts`, `bid_index`, `bidders`.
- Scope: the central portal eprocure.gov.in (pid 1 in `bid_index`). State portals are not in this phase.
- A verified winner is a bidder with status "Accepted-AOC" on a tender at stage AOC (award of contract).
- A tender is verified when it has at least one such bidder.
- The flag `quality.facts.winner_ok` is false for every row of this portal. We did not use it.
- Publish year comes from `published_at`. Award year comes from `awarded_at`. If `awarded_at` is wrong, we use `published_at`.
- Each question has one SQL file in `sql/`. `run.sh` runs all of them in one read-only session (temp tables only).
- Result files are in `results/`. Files with `_named` in the name hold bidder names. They stay in this private repo.
- `load_ws.py` copies the results to `ws_trideep`, schema `eprocure_p1`.
- It keeps only rows of class `company` and `needs_context`. All other bidder rows stay out of `ws_trideep`.

### Bidder classes (from the name only)

| Class | Meaning | In ws_trideep |
|---|---|---|
| `needs_context` | public-sector supplier (ordnance, defence units, PSU, government body) | yes, with label |
| `company` | name has a company marker (Pvt, Ltd, LLP, Inc) | yes |
| `trade_name` | trade name without company marker; can be a sole proprietor | no |
| `person_or_group` | no marker; likely a person, a HUF or a joint bid | no |

- The class is a name heuristic. It has errors in both directions. We checked the top winners by hand.
- "Private bidders" in this report means every class except `needs_context`.

## 2. Data limits

- Verified tenders: 159,213 of 895,638 tenders (17.8 %). They are 99.8 % of the 159,507 tenders at stage AOC.
- The share falls with time: 27.0 % of tenders published in 2016, 12.4 % in 2024, 9.9 % in 2026.
  Part of the fall is open tenders that have no award yet. We did not measure the rest.
- All answers cover verified tenders only. They are not the full market.
- 165 tenders have a missing or wrong publish date. We dropped them. We keep dates from 2012 to 25 Dec 2026.
- Counts depend on what the scraper captured. Buyer counts for 2015 to 2018 are high because of coverage, not only buying.
- One firm can have several bidder ids (different spellings). Counts per firm are then too low.
- Awarded value has outliers (one buyer sums to 1.4e13 INR). We use value only as a secondary column.
- A winner at AOC is not proof that the contract was done.
- Winner rows: 207,319. Distinct winners: 41,361. Buyers: 557.

## 3. Answers

### Q1. Who publishes the most tenders, by year

Files: `sql/02_publishers.sql`, `results/q1_*.csv`. Unit: verified tenders by publish year.

| Year | Top buyer | Tenders | Share of the year |
|---|---|---|---|
| 2013 | Border Roads Organisation | 231 | 23.8 % |
| 2014 | Rashtriya Chemicals and Fertilizers | 720 | 20.8 % |
| 2016 | IHQ of MoD (Army)-(OSCC) | 11,653 | 49.8 % |
| 2018 | IHQ of MoD (Army)-(OSCC) | 9,094 | 34.9 % |
| 2020 | Rashtriya Chemicals and Fertilizers | 1,099 | 10.5 % |
| 2022 | Rashtriya Chemicals and Fertilizers | 753 | 9.2 % |
| 2024 | NHPC Limited | 407 | 6.3 % |
| 2026 | IHQ of MoD (Army)-(OSCC) | 587 | 11.4 % |

- Over all years, IHQ of MoD (Army)-(OSCC) has 38,623 tenders (24.3 %). Rashtriya Chemicals and Fertilizers is second with 12,889 (8.1 %).
- Concentration falls. The top 10 buyers had 83.8 % of tenders in 2015, 69.2 % in 2018 and 41.1 % in 2026.
- The number of buyers grows from 15 (2012) to 291 (2026).

### Q2. Who wins, by year

Files: `sql/03_winners.sql`, `results/q2_*.csv`. Unit: wins (one bidder on one tender) by award year.

- Wins by class over all years: `trade_name` 112,765 (54.4 %), `company` 48,569 (23.4 %), `person_or_group` 45,035 (21.7 %), `needs_context` 950 (0.5 %).
- The winner market is thin at the top. The top winner has 0.28 % of wins in 2026. The top 10 have 1.9 %. The top 100 have 9.5 %.
  In 2018 the top 10 had 5.5 %.
- Winners per year: 12,307 in 2018, 4,118 in 2024, 6,163 in 2026.
- Top company-class winners over all years: AIMIL LIMITED (299 wins, 64 buyers, 2014 to 2026), SMK Petrochemicals India Pvt. ltd. (216 wins, 1 buyer),
  TARA MEDICOS PVT. LTD. (175 wins, 1 buyer).
- Many top private winners (trade names) sell to one buyer only. The top buyer holds 100 % of their wins. For most of them the buyer is IHQ of MoD (Army)-(OSCC).
- No bidder with 30 wins or more holds more than 30 % of one buyer. The highest share is 27.2 % (a trade name at one university).
- Label `needs_context`: BEML (181 wins, 11 buyers), Munitions India (115 wins, 7 buyers, top buyer DG BSF), Bharat Electronics (98 wins, 16 buyers).
  They are 0.5 % of wins. We keep them out of the private rankings.

### Q3. Deviation from the norm

Files: `sql/04_deviation.sql`, `results/q3_*.csv`. Unit: one pair of buyer and bidder with at least 6 wins.

- Rule "stopped": no win for 365 days or 4 times the median gap, whichever is longer.
  The buyer must still award (10 awards or more after the last win). The bidder must have 3 wins or more in its last year.
- Rule "started": first win at least 365 days after the first award of the buyer. Then 6 wins or more in 365 days, and 10 % or more of the buyer's awards.
- Result "stopped": 3,195 private pairs (1,763 with 10 wins or more).
  Most come from one buyer-wide change. IHQ of MoD (Army)-(OSCC) had about 1,820 pairs end in 2019.
- To remove buyer-wide changes, the file has the column `other_pairs_stopped_same_year`.
  With 3 or fewer other pairs in the same year, 202 pairs with 10 wins or more stand out (47 company class).
  Of these 202, 171 kept bidding at the buyer after the last win. 31 stopped bidding.
- Result "started": 108 private pairs and 3 `needs_context` pairs. All 108 had bids at the buyer before the first win.
  The `needs_context` example: Munitions India at DG BSF (24 wins in the first year, 20.7 % of the buyer's awards).
- Examples (company class, indicators only): 57 wins at the Government of India Stationery Office from 2014 to 2018, then none.
  34 wins at NALCO from 2013 to 2017, then none.
- Normal causes exist: contract end, a new rate contract, a change of buyer rules, a merger of firms.

### Q4. Links between bidders

Files: `sql/05_links.sql`, `results/q4_*.csv`. Link = two bidders accepted on the same tender.

- Tenders with more than one winner: 17,912 of 159,213 (11.2 %). The share was 16.0 % in 2017 and 3.8 % in 2023.
- Buyers with most such tenders: IHQ of MoD (Army)-(OSCC) 10,089 (26.1 %), Border Roads Organisation 772, ITBP 627.
- Tenders with 6 or more winners look like panels. We kept them out of the pair table.
- Pair table (2 to 5 winners, at least 3 joint tenders): 3,223 pairs. 329 pairs have 10 joint tenders or more.
- Only 4 pairs have 5 joint tenders or more and a Jaccard share of 80 % or more. Most pairs win together in a small part of their wins.
- Company-class pairs with most joint tenders: ASSOCIATED ROAD CARRIERS LIMITED with ATO (I) LIMITED (18 tenders, one buyer, 2018 to 2024);
  with Beralia Roadlines Private Limited (17 tenders, 2021 to 2025). These are road transport tenders. Split awards are normal there.
- A link is an indicator for a closer look. It does not show a relation between the firms.

## 4. Proposed next steps

1. Fix the verified share first. Find why only 17.8 % of tenders have a winner. Compare with the stages and with `bid_index`.
2. Merge bidder ids of one firm (name spelling, GST or PAN from tender documents if present). Rerun Q2 to Q4.
3. Add co-bidding links from `bid_index` (48 M rows): bidders that bid together and lose in turn. This is the classic cover-bid pattern.
4. Join winners to MCA company data (`graph` database) to find common directors and addresses. Names of persons stay private.
5. Improve the class labels. Use MCA type (company, LLP, proprietor) instead of the name. Add a clear list of public-sector suppliers for `needs_context`.
6. Add the state portals (the other 48 projects in `bid_index`).
7. Use quarters for the timeline of the last 3 years. Add price signals (awarded value against tender value) for stopped and started pairs.
8. Check the 202 standout stopped pairs and 108 started pairs by hand with the tender documents. Decide a rule with shru.
