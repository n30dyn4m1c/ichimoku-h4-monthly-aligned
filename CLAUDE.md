# CLAUDE.md — IchimokuGoldH4 EA

## Project summary

Gold-only MT5 Expert Advisor trading Ichimoku alignment across Monthly,
Weekly, Daily, and H4 timeframes. MN1/W1/D1 establish trend context (full
Ichimoku stack alignment); H4 drives entries via a scenario catalog (S1 full
breakout, S2 kijun bounce, S3 tenkan bounce, S4 cloud bounce, S5 cloud
breakout, S6 flat-line magnet overlay). Every candidate entry passes a fixed
pipeline: HTF context → scenario → freedom-to-move (chikou clearance + tenkan
stretch) → obstacle/target validation (flat-line magnets, HTF clouds,
significant swings) → London/NY session gate (12:00/16:00 broker-time H4
bars) → sizing and order placement. Exits run un-gated by session on their
governing timeframe's bar closes.

## Rules

- Target language is **MQL5** (strict typing is implicit in MQL5; the MQL4
  `#property strict` directive is not used in `.mq5` files).
- Single source file **`IchimokuGoldH4.mq5`** unless a module grows too
  large, in which case `.mqh` includes are allowed.
- Every function maps to the **REQ-x.x** number(s) it implements, stated in
  a comment at the function.
- Every tunable value is an **`input` parameter** per the specs — never
  hardcoded.
- The user compiles in **MetaEditor** and pastes compiler errors back; never
  assume a build succeeded. MQL5 cannot be compiled from this repo's shell.
- Spec files `00`–`11` stay in the repo permanently; REQ numbers must stay
  stable so the traceability table (`TRACEABILITY.md`) remains meaningful.

## Build order (per 02-entry-conditions.md §1 pipeline)

1. Skeleton: inputs, symbol parsing, handle matrix, bar gating, state,
   restart sync (files 01/05/07)
2. HTF alignment module (file 01)
3. Obstacle/target detection primitives: flat lines, magnet map, swings
   (file 10 §2, §7)
4. Freedom & veto logic: ChikouFree, tenkan stretch, obstacle map, targets
   (file 10 §3–6, §8)
5. Scenario engine S1–S6 (file 02)
6. Session gate (file 11)
7. Exit engine (file 03)
8. Sizing & order placement (file 04)
9. Equity alert (file 06)
10. Review pass & traceability (see `TRACEABILITY.md`)

All ten phases are implemented in `IchimokuGoldH4.mq5` as of v1.00.

## Decision log

Open questions from `08-open-questions-and-decisions.md`. Items marked
**PROVISIONAL** were resolved to the spec's own stated default (or the
example given in files 12/13) and are switchable via input parameters —
review before live deployment. Items marked **BLOCKED** need the owner's
answer and are intentionally not guessed.

| # | Question | Resolution | Status |
|---|---|---|---|
| Q1.1 | Recompute MN1/W1 alignment per tick or cache? | Cache until that TF's own bar closes (per file 12 prompt 2) | Resolved |
| Q1.2 | Cloud-thickness condition for alignment? | Stacking test only (REQ-1.3 as written) | PROVISIONAL |
| Q2.1 | Scenario priority order | S1→S5→S2→S4→S3 as specced (REQ-2.3) | PROVISIONAL |
| Q2.2 | Bounce scenarios: chikou above its T/K too? | ChikouFree only, as specced | PROVISIONAL |
| Q2.3 | S5 minimum cloud thickness? | Not required in v1 | PROVISIONAL |
| Q2.4 | S6 overlay: sizing or target only? | Target selection only (per files 12/13) | Resolved |
| Q2.5 | Additional scenarios? | None in v1 | PROVISIONAL |
| Q3.1 | Which exit candidates? | All of C1–C5, C7 implemented behind enable inputs. Defaults: **C1 Daily kijun cross ON** (primary), others OFF | PROVISIONAL |
| Q3.2 | Hard stop backstop? | **Yes** — `UseHardStop=true`, ATR-based (`StopATRMult=2.0`), placed as broker SL | PROVISIONAL |
| Q3.3 | Exit paired to entry scenario? | Uniform — enabled exits apply to all entries | PROVISIONAL |
| Q4.1 | Equity tiers / lot size | Fixed single order, 0.10 lots (forward-testing default per file 12 prompt 8); optional tier table via `EquityTiers` input `"minEquity:lots:orders;..."` | PROVISIONAL |
| Q4.2 | Size scales with signal strength? | No (only near-D1-obstacle reduction from Q10.4) | PROVISIONAL |
| Q4.3 | ATR-based sizing? | No in v1; ATR used for SL distance only | PROVISIONAL |
| Q5.1 | Restart recovery default | Conservative: entry gate initialized to current bar (first evaluation on next fresh H4 close); S1 transition state re-derived from history, so no false post-restart signals | Resolved |
| Q6.1 | Equity alert gate TF | H4-gated (per files 12/13; once-per-day guard makes it equivalent) | Resolved |
| Q6.2 | Floating or realized equity? | Floating equity by default; `AlertUseFloatingEquity=false` switches to balance | PROVISIONAL |
| Q7.1 | One Gold symbol per deployment? | All valid variants tracked independently (REQ-7.6); init log warns when >1 active | PROVISIONAL |
| Q7.2 | Warn on insufficient MN1/W1 history? | Warn at OnInit; the TF degrades to "no alignment" per REQ-1.8 | Resolved |
| Q7.3 | History depth per broker | Must be verified on the target broker (init warning helps) | BLOCKED — broker-specific |
| Q9.1–9.5 | Investment plan / regulatory / fees | **No code impact.** Legal/administrative decisions — see file 09. Q9.1 (regulatory check) blocks accepting any family capital | BLOCKED — owner + professional advice |
| Q10.1 | Distance parameter defaults | Spec defaults used verbatim; all are inputs for Strategy Tester sweeps (see TRACEABILITY.md §3) | PROVISIONAL |
| Q10.2 | Round-number magnets ($50 grid)? | Not in v1, per spec | Resolved (deferred) |
| Q10.3 | ATR multiples vs fixed points? | ATR multiples, as specced | PROVISIONAL |
| Q10.4 | Near-D1 obstacle: veto or size cut? | Hard veto by default; `AllowNearD1Obstacle=true` downgrades to `NearD1SizeFactor` (0.5) size reduction | PROVISIONAL |
| Q11.1 | Session evaluation moment | **Close of the session bar** (spec default): with hours "12,16", signals fire at 16:00/20:00 broker time on the closed London/NY bars | PROVISIONAL — most consequential; flip requires code change |
| Q11.2 | Broker DST vs fixed hours | Must be verified per broker; init log prints active hours (REQ-11.3) | BLOCKED — broker-specific |
| Q11.3 | Exclude Friday 16:00 bar? | Input `ExcludeFriday16Bar`, default **false** | PROVISIONAL |

### Additional implementation notes

- **Span-buffer alignment (verify first on a chart):** the EA assumes
  `iIchimoku` senkou buffers are raw/unshifted (cloud drawn at chart shift
  `p` is read at buffer index `p + Kijun`; chikou = close compared at chart
  position `shift + Kijun`, cloud there at `shift + 2*Kijun` — matching file
  12 prompt 2). If logged values don't match the chart's Data Window, set
  input `SpanBuffersPreShifted=true` instead of recompiling.
- **ChikouFree interpretation:** implemented as "chikou must exceed every
  candle high in the scan window by ≥ `ChikouClearance`×ATR" (margin
  reading of REQ-10.5). `ChikouClearance=0` recovers a pure
  above-all-highs test.
- File 09 (investment plan) contains no EA requirements and is intentionally
  not represented in code.
