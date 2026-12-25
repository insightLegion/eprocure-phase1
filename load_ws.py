"""Load result CSVs into ws_trideep schema eprocure_p1. Named files (*_named.csv) keep only rows whose bidder
class is company or needs_context; sole proprietors, trade names and persons stay out (ws_trideep is team-readable)."""
import csv, glob, io, os, re, subprocess, sys
OK = {"company", "needs_context"}
def ptype(vals):
    v = [x for x in vals if x != ""]
    if v and all(re.fullmatch(r"-?\d+", x) for x in v): return "bigint"
    if v and all(re.fullmatch(r"-?\d+(\.\d+)?", x) for x in v): return "numeric"
    if v and all(re.fullmatch(r"\d{4}-\d\d-\d\d", x) for x in v): return "date"
    return "text"
def psql(sql, data=None):
    r = subprocess.run(["psql", "-h", "127.0.0.1", "-d", "ws_trideep", "-v", "ON_ERROR_STOP=1", "-q", "-c", sql],
                       input=data, text=True, capture_output=True)
    if r.returncode: sys.exit(r.stderr)
psql("create schema if not exists eprocure_p1")
for f in sorted(glob.glob("results/*.csv")):
    rows = list(csv.reader(open(f)))
    head, body = rows[0], rows[1:]
    cls = [i for i, h in enumerate(head) if h in ("class", "class_a", "class_b")]
    kept = [r for r in body if all(r[i] in OK for i in cls)] if f.endswith("_named.csv") else body
    name = re.sub(r"_named$", "", os.path.basename(f)[:-4])
    cols = ", ".join(f'"{h}" {ptype([r[i] for r in kept])}' for i, h in enumerate(head))
    buf = io.StringIO(); csv.writer(buf).writerows(kept)
    psql(f'drop table if exists eprocure_p1.{name}; create table eprocure_p1.{name} ({cols})')
    psql(f"\\copy eprocure_p1.{name} from stdin csv", buf.getvalue())
    print(f"{name}: {len(kept)} of {len(body)} rows")
