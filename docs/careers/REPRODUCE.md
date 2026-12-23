# Reproducing the mobile studies

Use the repository root on Linux with Bash and Python 3.10 or newer. Use a fresh temporary directory for every study. The generated exports and device tools are unnecessary.

## Evidence revisions

| Purpose | Commit | Actions |
| --- | --- | --- |
| Integrated main, including combat and audio | `0c7c5f00a3333e55b09091f10c3ab5f3a1be80f1` | [Main](https://github.com/killjoy00/StarRun/commit/0c7c5f00a3333e55b09091f10c3ab5f3a1be80f1) |
| Before, same runtime with research harness | `011b636af6840ba40c13f1456d65be29e9d08f79` | [30 careers + 14 probe workers](https://github.com/killjoy00/StarRun/actions/runs/51405604057) |
| After, paired campaign rerun | `51433bcb4393025768208e461b7c0955b187b960` | [Same seeds and policies](https://github.com/killjoy00/StarRun/actions/runs/51411663127) |
| Implementation head | `06df070b216be727109e0e810b13a34e240d7365` | [PR 113](https://github.com/killjoy00/StarRun/pull/113) · [Full checkpoint research](https://github.com/killjoy00/StarRun/actions/runs/51414530258) |

The squash merge on main is `1f7685399393fe9ded0fb8b0ca58a9dc50e7d54e`. After the paired rerun started, the Gauntlet Bulwark refit gained the missing shield refill and a regression at each gate. The final commit requests the checkpoint study. Neither edit runs in the career harness.

## Verify the archived data

Run this on the evidence revision. The validator checks tutorial uniqueness, complete seed and probe sets, purchases, balances, rank totals, difficulty rotation, victories, draft choices, restores and exit probes. Compare decoded JSON to allow differences in gzip implementations.

```bash
set -euo pipefail
out=$(mktemp -d)
python3 tools/career_report.py docs/careers/{before,after}.json.gz "$out"
for name in before after results; do
  cmp <(gzip -dc "$out/$name.json.gz") <(gzip -dc "docs/careers/$name.json.gz")
done
```

In `before.json.gz` and `after.json.gz`, filter `attempts` by the presence of `cohort` for earned careers or `probe` for synthetic loadouts. Join by policy, cohort and attempt (`run`), or by ship, seed and probe. `tutorial` stores policy, cohort, seed, reward, Hull cost, balance and seconds in that order. `exits` contains the forced-loss interventions. `results.json.gz` contains policy, band, post-victory and probe summaries plus paired bootstrap intervals. Card tuples contain offers, selections and selections per offer. Engine tuples contain triggers, flights triggering and wins among those flights. Mutation outcomes count flights with the mutation and victories among them. Lab opportunities and prompts are separate from card offers.

## Run headless regressions

```bash
set -euo pipefail
tools/install-godot.sh
export PATH="${RUNNER_TEMP:-/tmp}/starrun-godot-4.6.3:$PATH"
export XDG_DATA_HOME=$(mktemp -d)
godot --headless --editor --import --quit
bash tools/test-events.sh
for name in gauntlet event_layout event_recovery career_guards ship_signatures meta_progress first_flight ui_smoke run; do
  godot --headless --script "tests/$name.gd"
done
for i in 0 1 2 3; do
  godot --headless --script tests/weekly_probe.gd -- "$i"
done
```

## Repeat the career measurement

Use the installed engine above. The following is intentionally expensive. Actions runs independent cohorts in parallel via **Matched mobile careers**. Invoke manually on the study revision, or deliberately update the career request file on the development branch. Ordinary PR pushes do not start the study. The request for **Full destination and Archive checkpoint research** is independent. Its manual `all` suite runs `tests/checkpoint_expeditions.gd` with the matrix in [checkpoint-expeditions.yml](../../.github/workflows/checkpoint-expeditions.yml).

```bash
set -euo pipefail
work=$(mktemp -d)
git fetch origin refs/pull/113/head
git worktree add --detach "$work/before" 011b636af6840ba40c13f1456d65be29e9d08f79
git worktree add --detach "$work/after" 51433bcb4393025768208e461b7c0955b187b960
cp "$work/after/tests/early_exit.gd" "$work/before/tests/"
for rev in before after; do
  (
    cd "$work/$rev"
    export XDG_DATA_HOME=$(mktemp -d)
    godot --headless --editor --import --quit
    godot --headless --script tests/early_exit.gd |& tee early.log
    for policy in never on_cooldown timed; do
      for i in {0..9}; do
        bash tools/measure-career.sh "$policy" "$i" 50
      done
    done
    for ship in {0..6}; do
      for rep in 0 1; do
        bash tools/measure-career.sh probe "$ship" "$rep"
      done
    done
  )
done
python3 tools/career_report.py "$work/before" "$work/after" "$work/results"
```

Alternatively, extract each Actions `study` ZIP into a separate directory. Keep its `revision.txt`, prefix lines of `attempts.jsonl` with `ROW ` and `tutorial.jsonl` with `TUTOR ` into a single .log file in that directory, then add the local early.log. The forced losses and the weekly traces run separately from the career workflow.

## Difficulty experiment

The checked-in configuration uses offsets 20 and 24, four seeds per chunk. Use the PR ready-for-review run or set eight seeds and two chunks in the manual workflow. These are independent World 1 launches with the existing adaptive route policy.

```bash
set -euo pipefail
logs=$(mktemp -d)
for ship in vanguard kestrel bulwark wraith arcwing haven lancer; do
  for level in none p32 max; do
    for chunk in 0 1; do
      godot --headless --script tests/balance_matrix.gd -- \
        --seeds=4 --seed-offset=$((20+4*chunk)) --ship="$ship" \
        --difficulty=normal --strategy=timed --hangar="$level" --start-world=1 \
        --spawn=1,1,1,1 --health=1,1,1,1 --damage=1,1,1,1 --trace --density \
        |& tee "$logs/exp-$level-$ship-$chunk.log"
    done
  done
done
python3 tools/difficulty_summary.py "$logs"/*.log
```

## Additional raw traces

`archive.json.gz` and `routes.json.gz` are arrays of the original CHECKPOINT_RUN records from all 58 jobs, ordered by worker filename and then seed. The seed formula uses offsets 431–438. The Archive sample covers Vanguard, Bulwark, Haven and Arcwing at p32 and max with both ability policies. Routes cover all seven ships at p8, p32 and max. Controls and continued branches share the same checkpoint. `difficulty.json.gz` contains the before and after CAMPAIGN_TRACE records from the two fleet experiments. Each has 168 distinct combinations of seed, ship and Hangar tier.

For the secondary timeout investigation run `python3 docs/careers/replay_timeouts.py` after the headless import. This builds a temporary copy of the study driver for each capped flight. It reconstructs the purchased ranks, omits rival history, raises the study limit and logs boss health at 150-second intervals (−1 before spawn). Compare the first AT_CAP line in World 4 with the original row. The archived [diagnostic results](timeouts.jsonl) keep the first cap observation and final RESOLUTION record per seed. The temporary profile uses artificial funding and no diagnostic settlement enters an earned career.
