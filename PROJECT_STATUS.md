# Release checkpoint

Target v0.1.0, Ubuntu 24.04 x86-64. The source checkout is authoritative.
Local qualification completed with the locked toolchain.

| Command | Evidence |
|---|---|
| bash scripts/verify.sh | Formatting, dev warnings, Dune tests, release build, SHA256 and fresh package CLI and HTTP smoke passed |
| node --check web/app.js | Passed on Windows with Node, separately from WSL |
| node scripts/browser.cjs | Installed Chrome passed both viewports, controls, diagnostics and examples |
| dune exec --profile release ./bench.exe | Expected output verified on all three inputs, raw data in docs |
| python3 scripts/chart.py | Regenerated chart and medians |

A browser regression caught Pause disabled before the first timer was set.
The corrected suite passed. The debugger replays a bounded prefix. See README
for limits. No other native platforms are qualified.

Release gate: compare the exact main SHA against [Verify](https://github.com/TahaKlai/AtlasLang/actions/workflows/verify.yml).
Only after success, check for unused v0.1.0, publish the archive and SHA256SUMS,
download both and run bash scripts/smoke.sh on the download directory.
The [release list](https://github.com/TahaKlai/AtlasLang/releases) is authoritative
for publication status. Keep future measurements separate from timing gates.

PowerShell launcher regression verified. Repeat start reported the active URL, repeat stop succeeded and an unrelated test listener retained its port. Reran bash scripts/verify.sh successfully.
