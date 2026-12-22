"""Explore rounding and diagnostic second shifts using the F5 event export.

These are parity experiments, not verified NU rules or production settings.
The split was selected after baseline results were already seen.
"""
import csv
import hashlib
import json
from collections import defaultdict
from datetime import datetime, timedelta, timezone
from pathlib import Path

INPUT = Path('build/reference/nu-regional/details.csv')
OUTPUT = Path('build/reference/nu-regional/rounding_experiments.json')
TRAIN = {'kota-sabang', 'kota-pontianak', 'kab-tegal', 'kab-wonosobo'}
VALIDATION = {'kota-makassar', 'kota-kupang', 'kota-jayapura', 'kab-jayawijaya'}
OFFSETS = {}


def display(value, event, mode, shift=0, truncate=False):
    instant = datetime.fromisoformat(value.replace('Z', '+00:00'))
    if truncate:
        instant = instant.replace(microsecond=0)
    instant += timedelta(seconds=shift)
    local = instant.astimezone(timezone.utc)
    minute = local.replace(second=0, microsecond=0)
    remaining = local - minute
    if mode == 'up' or (mode == 'mixed' and event != 'sunrise'):
        if remaining > timedelta(0):
            minute += timedelta(minutes=1)
    elif remaining >= timedelta(seconds=30):
        minute += timedelta(minutes=1)
    return minute

def evaluate(rows, mode, shifts=None, truncate=False):
    shifts = shifts or {}
    groups = defaultdict(lambda: {
        'samples': 0, 'different': 0, 'early': 0, 'late': 0,
        'missing': 0, 'date_mismatches': 0, 'max_abs_minutes': 0,
    })
    for row in rows:
        event = row['event']
        keys = ('all', row['location'], 'event:' + event, 'partition:' + ('explore' if row['location'] in TRAIN else 'validation'))
        if not row['effective_utc']:
            for key in keys:
                groups[key]['samples'] += 1
                groups[key]['missing'] += 1
            continue
        actual = display(row['effective_utc'], event, mode, shifts.get(event, 0), truncate)
        # Source local clock and actual UTC use the offset encoded by the original
        # baseline comparison, avoiding a timezone conversion guessed from location.
        source = datetime.fromisoformat(row['source_utc'])
        delta = int((actual - source).total_seconds() / 60)
        for key in keys:
            g = groups[key]
            g['samples'] += 1
            g['different'] += delta != 0
            g['early'] += delta < 0
            g['late'] += delta > 0
            if row['location'] in OFFSETS:
                g['date_mismatches'] += (actual + OFFSETS[row['location']]).date().isoformat() != row['date']
            g['max_abs_minutes'] = max(g['max_abs_minutes'], abs(delta))
    return dict(groups)

def main():
    manifest = json.loads(Path('test/data/reference/lfnu/indonesia-regional-2026-2027/manifest.json').read_text(encoding='utf8'))
    for loc in manifest['locations']:
        offset = loc['utc_offset']
        sign = -1 if offset[0] == '-' else 1
        OFFSETS[loc['slug']] = timedelta(minutes=sign * (int(offset[1:3]) * 60 + int(offset[4:6])))
    with INPUT.open(encoding='utf8', newline='') as f:
        original = [r for r in csv.DictReader(f) if r['scenario'] == 'mixed']
    # Reconstruct source UTC from previously recorded displayed UTC and signed
    # date-aware difference, preserving midnight and location-specific offset.
    for row in original:
        if row['display_utc']:
            d = datetime.fromisoformat(row['display_utc'].replace('Z', '+00:00'))
            row['source_utc'] = (d - timedelta(minutes=float(row['error_minutes']))).isoformat()
    if set(r['location'] for r in original) != TRAIN | VALIDATION:
        raise ValueError('Unexpected location set')
    train = [r for r in original if r['location'] in TRAIN]
    groups = [('imsak', 'fajr'), ('sunrise',), ('duha',), ('dhuhr',), ('asr',), ('maghrib',), ('isha',)]
    shifts = {}
    candidates = {}
    for group in groups:
        subset = [r for r in train if r['event'] in group]
        scores = []
        for seconds in range(-30, 31):
            trial = {e: seconds for e in group}
            result = evaluate(subset, 'mixed', trial)['all']
            scores.append((result['different'] + result['missing'], abs(seconds), seconds))
        best = min(scores)
        shifts.update({e: best[2] for e in group})
        candidates['+'.join(group)] = {'shift_seconds': best[2], 'explore_mismatches': best[0]}
    scenarios = {
        'all_up': evaluate(original, 'up'),
        'mixed_full_precision': evaluate(original, 'mixed'),
        'mixed_whole_second_truncation': evaluate(original, 'mixed', truncate=True),
        'mixed_empirical_offsets_fit_explore': evaluate(original, 'mixed', shifts),
    }
    asr_path = Path('build/reference/nu-regional/asr_utc_midnight.csv')
    if asr_path.exists():
        with asr_path.open(encoding='utf8', newline='') as f:
            alternatives = {(r['location'], r['date']): r['asr_utc_midnight'] for r in csv.DictReader(f)}
        alt_rows = [dict(r) for r in original]
        for row in alt_rows:
            if row['event'] == 'asr':
                row['effective_utc'] = alternatives[(row['location'], row['date'])]
        combined_shifts = dict(shifts, asr=0)
        scenarios['all_up_midnight_asr'] = evaluate(alt_rows, 'up')
        scenarios['all_up_midnight_asr_and_empirical_offsets'] = evaluate(alt_rows, 'up', combined_shifts)
        scenarios['mixed_midnight_asr_and_empirical_offsets'] = evaluate(alt_rows, 'mixed', combined_shifts)
    report = {
        'input_sha256': hashlib.sha256(INPUT.read_bytes()).hexdigest(),
        'script_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
        'alternative_asr_sha256': hashlib.sha256(asr_path.read_bytes()).hexdigest() if asr_path.exists() else None,
        'split': {'explore_locations': sorted(TRAIN), 'validation_locations': sorted(VALIDATION), 'limitation': 'Split defined after baseline results inspected; not blind holdout.'},
        'calibration': {'grid_seconds': [-30, 30], 'step_seconds': 1, 'selection': 'minimise mismatches on exploration locations only; ties prefer smaller absolute shift', 'imsak_and_fajr_share_shift': True, 'diagnostic_only': True, 'parameters': candidates},
        'scenarios': scenarios,
    }
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(json.dumps(report, indent=2) + '\n', encoding='utf8')
    print(json.dumps({'calibration': candidates, 'summaries': {k: {p: v[p] for p in ('all', 'partition:explore', 'partition:validation')} for k, v in scenarios.items()}}, indent=2))

if __name__ == '__main__':
    main()
