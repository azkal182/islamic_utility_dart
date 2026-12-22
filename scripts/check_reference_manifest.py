#!/usr/bin/env python3
"""Record or verify SHA-256 hashes of the checked-in reference fixtures."""

import argparse
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
REFERENCE = ROOT / "test" / "data" / "reference"
MANIFEST = REFERENCE / "sha256-manifest.json"
RAW_FILES = {
    "test/data/reference/lfnu/jepara-2026-2027/ISLAMIC_UTILITY_NU_BENCHMARK_PARAMETERS.md",
    "test/data/reference/lfnu/jepara-2026-2027/nu_jepara_prayer_times_2026-10_to_2027-12.csv",
    "test/data/reference/lfnu/jepara-2026-2027/nu_jepara_prayer_times_2026-10_to_2027-12.json",
}


def collect():
    result = {}
    for path in sorted(REFERENCE.rglob("*")):
        if path.is_file() and path != MANIFEST:
            relative = path.relative_to(ROOT).as_posix()
            contents = path.read_bytes()
            # Git normalizes text on different OS checkouts. Preserve binary
            # files and the three supplied files exactly; canonicalize other
            # textual fixtures to LF so a valid Windows checkout matches CI.
            regional = relative.startswith("test/data/reference/lfnu/indonesia-regional-2026-2027/")
            if relative not in RAW_FILES and not regional and path.suffix.lower() not in {".pdf", ".gz"}:
                contents = contents.replace(b"\r\n", b"\n")
            result[relative] = hashlib.sha256(contents).hexdigest()
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="write a new manifest after reviewing fixture changes")
    args = parser.parse_args()
    actual = collect()
    if args.write:
        MANIFEST.write_text(json.dumps({"algorithm": "sha256", "convention": "Raw bytes for PDF, gzip, the three supplied Jepara files and the regional Indonesia dataset; CRLF normalized to LF for other text.", "files": actual}, indent=2) + "\n", encoding="utf-8")
        print(f"Wrote manifest for {len(actual)} reference files")
        return
    expected = json.loads(MANIFEST.read_text(encoding="utf-8"))
    if expected.get("algorithm") != "sha256":
        raise SystemExit("Unsupported fixture hash algorithm")
    recorded = expected["files"]
    changed = sorted(k for k in actual.keys() & recorded.keys() if actual[k] != recorded[k])
    missing = sorted(recorded.keys() - actual.keys())
    added = sorted(actual.keys() - recorded.keys())
    if changed or missing or added:
        raise SystemExit(f"Reference manifest mismatch: changed={changed}, missing={missing}, unrecorded={added}")
    print(f"Verified {len(actual)} reference files")


if __name__ == "__main__":
    main()
