"""Replay the four capped loadouts separately. Run from the project root."""
import gzip
import json
from pathlib import Path
import subprocess
import tempfile


def diagnostic(version, row, attempts):
    # Recreate the loadout only. No rival history or career settlement carries
    # into this probe. The arbitrary wallet just funds the recorded ranks.
    previous = sorted((r for r in attempts if r.get('cohort') == row['cohort']
                       and r['policy'] == row['policy'] and r['run'] < row['run']),
                      key=lambda r: r['run'])
    buys = ['hull'] + [key for r in previous for key, _ in r['purchases']]
    script = Path('tests/careers.gd').read_text()
    start = script.index('var args :=')
    end = script.index('func _profile')
    driver = f'''var p:= _profile()
	p.cores=100000
	for id in {json.dumps(buys)}: _buy(p,id)
	p.runs={row['run']}
	var r := _flight(p,{row['seed']},"vanguard","{row['difficulty']}","{row['policy']}","baseline","repair","")
	print("RESOLUTION ",JSON.stringify(r))
	quit(0)
'''
    script = script[:start] + driver + script[end:]
    if version == 'before':
        script = script.replace('s.enable_merchant()', 's.income_version=0\n\ts.enable_merchant()')
    # Keep production code and the 900-second career study untouched.
    script = script.replace('range(limit*60*1000)', 'range(limit*60*2500)')
    marker = 'if s.time-s.stage_start > 900 and'
    assert script.count(marker) == 1
    return script.replace(marker, '''if s.stage == 4 and s.tick%9000 == 0:
			print("MONITOR ",s.time," ",s.time-s.stage_start," ",s._boss_core().get("hp",-1))
		if s.time-s.stage_start > 900 and s.time-s.stage_start <= 900+0.01667:
			print("AT_CAP ", s.time, " casts ",s.ability_uses," ",s.active_slots, " ", s.stage)
		if s.time-s.stage_start > 2400 and''')


def main():
    with tempfile.TemporaryDirectory() as work:
        for version in ['before', 'after']:
            with gzip.open(Path(__file__).with_name(version+'.json.gz')) as data:
                attempts = json.load(data)['attempts']
            for row in attempts:
                if row['status'] != 'timeout':
                    continue
                script = Path(work) / f"diag{row['seed']}.gd"
                script.write_text(diagnostic(version, row, attempts))
                print(version, row['seed'], 'expected at cap', row['seconds'],
                      row['casts'], row['slots'], flush=True)
                subprocess.run(['godot', '--headless', '--script', str(script)], check=True)


if __name__ == '__main__':
    main()
