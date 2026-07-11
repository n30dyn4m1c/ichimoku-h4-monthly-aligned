# Traceability: REQ → Function → Status

Status legend: **I** = implemented · **P** = partial · **D** = intentionally
deferred (with reason). All line references are to `IchimokuGoldH4.mq5`
v1.00; function names are stable even if lines drift.

## File 01 — Timeframe alignment

| REQ | Function / location | Status |
|---|---|---|
| REQ-1.1 | `g_tfs[]` order MN1→W1→D1→H4; `TF_COUNT=4` | I |
| REQ-1.2 | `OnInit()` builds `g_ich[MAX_SYMS][TF_COUNT]`; released in `OnDeinit()` | I |
| REQ-1.3 | `CheckAlign()` — close + chikou vs tenkan/kijun/cloud, returns ±1/0 | I |
| REQ-1.4 | `InpTenkan/InpKijun/InpSenkouB` shared across all four TFs | I |
| REQ-1.5 | `HTFContext()` — MN1/W1/D1 must share a non-zero direction | I |
| REQ-1.6 | H4 direction match deliberately NOT a separate precondition; each scenario imposes its own H4 structure (comment at `EvaluateEntry` stage 1) | I |
| REQ-1.7 | `OnInit()` history-depth warnings for MN1/W1 | I |
| REQ-1.8 | `CheckAlign()` returns 0 on `Bars() < need` or failed buffer reads | I |

## File 02 — Entry scenarios

| REQ | Function / location | Status |
|---|---|---|
| REQ-2.1 | `RejectionCandle()` — touch+close-back plus pin bar or engulfing, mirrored | I |
| REQ-2.2 | `RejectTouchBuffer`, `PinWickRatio`, `PinCloseZone` inputs | I |
| §4 S1 | `ScenS1()` / `S1CoreAt()` — transition-based (core at shift 1 true, shift 2 false) | I |
| §4 S2 | `ScenS2()` — above cloud + rejection at kijun | I |
| §4 S3 | `ScenS3()` — rejection at tenkan + `T>K` guard | I |
| §4 S4 | `ScenS4()` — cloud dip-and-reject or rejection at boundary; flat-SSB flag logged | I |
| §4 S5 | `ScenS5()` — prev close inside/beyond cloud, current close out | I |
| §4 S6 | `ApplyS6Overlay()` — magnet in [MinMagnetDistance, MaxMagnetDistance] becomes target (Q2.4: target only) | I |
| REQ-2.3 | `DetectScenario()` priority S1→S5→S2→S4→S3 | I |
| REQ-2.4 | `EnableS1..S5`, `EnableS6Overlay` inputs | I |
| REQ-2.5 | `EvaluateEntry()` early-returns while `g_state[s]!=0`; bar-gated triggers | I |
| REQ-2.6 | Fixed stage order in `EvaluateEntry()`; every abort logs stage + reason | I |
| REQ-2.7 | Stage 1 uses `HTFContext()`; file-10 obstacle checks apply independently (REQ-10.18) | I |
| REQ-2.8 | `VerboseScenarioLog` — all detections logged incl. vetoed/outprioritized | I |

## File 03 — Exit conditions

| REQ | Function / location | Status |
|---|---|---|
| REQ-3.1 | `EvaluateExitsH4/D1()` early-return when flat | I |
| REQ-3.2 | `DoExit()` closes all magic-matched positions, resets state | I |
| Candidate 1 | `EvaluateExitsD1()` — Daily kijun cross (default ON) | I |
| Candidate 2 | `EvaluateExitsH4()` — H4 kijun cross (default OFF) | I |
| Candidate 3 | `EvaluateExitsH4()` — realignment loss (default OFF) | I |
| Candidate 4 | `EvaluateExitsH4/D1()` — cloud re-entry H4/D1 (default OFF) | I |
| Candidate 5 | `EvaluateExitsH4()` — chikou re-obstruction (default OFF) | I |
| Candidate 6 | `PlaceEntry()` — ATR hard stop as broker SL (`UseHardStop`, default ON) | I |
| Candidate 7 | `EvaluateExitsH4()` — max-hold bars (`MaxHoldH4Bars=0` disabled) | I |
| REQ-3.3 | Independent `g_lastH4Exit` / `g_lastD1Exit` bar gates | I |
| REQ-3.4 | All exit thresholds are inputs | I |
| REQ-3.5 | `DoExit()` alert states symbol, direction, rule | I |
| REQ-3.6 | `InpMagic` filter in `DoExit()`/`SyncStateSym()`; set on `trade` in `OnInit()` | I |

## File 04 — Risk / sizing

| REQ | Function / location | Status |
|---|---|---|
| REQ-4.1 | `GetSizing()` + `ParseEquityTiers()`; fixed default per Q4.1 | I |
| REQ-4.2 | `trade.SetExpertMagicNumber(InpMagic)` in `OnInit()` before any order | I |
| REQ-4.3 | SL from hard-stop backstop, TP only under `UseHardTP` — consistent with exit engine | I |
| REQ-4.4 | `PlaceEntry()` sets state open when ≥1 order of the batch fills | I |

## File 05 — State / gating / restart

| REQ | Function / location | Status |
|---|---|---|
| REQ-5.1/5.2 | `ProcessSymbol()` H4 entry gate via stored `iTime` per symbol | I |
| REQ-5.3 | Separate `g_lastD1Exit` gate for Daily-governed exits | I |
| REQ-5.4 | `g_state[]` + `SyncStateSym()` keep state in sync with positions | I |
| REQ-5.5 | S1 transition state re-derived from history (`S1CoreAt` at shift 2) — no extra stored variable needed | I |
| REQ-5.6 | `SyncStateSym()` at `OnInit` and on every new H4/D1 bar | I |
| REQ-5.7 | Conservative restart: entry gate primed to current bar; recovered positions get scenario 0 + broker open time | I |
| REQ-5.8 | Symbol loop with independent per-symbol state everywhere | I |

## File 06 — Equity alert

| REQ | Function / location | Status |
|---|---|---|
| REQ-6.1 | `InitEquityBaseline()` — account-scoped global variable, reset input | I |
| REQ-6.2 | `EquityAlertCheck()` — day check, threshold, suggested withdrawal | I |
| REQ-6.3 | Once-per-calendar-day guard via `g_gvDay` global variable | I |
| REQ-6.4 | `Notify()` — `Alert()` + optional `SendNotification()` | I |
| REQ-6.5 | All five inputs present | I |
| REQ-6.6 | H4-gated from `ProcessSymbol()` (Q6.1) | I |

## File 07 — Symbols

| REQ | Function / location | Status |
|---|---|---|
| REQ-7.1/7.2 | `InpSymbols` input defaulting to `XAUUSD,GOLD,GOLDm#` | I |
| REQ-7.3 | Portable list; init warning when >1 variant active | I |
| REQ-7.4 | `ParseSymbols()` — split, trim, `SymbolSelect`, skip invalid | I |
| REQ-7.5 | `MAX_SYMS = 5` | I |
| REQ-7.6 | Independent per-symbol tracking of every valid variant | I |

## File 10 — Obstacles / targets / freedom

| REQ | Function / location | Status |
|---|---|---|
| REQ-10.1 | `BuildFlatRuns()` — tolerance, per-line min bars, scan depth | I |
| REQ-10.2 | `TenkanStretchOK()`; tenkan excluded from magnet scan | I |
| REQ-10.3 | `g_mag[][][]` map rebuilt per TF on own bar close (`UpdateCaches`) | I |
| REQ-10.4 | All four TFs scanned; H4/D1 feed target selection | I |
| REQ-10.5 | `ChikouFreeAt()` — margin interpretation, see CLAUDE.md note | I |
| REQ-10.6 | Stage 3 of `EvaluateEntry()` applies ChikouFree to every scenario | I |
| REQ-10.7/10.8 | `EvaluateObstacles()` nearest-obstacle distance vs `MinRoomToMove` / `ObstacleScanRange` | I |
| REQ-10.9 | Obstacle set: flat lines (all TFs), D1/W1/MN1 cloud boundaries, swings (H4/D1, HTF optional), near non-flat HTF kijun | I |
| REQ-10.10 | Veto weighting: MN1/W1 hard veto; D1 veto or `NearD1SizeFactor` cut; H4 target-or-veto by distance | I |
| REQ-10.11 | Stage-4 audit log: obstacle kind, TF, price, distance in ATR | I |
| REQ-10.12 | Target = nearest qualifying H4/D1 flat magnet or H4 swing, else open-ended | I |
| REQ-10.13 | `UseHardTP` input (default false, internal target only) | I |
| REQ-10.14 | `RebuildSwings()` strict fractal with `SwingStrength` side bars | I |
| REQ-10.15 | Prominence vs nearest equal-or-higher prior extreme, ≥ `SwingProminence`×ATR | I |
| REQ-10.16 | Closed bars only; `SwingScanDepth_H4/_D1` | I |
| REQ-10.17 | Consumed swings filtered during rebuild (close beyond by `SwingBreakBuffer`×ATR) | I |
| REQ-10.18 | Alignment and obstacle checks both applied independently (stages 1 and 4) | I |

## File 11 — Session timing

| REQ | Function / location | Status |
|---|---|---|
| REQ-11.1 | `ParseSessionHours()` + `SessionOK()` on the closed bar's open hour | I |
| REQ-11.2 | Close-of-session-bar moment (Q11.1 default); logged at init | I |
| REQ-11.3 | Broker-time hours, no TZ conversion; init log line | I |
| REQ-11.4 | Exits never pass through `SessionOK()` | I |
| REQ-11.5 | `UpdateCaches()` runs unconditionally in `ProcessSymbol()` | I |
| REQ-11.6 | `EnableSessionFilter` bypass; `SessionGateFirst` placement option | I |

## 2. MQL5 pitfall review

- **Series indexing**: all price/buffer access uses shift-based single-value
  reads (`iClose/iHigh/iLow/iTime`, `CopyBuffer(handle, buf, shift, 1, tmp)`)
  — no bulk arrays, so no `ArraySetAsSeries` direction traps.
- **Span buffer alignment**: the one genuinely unverifiable-offline risk.
  Convention documented at `CloudAtChart()`; runtime-switchable via
  `SpanBuffersPreShifted`. **Verify against the Data Window before trusting
  any signal.**
- **ATR division by zero**: `AtrH4()` returns 0 on failure; every consumer
  (`EvaluateEntry`, `RebuildSwings`, `EvaluateObstacles`, `ChikouFreeAt`,
  exits) checks `atr <= 0` and skips.
- **Missing history (REQ-1.8)**: `CheckAlign` degrades to 0; `LineAt`/
  `CloudAtChart` fail soft; init warns on shallow MN1/W1.
- **Restart paths (REQ-5.6/5.7)**: state resync at init + every H4/D1 bar;
  exit gates evaluate immediately after restart, entry gate waits one fresh
  H4 close; S1 transition recomputed from history so no stored flag can be
  stale.
- **Handle validity**: all handles checked for `INVALID_HANDLE` at init
  (init fails hard); buffer reads check return counts.

## 3. Strategy Tester sweep plan (Q10.1 priority)

Sweep these first, in this order — they gate the most entries:

| Input | Default | Suggested range / step |
|---|---|---|
| `MinRoomToMove` | 1.5 | 0.5 – 3.0, step 0.25 |
| `ChikouClearance` | 0.5 | 0.0 – 1.5, step 0.25 |
| `MaxTenkanStretch` | 2.0 | 1.0 – 4.0, step 0.5 |
| `ObstacleScanRange` | 6.0 | 3.0 – 10.0, step 1.0 |
| `SwingProminence` | 1.0 | 0.5 – 2.0, step 0.25 |
| `FlatMinBars_Kijun` / `_SSB` | 5 | 3 – 10, step 1 |
| `StopATRMult` | 2.0 | 1.0 – 4.0, step 0.5 |
| Scenario enables | all on | one-at-a-time isolation runs (REQ-2.4) |

Secondary: `MinMagnetDistance`/`MaxMagnetDistance` (S6), `SwingStrength`
(3→2/4 changes fractal width), `PinWickRatio`/`PinCloseZone` (bounce
scenarios), and the exit-candidate combinations (C1 vs C2 vs C1+C7).
