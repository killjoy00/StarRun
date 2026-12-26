"""Summarize matched natural campaigns. Signatures overlap and do not imply causation."""
import collections
import json
import math
from pathlib import Path
import sys


def signatures(r):
    """Require repeated output from the relevant mechanic, beyond ownership."""
    u = collections.Counter(r["uses"])
    s = r["study"]
    d = collections.Counter(s["damage"])
    return {
        "Manufactured missiles": u["foundry"] >= 40 and d["foundry"] > 1000,
        "Kill-fed barrages": u["broadside"] >= 60 and d["broadside"] > 1000,
        "Drone missile relay": u["uplink"] >= 20 and d["uplink"] > 500,
        "Shield overflow": u["capacitor_bank"] >= 40 and d["capacitor_bank"] > 2000,
        "Healing into offense": u["relay"] >= 100 and d["resonance"] + d["capacitor_bank"] > 1000,
        "Shield retaliation": u["rebound"] >= 20 and d["rebound"] > 500,
        "Beam recharge": u["resonance"] >= 40 and d["resonance"] > 2000,
        "Captured fleet": s["peak_captured"] >= 2 and d["engine_hijacker"] > 500,
        "Disabled recruits": u["parasite"] >= 15 and d["parasite"] > 500,
        "Carrier sorties": u["carrier_link"] >= 30 and d["carrier_link"] > 1000,
        "Kill-fed assembly": u["assembly"] >= 20 and d["assembly"] > 1000,
        "Drone minefield": u["recycler"] >= 10 and d["recycler"] > 500,
        "Cloned guns": u["echo"] >= 10 and d["echo"] > 2000,
        "Counterfire screen": u["screen"] >= 20 and u["dynamo"] + u["foundry"] >= 20,
        "Disruption blasts": u["ice"] >= 20 and d["ice"] > 500,
        "Gravity chain": u["gravity_well"] >= 50 and d["chain"] > 2000,
        "Missile splash": u["volatile"] >= 50 and d["volatile"] > 1000,
        "Arc cast cycle": u["induction"] >= 50 and u["starlight"] + u["echo"] >= 20,
        "Pulse mining": u["pulse_mine"] >= 25 and d["pulse_mine"] > 1000,
        "Stolen weapons": u["mirror"] >= 2 and d["mirror"] > 300,
    }


def quantiles(values):
    values = sorted(values)
    return [round(values[math.floor(q*(len(values)-1))], 2) for q in (0, .1, .5, .9, 1)] if values else []


def summarize(rows):
    pairs = collections.defaultdict(dict)
    for r in rows:
        assert r["status"] in ("dead", "won") and len(r["study"]["boss"]) == r["clears"]
        assert all(t>=0 for t in r["study"]["boss"])
        key = tuple(r[k] for k in ("seed","ship","share","policy","route"))
        assert r["style"] not in pairs[key]
        pairs[key][r["style"]] = r
    assert len(pairs)==1000 and all(set(v)=={"ordinary","adaptive"} for v in pairs.values())
    for style in ("ordinary","adaptive"):
        group = [p[style] for p in pairs.values()]
        for policy in ("all","timed","on_cooldown","never"):
            for share in (0,8,32,100):
                sample = [r for r in group if r["share"]==share and policy in ("all",r["policy"])]
                print(style,policy,share,len(sample),"wins",sum(r["won"] for r in sample),"W1",sum(r["clears"]>0 for r in sample))
        for i in range(4):
            times = [r["study"]["boss"][i] for r in group if r["clears"]>i]
            print(style,"W",i+1,"boss seconds, cleared only",len(times),quantiles(times),"<=8s",sum(t<=8 for t in times))
        for k in ("peak_fleet","peak_captured","peak_seekers","peak_ammo","peak_mines"):
            print(style,k,quantiles([r["study"][k] for r in group]))
    print("Matched wins gained/lost",*[sum(p[a]["won"] and not p[b]["won"] for p in pairs.values()) for a,b in (("adaptive","ordinary"),("ordinary","adaptive"))])
    choices = [c for r in group for c in r["study"]["choices"]]
    for source in ("draft","prototype","merchant","elite"):
        seen = [c for c in choices if c[1]==source]
        print(source,len(seen),"accepted",sum(c[-1] for c in seen))
        assert any(c[-1] for c in seen)
    print("Runs offered/accepting a new direction",*[sum(r["study"][k]>0 for r in group) for k in ("directions","turns")])
    for part in sorted({k for r in group for k in r["tech"]}):
        subset = [r for r in group if part in r["tech"]]
        solo = [r for r in subset if len(r["tech"])==1]
        print(part,len(subset),"triggered",sum(r["uses"].get(part,0)>0 for r in subset) if part!="reactor" else "passive","solo samples",len(solo),"direct damage share %",quantiles([100*r["study"]["damage"].get(part,0)/max(1,sum(r["study"]["damage"].values())) for r in subset]))
    examples = collections.defaultdict(list)
    for r in group:
        for k,v in signatures(r).items():
            if v: examples[k].append(r)
    for k,flights in sorted(examples.items()):
        wins = [r for r in flights if r["won"]]
        print(k,len(flights),"wins",len(wins),"example",min(r["seed"] for r in (wins or flights)))
    assert sum(len(v)>=3 for v in examples.values())>=15


if __name__ == "__main__":
    summarize([json.loads(line[4:]) for path in sys.argv[1:] for line in Path(path).read_text().splitlines() if line.startswith("ROW ")])
