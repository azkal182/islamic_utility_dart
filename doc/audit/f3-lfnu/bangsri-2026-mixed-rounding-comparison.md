# LFNU Bangsri 2026 — mixed-rounding comparison

- Days: 365
- Rule: round up all events except Terbit, which uses nearest-minute rounding; exact minute values remain unchanged.
- Delta: rounded engine minus NU Online PDF, in seconds; positive means later.
- The engine used the LFNU preset, including its configured Ramadan Maghrib +1 minute.
- PDF values are minute-only; this is a schedule parity check, not a second-precision source validation.
- Source schedule date is assumed to be the event occurrence date; midnight rollover is not independently specified.

| Jadwal | Hari tidak cocok | Selisih absolut terbesar | Tanggal | Engine | PDF | Cocok persis |
|---|---:|---:|---|---|---|---:|
| Imsak | 5/365 | 60 dtk | 2026-02-15 | 2026-02-15 04:13 | 04:12 | 360/365 |
| Subuh | 5/365 | 60 dtk | 2026-02-15 | 2026-02-15 04:23 | 04:22 | 360/365 |
| Terbit | 0/365 | 0 dtk | 2026-01-01 | 2026-01-01 05:24 | 05:24 | 365/365 |
| Dhuha | 9/365 | 60 dtk | 2026-01-14 | 2026-01-14 05:56 | 05:55 | 356/365 |
| Zuhur | 5/365 | 60 dtk | 2026-01-29 | 2026-01-29 11:52 | 11:51 | 360/365 |
| Asar | 30/365 | 60 dtk | 2026-01-09 | 2026-01-09 15:10 | 15:11 | 335/365 |
| Maghrib | 5/365 | 60 dtk | 2026-02-02 | 2026-02-02 18:04 | 18:03 | 360/365 |
| Isya | 5/365 | 60 dtk | 2026-02-22 | 2026-02-22 19:10 | 19:09 | 360/365 |

## Rentang selisih bertanda

| Jadwal | Paling awal | Paling akhir |
|---|---:|---:|
| Imsak | 0 dtk | +60 dtk |
| Subuh | 0 dtk | +60 dtk |
| Terbit | 0 dtk | +0 dtk |
| Dhuha | 0 dtk | +60 dtk |
| Zuhur | 0 dtk | +60 dtk |
| Asar | -60 dtk | +60 dtk |
| Maghrib | 0 dtk | +60 dtk |
| Isya | 0 dtk | +60 dtk |
