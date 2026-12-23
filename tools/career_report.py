#!/usr/bin/env python3
"""Validate raw career rows and regenerate #108 tables. Python 3.10+."""
import argparse
import collections
import gzip
import json
import math
import random
import statistics as stats
from pathlib import Path

POLICIES = ("never", "on_cooldown", "timed")
BANDS = ((1, 3), (4, 10), (11, 20), (21, 35), (36, 50))
DIFF = ("normal", "hard", "insane")
LABELS = ("normal hard insane hard32 insane32 hard100 insane100 spread weapons hull "
          "abilities salvage tools baseline focused shielded engine bounty overclock archive endless").split()
SHIPS = "vanguard kestrel bulwark wraith arcwing haven lancer".split()
MUTATIONS = set("piercing_pulse ricochet_pulse split_seeker breach_seeker arc_reactor grounding_arc refracting_lance capacitor_lance".split())
RANKS, COST = 214, 31437


def require(ok, message):
    if not ok:
        raise ValueError(message)


def compress(path, data):
    path.write_bytes(gzip.compress((json.dumps(data, separators=(',', ':'), sort_keys=True)+'\n').encode(), mtime=0))


def load(source):
    if source.is_file():
        return json.loads(gzip.decompress(source.read_bytes()))
    data = {"attempts": [], "tutorial": [], "exits": []}
    for path in sorted(source.glob("*.log")):
        for line in path.read_text().splitlines():
            require(not line.startswith(("ERROR:", "SCRIPT ERROR:")), str(path))
            for prefix, dest in [('ROW ', 'attempts'), ('TUTOR ', 'tutorial'), ('EXIT ', 'exits')]:
                if line.startswith(prefix):
                    data[dest].append(json.loads(line[len(prefix):]))
    return data


def validate(data):
    rows = data["attempts"]
    natural = [r for r in rows if "cohort" in r]
    synthetic = [r for r in rows if "probe" in r]
    require(len(rows) == 1794 and len(natural) == 1500 and len(synthetic) == 294, "incomplete study")
    require(len(data['tutorial']) == 30, "missing tutorials")
    for policy in POLICIES:
        for i in range(10):
            expect = [policy, i, 30417, 15, 7, 8]
            require(sum(t[:6] == expect for t in data['tutorial']) == 1, f"tutorial {expect}")
            career = sorted((r for r in natural if r["policy"] == policy and r["cohort"] == i), key=lambda r:r['run'])
            require(len(career) == 50, f"{policy} {i}")
            gross, spent, ranks, first, dry = 15, 7, 1, 0, 0
            for n, r in enumerate(career, 1):
                require(r['run'] == n and r['seed'] == 810000+(1000+50*i+n)*7919, "unmatched seed")
                require(r['ship'] == 'vanguard' and r['difficulty'] == ('normal' if not first else DIFF[(n-first-1)%3]), "policy")
                require(policy != 'never' or r['casts'] == 0, "unexpected manual ability")
                gross += r['earned']
                spent += sum(cost for _, cost in r['purchases'])
                ranks += len(r['purchases'])
                if not first and r['won']:
                    first = n
                dry = dry+1 if not r['purchases'] and ranks < RANKS else 0
                require((spent, gross-spent, ranks, first, dry) == (r['spent'], r['bank'], r['ranks'], r['first'], r['dry']), 'ledger')
                require(bool(r['affordable']) == bool(r['purchases']) and 0 <= spent <= COST, 'price')
    keys = {(r['ship'], r['seed'], r['probe']) for r in synthetic}
    require(keys == {(s, 810000+j*7919, label) for s in SHIPS for j in [2001,2002] for label in LABELS}, "probe coverage")
    for r in rows:
        require(r['status'] in ['dead','won','timeout','fault'], 'status')
        require(r['status'] != 'fault' and r['won'] == (r['status']=='won'), 'flight failed')
        require(r['checkpoints'] == r['clears'], 'checkpoint')
        require(sum(r['picks'].values()) == r['drafts'] and all(n <= r['offers'][k] for k,n in r['picks'].items()),'selection')
    exits = data['exits']
    require(len(exits) == 63 and {(r['ship'],r['difficulty'],r['at']) for r in exits} ==
            {(s,d,t) for s in SHIPS for d in DIFF for t in (15,45,90)}, 'loss probes')
    return natural, synthetic


def ratio(a, b):
    return round(a/b, 4) if b else None


def avg(nums):
    nums = list(nums)
    return round(stats.mean(nums), 3) if nums else None


def summary(rows, details=False):
    rows = list(rows)
    def count(f):
        return sum(bool(f(r)) for r in rows)
    def total(field):
        return sum(r[field] for r in rows)
    def tally(field):
        result = collections.Counter()
        for r in rows:
            result.update(r[field])
        return result
    minutes = total('seconds')/60
    offers, picks, engines = map(tally, ['offers','picks','engines'])
    n = len(rows)
    out = dict(n=n, wins=total('won'), clears=avg(r['clears'] for r in rows), minutes=round(minutes,2),
               earned=total('earned'), cpm=ratio(total('earned'),minutes), level=avg(r['level'] for r in rows),
               timeouts=count(lambda r:r['status']=='timeout'), faults=count(lambda r:r['status']=='fault'),
               defeats=count(lambda r:r['status']=='dead'), boss_deaths=count(lambda r:r['status']=='dead' and r['boss']),
               reached_boss=count(lambda r:r['clears']>0 or r['boss']), drafts=total('drafts'),
               dpm=ratio(total('drafts'),minutes), repeated=total('repeated'), adjacent=total('adjacent'),
               offer_count=offers.total(), lab=sum(len(r['lab']) for r in rows),
               mutation_cards=sum(offers[k] for k in MUTATIONS), mutated=count(lambda r:r['mutations']),
               fusion_prompts=sum(sum(r['fusion'].values()) for r in rows), fused=count(lambda r:r['fusion']),
               procs=engines.total(), engine_runs=count(lambda r:any(r['engines'].values())),
               unique_bars=len({tuple(sorted(r['slots'])) for r in rows}), checkpoints=total("checkpoints"))
    if rows and "auto_matches" in rows[0]:
        out["same_pick_auto_opportunities"] = total("auto_matches")
    out['wave_deaths'] = out['defeats'] - out['boss_deaths']
    out['worlds'] = []
    for w in range(1,5):
        entered = count(lambda r:r['stage']>=w)
        died = count(lambda r:r['stage']==w and r['status']=='dead')
        out['worlds'].append(dict(entered=entered, died=died, cleared=count(lambda r:r['clears']>=w),
                                  failure=ratio(died,entered), boss=count(lambda r:r['stage']==w and r['status']=='dead' and r['boss'])))
    if n and 'run' in rows[0]:
        out.update(first=count(lambda r:r['first']==r['run']), repeats=count(lambda r:r['won'] and r['first']!=r['run']),
                   affordable=avg(r['affordable'] for r in rows), bought=sum(len(r['purchases']) for r in rows),
                   bought_runs=count(lambda r:r['purchases']), dry=max(r['dry'] for r in rows),
                   ranks=avg(r['ranks'] for r in rows), paid_pct=avg(100*r['spent']/COST for r in rows),
                   maxed=count(lambda r:r['ranks']==RANKS), unlocked=sum(len(r['unlocked']) for r in rows))
    if details:
        out['cards'] = {k:[offers[k], picks[k],ratio(picks[k],offers[k])] for k in sorted(offers)}
        out['engine_outcomes'] = {k:[engines[k],count(lambda r:r['engines'][k]),count(lambda r:r['engines'][k] and r['won'])] for k in engines}
        out['fusion_offers'] = tally('fusion')
        out['lab_offers'] = tally('lab')
        out['mutation_outcomes'] = {k:[count(lambda r:k in r['mutations']), count(lambda r:k in r['mutations'] and r['won'])] for k in MUTATIONS}
    return out


def career_line(c):
    def first(f):
        return next((r['run'] for r in c if f(r)), None)
    return dict(cohort=c[0]['cohort'], boss=first(lambda r:r['clears'] or r['boss']),
                worlds=[first(lambda r:r['clears']>=w and r['status']!='timeout') for w in range(1,5)],
                win=first(lambda r:r['won']), p32=first(lambda r:r['spent']>=COST*.32),
                full=first(lambda r:r['ranks']==RANKS), dry=max(r['dry'] for r in c), spent=c[-1]['spent'],
                wins=sum(r['won'] for r in c), ranks=c[-1]['ranks'], bank=c[-1]['bank'])


def report(data):
    natural, probes = validate(data)
    result = {}
    for policy in POLICIES:
        rows = [r for r in natural if r['policy']==policy]
        careers = [career_line(sorted([r for r in rows if r['cohort']==i], key=lambda r:r['run'])) for i in range(10)]
        result[policy] = dict(all=summary(rows,True), careers=careers, winless=sum(c['win'] is None for c in careers),
            bands={f"{lo}-{hi}":summary((r for r in rows if lo<=r['run']<=hi),True) for lo,hi in BANDS},
            post={d:summary(r for r in rows if r['first'] and r['run']>r['first'] and r['difficulty']==d) for d in DIFF},
            salvage={k:summary(r for r in rows if bool(r['picks'].get('salvage'))==v and r['difficulty']=='normal')
                     for k,v in [('selected',True),('other',False)]})
    result['probes'] = {}
    for label in LABELS:
        cells = [r for r in probes if r['probe']==label]
        stats_row = summary(cells,True)
        stats_row.update(spent=avg(r['spent'] for r in cells), by_ship={s:summary(r for r in cells if r['ship']==s) for s in SHIPS})
        if label in ['archive','endless']:
            stats_row['entrants'] = summary(r for r in cells if r['entered'])
            stats_row['extension_clears'] = [sum(r['clears']>=w for r in cells) for w in range(5,11)]
        result['probes'][label] = stats_row
    result['exit_rates'] = {}
    for d in DIFF:
        for t in (15,45,90):
            cells = [r for r in data['exits'] if r['difficulty']==d and r['at']==t]
            result['exit_rates'][d+str(t)] = dict(n=len(cells),natural=sum(r['natural'] for r in cells),
                earned=sum(r['earned'] for r in cells),cpm=ratio(60*sum(r['earned'] for r in cells),sum(r['seconds'] for r in cells)))
    return result


def paired(before, after):
    rng = random.Random(108)
    def interval(a,b):
        differences = [y-x for x,y in zip(a,b,strict=True)]
        boot = sorted(sum(rng.choices(differences,k=10))/10 for _ in range(10000))
        return [avg(differences),round(boot[249],2),round(boot[9749],2)]
    return {p:{field:interval(*[[c[field] for c in report[p]['careers']] for report in (before,after)])
               for field in ['wins','spent','ranks','dry']} for p in POLICIES}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('before',type=Path)
    parser.add_argument('after',type=Path)
    parser.add_argument('dest',type=Path)
    args=parser.parse_args()
    args.dest.mkdir(parents=True,exist_ok=True)
    result={}
    for name in ['before','after']:
        data=load(getattr(args,name))
        result[name]=report(data)
        compress(args.dest/(name+'.json.gz'),data)
    result['paired_delta']=paired(result['before'],result['after'])
    compress(args.dest/'results.json.gz',result)
    for name in ['before','after']:
        for p in POLICIES:
            print(name,p,result[name][p]['winless'],'winless',result[name][p]['all']['wins'],'wins')
    print(result['paired_delta'])


if __name__=='__main__':
    main()
