# Documentation Index

Versi 3.0.0 sedang disiapkan dan belum diterbitkan. Untuk perilaku API terkini, prioritaskan
`00`, `01`, `04`, `05`, `06`, `11`, dan `18`. Dokumen fase `16`–`22` dan
subdokumen rumus historis menyimpan hasil pada saat pengujian; angka dan
pernyataan statusnya tidak otomatis menggambarkan kandidat terbaru.
Arsip hasil `doc/audit/`, `test/` (termasuk dataset), dan `scripts/` tersedia
di [repositori sumber](https://github.com/azkal182/islamic_utility_dart) dan
tidak disertakan dalam paket pub. Laporan fase di bawah dapat merujuk ke file
tersebut; untuk mereproduksi pengujian gunakan checkout repositori.

- `doc/00-overview.md`
- `doc/01-public-api-spec.md`
- `doc/02-calculation-core-spec.md`
- `doc/03-astronomical-formulas.md` ← **Index utama engine astronomi**
  - `doc/03a-math-utilities.md`
  - `doc/03b-julian-date.md`
  - `doc/03c-solar-position.md`
  - `doc/03d-nutation-obliquity.md`
  - `doc/03e-transit-hour-angle.md`
  - `doc/03f-solar-time-class.md`
  - `doc/03g-seasonal-adjustment.md`
  - `doc/03h-prayer-times-pipeline.md`
- `doc/04-calculation-parameters.md`
- `doc/05-timezone-and-datetime-contract.md`
- `doc/06-next-prayer-boundary-spec.md`
- `doc/07-test-parity-strategy.md`
- `doc/08-modular-architecture-for-v2.md`
- `doc/09-implementation-roadmap.md`
- `doc/10-folder-structure-and-maintenance.md`
- `doc/11-api-reference.md` ← bilingual user implementation guide
- `doc/12-faq-troubleshooting.md` ← bilingual FAQ and troubleshooting guide
- `doc/13-hijri-integration-guide.md` ← bilingual Hijri integration guide
- `doc/14-hijri-migration-package-plan.md` ← historical Hijri migration plan
- `doc/15-prayer-parity-matrix.md` ← historical parity matrix
- `doc/16-prayer-engine-accuracy-plan.md` ← prayer engine accuracy plan (Phases 1–5)
- `doc/17-f1-migration.md` ← F1 prayer engine migration notes
- `doc/18-f2-time-contract.md` ← F2 time & fallback contract
- `doc/19-f3-validation.md` ← F3 validation, fixtures & gates
- `doc/20-f4-experiments.md` ← F4 solver, topocentric model & migration
- `doc/21-f5-investigation.md` ← F5 LFNU investigation & VSOP87D candidate validation
- `doc/22-f6-nu-parity-investigation.md` ← NU schedule parity investigation on F5 baseline (not full global F6 audit)
- `doc/23-rc-preparation.md` ← preparation for 3.0.0 and outstanding checks
- `doc/24-hijri-cache-migration.md` ← Flutter cache usage and migration
- `doc/25-pre-release-audit.md` ← audit kandidat dan pemeriksaan yang masih terbuka
- `doc/backend/README.md` ← backend API spec (anchor-first Hijri service)

Urutan baca yang direkomendasikan:

1. Overview
2. Public API
3. Core Calculation
4. **Astronomical Engine** (03 + 03a–03h) ← mulai dari sini untuk memahami engine
5. Parameters
6. Timezone Contract
7. Boundary Spec
8. Test Strategy
9. Modular Architecture
10. Roadmap
11. Folder Structure
12. API Reference (User Guide)
13. FAQ & Troubleshooting
14. Hijri Integration Guide
15. Backend API Spec (Hijri Adjustment)
