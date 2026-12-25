-- Base temp tables for all questions. Run inside one psql session (see run.sh).
-- Verified winner = tender stage AOC (award of contract) AND at least one bid row with status
-- "Accepted-AOC" (status_id 3) in eprocure.bid_index (pid 1 = eprocure-tenders).
set statement_timeout = 0;

create temp table vt as
select f.tender_id, f.org_id, f.org_name, f.published_at, f.awarded_at, f.awarded_value, f.tender_value, f.bids_count,
       extract(year from f.published_at)::int as yr_pub,
       case when f.awarded_at >= f.published_at and f.awarded_at < now() then f.awarded_at else f.published_at end as award_date
from eprocure.tender_facts f
where f.stage = 'AOC' and f.is_real
  and f.published_at >= '2012-01-01' and f.published_at < '2026-12-26'
  and exists (select 1 from eprocure.bid_index b where b.pid = 1 and b.tender_id = f.tender_id and b.status_id = 3);
alter table vt add column yr_award int;
update vt set yr_award = extract(year from award_date)::int;
create unique index on vt (tender_id);
create index on vt (org_id, award_date);
create temp table org_name as select org_id, min(org_name) as org_name from vt group by 1;
create unique index on org_name (org_id);

create temp table win as
select distinct b.tender_id, b.bidder_id
from eprocure.bid_index b join vt using (tender_id)
where b.pid = 1 and b.status_id = 3;
create index on win (bidder_id);
create index on win (tender_id);

alter table vt add column n_winners int;
update vt set n_winners = c.n from (select tender_id, count(*) n from win group by 1) c where c.tender_id = vt.tender_id;

-- Bidder class from the name only (heuristic, see README):
--   needs_context : public-sector supplier (ordnance, defence units, PSU, government body)
--   company       : company marker (pvt, ltd, llp, ...)
--   trade_name    : trade name (enterprises, traders, ...) without company marker; may be a sole proprietor
--   person_or_group : no marker; likely an individual, a sole proprietor or a joint bid of persons
create temp table bc as
select b.bidder_id, b.name,
  case
    when lower(b.name) ~ '(\mhuf\M|\mprop\.|proprietor|hindu undivided)' then 'person_or_group'
    when lower(b.name) !~ '(\mpvt\M|private)' and lower(b.name) ~ '(ordnance|munitions india|yantra india|gun (&|and) shell|advanced weapons|armoured vehicles nigam|troop comforts|gliders india|india optel|hindustan aeronautics|bharat electronics|bharat heavy|bharat dynamics|mishra dhatu|mazagon|garden reach|goa shipyard|hindustan shipyard|cochin shipyard|national thermal power|coal india|steel authority|oil and natural gas|oil india|indian oil|bharat petroleum|hindustan petroleum|gail \(india\)|power grid corp|\mircon\M|rail vikas|\mnbcc\M|hmt (ltd|limited|machine)|bharat sanchar|food corporation of india|national fertili[sz]ers|central public works|public works department|government of|govt\.? of|ministry of|department of|drdo|isro|national small industries|khadi and village|hindustan latex|hindustan organic|state trading corporation|mmtc|railway|nhpc|\msjvn|\mnlc india|neyveli|bharat coking|coalfields|national seeds|nafed|indian army|indian navy|indian air force|\mhal\M|\mbel\M|\mbhel\M|\mntpc\M|\msail\M|\mongc\M|\mnmdc\M|\mfci\M|\mnsic\M|\mbsnl\M|\mmtnl\M|\mcpwd\M|\mmdl\M|\mbdl\M|\mbeml\M|\mhecl\M|\mhcl\M|\mrcf\M|\mnfl\M)' then 'needs_context'
    when lower(b.name) ~ '(\mpvt\M|private|\mltd\M|limited|\mllp\M|\minc\M|\mgmbh\M|\mplc\M|\mllc\M|\mpte\M)' then 'company'
    when b.name ~ ';' then 'person_or_group'
    when lower(b.name) ~ '(enterprise|traders?|trading|\msons\M|brothers|\mbros\M|associates|agenc(y|ies)|suppliers?|supply|stores?|\mco\M|\mcompany\M|corporation|\mcorp\M|engineers?|engineering|industries|industry|works|sales|solutions?|services?|\mmart\M|\mtech|systems|international|exports?|imports?|\mgroup\M|construction|builders?|contractors?|electricals?|electronics|motors|medic|surgical|sciences?|\mlife\M|\mcare\M|chemist|druggist|\mmills?\M|healthcare|distributors?|dealers?|hospital|diagnostics?|pharma|chemicals?|laboratories|\mlabs?\M|infra|projects|marketing|commercial|\mfirm\M|house|centre|center|emporium|hardware|machinery|tools|automobiles|\mauto\M|\mkart\M|\mindia\M|society|societies|\mcentral\M|\mnational\M)' then 'trade_name'
    else 'person_or_group'
  end as class
from eprocure.bidders b where b.bidder_id in (select bidder_id from win);
create unique index on bc (bidder_id);

analyze vt; analyze win; analyze bc;
