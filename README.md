# IchimokuGoldH4 — MN1/W1/D1/H4 Ichimoku Alignment & Breakout EA

MT5 Expert Advisor (MQL5) that trades Gold only. Monthly, Weekly, and Daily
Ichimoku alignment establish trend context; entries trigger on H4 via a
six-scenario catalog (fresh breakout, kijun/tenkan/cloud bounces, cloud
breakout, flat-line magnet overlay), each vetted for chikou freedom, tenkan
stretch, and multi-timeframe obstacles before a London/NY session gate and
order placement.

## Repository layout

| File | Purpose |
|---|---|
| `IchimokuGoldH4.mq5` | The EA — single-file MQL5 source |
| `00`–`11` `*.md` | Requirements spec (REQ-x.x numbers referenced from code) |
| `12`/`13` `*.md` | The implementation prompt plans this build followed |
| `CLAUDE.md` | Build rules + decision log for every open spec question |
| `TRACEABILITY.md` | REQ → function mapping, MQL5 pitfall review, tester sweep plan |

## Install & compile

1. Copy `IchimokuGoldH4.mq5` into your terminal's `MQL5/Experts/` folder.
2. Compile in MetaEditor (F7). **The EA cannot be compiled from this repo** —
   paste any compiler errors back into the Claude Code session.
3. Attach to any Gold chart (the EA loops its own symbol list internally;
   chart timeframe doesn't matter, though H4 is natural for eyeballing).
4. Check the Experts log at init: it prints active session hours, history
   warnings, and (with `VerboseScenarioLog=true`) magnet/swing map dumps to
   validate detection quality against the chart before trusting it.

## Before going live — verify these first

- **Data Window check:** compare the cloud/chikou values the EA logs against
  the chart's Data Window. If they don't match, set input
  `SpanBuffersPreShifted=true` (see `CLAUDE.md`, implementation notes).
- **Broker server time:** confirm the 12:00/16:00 H4 bars really are the
  London/NY bars on your broker, including across DST changes (Q11.2).
- **MN1/W1 history depth** for your Gold symbol variant (init log warns).
- Review every **PROVISIONAL** row in `CLAUDE.md`'s decision log — those are
  spec defaults chosen to keep the build unblocked, not validated choices.

## Risk notice

Forward-test on demo first. Default sizing is a fixed 0.10 lots per signal
with a 2×ATR hard stop; all thresholds are inputs and none of the defaults
have been validated by backtesting (Q10.1). Nothing here is financial advice.
