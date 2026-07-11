//+------------------------------------------------------------------+
//|                                              IchimokuGoldH4.mq5  |
//|        MN1-W1-D1-H4 Ichimoku Alignment & Breakout EA (Gold)      |
//|                                                                  |
//| Spec: markdown files 00-11 in this repository. Every function    |
//| carries the REQ-x.x number(s) it implements. All tunables are    |
//| `input` parameters — nothing strategy-relevant is hardcoded.     |
//| Provisional decisions on open questions are logged in CLAUDE.md. |
//+------------------------------------------------------------------+
#property copyright   "n30dyn4m1c"
#property version     "1.00"
#property description "Gold-only Ichimoku EA: MN1/W1/D1 trend context, H4 scenario entries (S1-S6),"
#property description "obstacle/magnet/swing freedom checks, London/NY session gating, exit engine,"
#property description "equity-tiered sizing and weekly profit-withdrawal alert."

#include <Trade\Trade.mqh>

//+------------------------------------------------------------------+
//| Constants                                                        |
//+------------------------------------------------------------------+
#define MAX_SYMS     5              // REQ-7.5: small fixed cap
#define TF_COUNT     4              // REQ-1.1
#define IDX_MN1      0
#define IDX_W1       1
#define IDX_D1       2
#define IDX_H4       3              // fastest TF: entry trigger + bar gating

// iIchimoku buffer indexes
#define BUF_TENKAN   0
#define BUF_KIJUN    1
#define BUF_SSA      2
#define BUF_SSB      3

// magnet line types
#define LINE_KIJUN   0
#define LINE_SSB     1

// obstacle kinds (for logging / veto weighting)
#define OBS_FLAT     0
#define OBS_CLOUD    1
#define OBS_SWING    2
#define OBS_HTFKIJUN 3

#define MAX_MAGNETS  16             // per symbol per timeframe
#define MAX_SWINGS   24             // per symbol per timeframe
#define MAX_TIERS    16
#define MAX_SESS     8

#define LOG_PREFIX   "[GOLD-ICHI] "

//+------------------------------------------------------------------+
//| Inputs                                                           |
//+------------------------------------------------------------------+
input group "=== Core / Symbols ==="
input long   InpMagic            = 20260711;          // Magic number (REQ-3.6 / REQ-4.2)
input string InpSymbols          = "XAUUSD,GOLD,GOLDm#"; // Symbol list (REQ-7.1/7.2)

input group "=== Ichimoku (shared across all 4 TFs, REQ-1.4) ==="
input int    InpTenkan           = 9;                 // Tenkan-sen period
input int    InpKijun            = 26;                // Kijun-sen period (also chikou offset)
input int    InpSenkouB          = 52;                // Senkou Span B period
// Diagnostic switch: false (default) assumes iIchimoku span buffers are RAW
// (unshifted; drawn value at chart shift p is read at buffer index p+Kijun).
// If live values logged by this EA do not match the chart's Data Window,
// flip this to true (buffers already stored as-drawn) instead of recompiling.
input bool   SpanBuffersPreShifted = false;           // Span buffers already plot-shifted?

input group "=== Session Timing (file 11) ==="
input string SessionBarOpenHours = "12,16";           // REQ-11.1: broker-time open hours of session H4 bars
input bool   EnableSessionFilter = true;              // REQ-11.6
input bool   SessionGateFirst    = false;             // file 11 §3: gate at stage 0 instead of stage 5
input bool   ExcludeFriday16Bar  = false;             // Q11.3: skip Friday 16:00 bar (weekend gap risk)

input group "=== Entry Scenarios (file 02) ==="
input bool   EnableS1            = true;              // REQ-2.4: S1 Full Breakout
input bool   EnableS2            = true;              // S2 Kijun Bounce
input bool   EnableS3            = true;              // S3 Tenkan Bounce
input bool   EnableS4            = true;              // S4 Cloud Bounce
input bool   EnableS5            = true;              // S5 Cloud Breakout
input bool   EnableS6Overlay     = true;              // S6 magnet overlay (Q2.4: target selection only)
input bool   VerboseScenarioLog  = true;              // REQ-2.8

input group "=== Rejection Candle (file 02 §3) ==="
input double RejectTouchBuffer   = 0;                 // REQ-2.1: touch buffer, points
input double PinWickRatio        = 0.5;               // REQ-2.1: wick >= ratio * range
input double PinCloseZone        = 0.33;              // REQ-2.1: close in top fraction of range

input group "=== Obstacles / Targets / Freedom (file 10) ==="
input int    ATRPeriod           = 14;                // ATR(14) on H4 — shared distance unit
input double FlatTolerance       = 0;                 // REQ-10.1: points, line "unchanged" tolerance
input int    FlatMinBars_Kijun   = 5;                 // REQ-10.1
input int    FlatMinBars_SSB     = 5;                 // REQ-10.1
input int    FlatScanDepth       = 60;                // REQ-10.1
input double MaxTenkanStretch    = 2.0;               // REQ-10.2: ATR multiples
input double ChikouClearance     = 0.5;               // REQ-10.5: ATR multiples
input int    ChikouScanBars      = 10;                // REQ-10.5
input double MinRoomToMove       = 1.5;               // REQ-10.7: ATR multiples
input double ObstacleScanRange   = 6.0;               // REQ-10.8: ATR multiples
input bool   UseHTFSwings        = false;             // REQ-10.9.3: include W1/MN1 swings
input bool   AllowNearD1Obstacle = false;             // REQ-10.10 / Q10.4: downgrade D1 veto to size cut
input double NearD1SizeFactor    = 0.5;               // size multiplier when AllowNearD1Obstacle applies
input int    SwingStrength       = 3;                 // REQ-10.14: fractal side bars (3 -> 7-bar fractal)
input double SwingProminence     = 1.0;               // REQ-10.15: ATR multiples
input int    SwingScanDepth_H4   = 100;               // REQ-10.16
input int    SwingScanDepth_D1   = 50;                // REQ-10.16 (also used for W1/MN1 if enabled)
input double SwingBreakBuffer    = 0.1;               // REQ-10.17: ATR multiples
input double MinMagnetDistance   = 1.0;               // S6: min magnet distance, ATR
input double MaxMagnetDistance   = 4.0;               // S6: max magnet distance, ATR
input bool   UseHardTP           = false;             // REQ-10.13: place target as broker TP

input group "=== Exit Engine (file 03) — Q3.1/Q3.2 defaults: Candidate 1 + hard stop ==="
input bool   ExitDailyKijunCross = true;              // Candidate 1 (primary, D1-gated)
input bool   ExitH4KijunCross    = false;             // Candidate 2 (H4-gated)
input bool   ExitRealignLoss     = false;             // Candidate 3 (any TF flips out of alignment)
input bool   ExitCloudReentryH4  = false;             // Candidate 4 (H4 close back inside cloud)
input bool   ExitCloudReentryD1  = false;             // Candidate 4 (D1 close back inside cloud)
input bool   ExitChikouReobstruct= false;             // Candidate 5 (chikou obstructed again)
input bool   UseHardStop         = true;              // Candidate 6 (Q3.2: ATR backstop ON)
input double StopATRMult         = 2.0;               // hard stop distance, ATR multiples
input int    MaxHoldH4Bars       = 0;                 // Candidate 7: 0 = disabled

input group "=== Sizing (file 04) — Q4.1 default: fixed single order ==="
input double LotsFixed           = 0.10;              // default lot size per order
input int    OrdersPerSignal     = 1;                 // orders per entry signal
input string EquityTiers         = "";                // REQ-4.1: "minEquity:lots:orders;..." e.g. "1000:0.10:1;5000:0.20:2"

input group "=== Equity Alert (file 06) ==="
input bool   EnableEquityAlert   = true;
input double MinProfitTrigger    = 100.0;             // REQ-6.2: min profit over baseline
input double WithdrawPct         = 50.0;              // REQ-6.2: suggested withdrawal % of profit
input int    EquityCheckDay      = 5;                 // REQ-6.2: day of week (0=Sun..6=Sat, 5=Friday)
input bool   ResetEquityBaseline = false;             // REQ-6.1: reset baseline at init
input bool   AlertUseFloatingEquity = true;           // Q6.2: true=equity (floating), false=balance
input bool   PushNotifications   = false;             // REQ-6.4 (also used for entry/exit alerts)

//+------------------------------------------------------------------+
//| Global state                                                     |
//+------------------------------------------------------------------+
CTrade   trade;

ENUM_TIMEFRAMES g_tfs[TF_COUNT] = {PERIOD_MN1, PERIOD_W1, PERIOD_D1, PERIOD_H4};

string   g_syms[MAX_SYMS];
int      g_symCount = 0;

int      g_ich[MAX_SYMS][TF_COUNT];        // REQ-1.2: handle matrix
int      g_atr[MAX_SYMS];                  // ATR(14) on H4 per symbol

// per-symbol trade state (file 05)
int      g_state[MAX_SYMS];                // REQ-5.4: 0 flat, +1 long, -1 short
int      g_entryScen[MAX_SYMS];            // scenario that opened the position (0 = unknown/recovered)
datetime g_entryTime[MAX_SYMS];
double   g_target[MAX_SYMS];               // REQ-10.12: recorded target (0 = open-ended)

// bar gating (REQ-5.1/5.2/5.3). Entry gate initialized to the CURRENT bar at
// OnInit (Q5.1 conservative default: first entry evaluation happens only on
// the next fresh H4 close after a restart). Exit gates initialize to 0 so
// open positions are risk-managed immediately after restart.
datetime g_lastH4Entry[MAX_SYMS];
datetime g_lastH4Exit[MAX_SYMS];
datetime g_lastD1Exit[MAX_SYMS];

// HTF alignment cache (Q1.1 resolved: recompute only on that TF's bar close)
int      g_align[MAX_SYMS][TF_COUNT];      // cached alignment per TF (H4 slot refreshed each H4 close)
datetime g_alignBar[MAX_SYMS][TF_COUNT];

// magnet map (REQ-10.3) and swing map (REQ-10.16), rebuilt per TF on its own bar close
struct Magnet { double price; int lineType; int flatBars; };
struct Swing  { double price; bool isHigh; datetime barTime; };
Magnet   g_mag[MAX_SYMS][TF_COUNT][MAX_MAGNETS];
int      g_magN[MAX_SYMS][TF_COUNT];
Swing    g_swing[MAX_SYMS][TF_COUNT][MAX_SWINGS];
int      g_swingN[MAX_SYMS][TF_COUNT];
datetime g_mapBar[MAX_SYMS][TF_COUNT];

// parsed inputs
int      g_sessHours[MAX_SESS];
int      g_sessN = 0;
double   g_tierEq[MAX_TIERS];
double   g_tierLots[MAX_TIERS];
int      g_tierOrd[MAX_TIERS];
int      g_tierN = 0;

// equity alert globals (account-scoped names, REQ-6.1/6.3)
string   g_gvBase, g_gvDay;

// obstacle evaluation result (file 10 §5-6)
struct ObsResult
  {
   bool     veto;
   string   reason;        // veto reason OR chosen-target description (REQ-10.11)
   double   sizeFactor;    // 1.0 normally; NearD1SizeFactor when D1 downgrade applies
   double   target;        // 0 = open-ended (REQ-10.12.3)
   string   targetDesc;
   double   targetDistATR;
  };

//+------------------------------------------------------------------+
//| Small helpers                                                    |
//+------------------------------------------------------------------+
string TfName(int tfIdx)
  {
   switch(tfIdx)
     {
      case IDX_MN1: return "MN1";
      case IDX_W1:  return "W1";
      case IDX_D1:  return "D1";
      case IDX_H4:  return "H4";
     }
   return "?";
  }

string ScenName(int scen)
  {
   switch(scen)
     {
      case 1: return "S1-FullBreakout";
      case 2: return "S2-KijunBounce";
      case 3: return "S3-TenkanBounce";
      case 4: return "S4-CloudBounce";
      case 5: return "S5-CloudBreakout";
     }
   return "S?";
  }

string ObsKindName(int kind, int tfIdx, int lineType)
  {
   switch(kind)
     {
      case OBS_FLAT:     return StringFormat("flat-%s(%s)", lineType==LINE_KIJUN ? "kijun" : "SSB", TfName(tfIdx));
      case OBS_CLOUD:    return StringFormat("cloud-boundary(%s)", TfName(tfIdx));
      case OBS_SWING:    return StringFormat("swing(%s)", TfName(tfIdx));
      case OBS_HTFKIJUN: return StringFormat("non-flat-kijun(%s)", TfName(tfIdx));
     }
   return "?";
  }

void LogPipe(int s, string msg)
  {
   Print(LOG_PREFIX, g_syms[s], " | ", msg);
  }

void Notify(string msg)
  {
   Alert(LOG_PREFIX + msg);
   if(PushNotifications)
      SendNotification(LOG_PREFIX + msg);
  }

// Read one value of one line at a bar shift. Tenkan/kijun buffers are never
// plot-shifted, so this is unambiguous for BUF_TENKAN/BUF_KIJUN.
bool LineAt(int s, int tfIdx, int buffer, int shift, double &val)
  {
   if(shift < 0)
      return false;
   double tmp[1];
   if(CopyBuffer(g_ich[s][tfIdx], buffer, shift, 1, tmp) != 1)
      return false;
   if(tmp[0] == EMPTY_VALUE || tmp[0] == 0.0)
      return false;
   val = tmp[0];
   return true;
  }

// Cloud (senkou A/B) at a CHART position. The senkou buffers of the standard
// Ichimoku are computed at bar t but PLOTTED Kijun bars forward; CopyBuffer
// returns the raw (unshifted) buffer, so the value drawn at chart shift p
// lives at buffer index p+Kijun. chartShift may be negative down to
// -(Kijun-1) for the known forward cloud (values come from closed bars only).
// VERIFY FIRST ON A LIVE CHART: if logged cloud values don't match the Data
// Window, set input SpanBuffersPreShifted=true (see input comment).
bool CloudAtChart(int s, int tfIdx, int chartShift, double &ssa, double &ssb)
  {
   int idx = SpanBuffersPreShifted ? chartShift : chartShift + InpKijun;
   if(idx < 0)
      return false;
   double a[1], b[1];
   if(CopyBuffer(g_ich[s][tfIdx], BUF_SSA, idx, 1, a) != 1)
      return false;
   if(CopyBuffer(g_ich[s][tfIdx], BUF_SSB, idx, 1, b) != 1)
      return false;
   if(a[0] == EMPTY_VALUE || b[0] == EMPTY_VALUE || a[0] == 0.0 || b[0] == 0.0)
      return false;
   ssa = a[0];
   ssb = b[0];
   return true;
  }

// ATR(14) on H4 at the last closed bar — the shared distance unit (file 10).
double AtrH4(int s)
  {
   double tmp[1];
   if(CopyBuffer(g_atr[s], 0, 1, 1, tmp) != 1)
      return 0.0;
   if(tmp[0] == EMPTY_VALUE || tmp[0] <= 0.0)
      return 0.0;   // guarded: callers must skip evaluation on ATR<=0 (div-by-zero safety)
   return tmp[0];
  }

double NormPrice(string sym, double price)
  {
   int digits = (int)SymbolInfoInteger(sym, SYMBOL_DIGITS);
   return NormalizeDouble(price, digits);
  }

double NormVolume(string sym, double vol)
  {
   double vmin = SymbolInfoDouble(sym, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(sym, SYMBOL_VOLUME_MAX);
   double step = SymbolInfoDouble(sym, SYMBOL_VOLUME_STEP);
   if(step > 0)
      vol = MathRound(vol / step) * step;
   vol = MathMax(vmin, MathMin(vmax, vol));
   return vol;
  }

//+------------------------------------------------------------------+
//| Input parsing                                                    |
//+------------------------------------------------------------------+
// REQ-7.4: parse comma-separated symbol list, trim, validate via SymbolSelect,
// skip unavailable symbols. REQ-7.5: cap at MAX_SYMS.
bool ParseSymbols()
  {
   string parts[];
   int n = StringSplit(InpSymbols, ',', parts);
   g_symCount = 0;
   for(int i = 0; i < n && g_symCount < MAX_SYMS; i++)
     {
      string sym = parts[i];
      StringTrimLeft(sym);
      StringTrimRight(sym);
      if(StringLen(sym) == 0)
         continue;
      if(!SymbolSelect(sym, true))
        {
         PrintFormat(LOG_PREFIX + "symbol '%s' not available on this broker — skipped (REQ-7.4)", sym);
         continue;
        }
      g_syms[g_symCount++] = sym;
     }
   if(g_symCount == 0)
     {
      Print(LOG_PREFIX + "no valid symbols in '", InpSymbols, "' — EA cannot start");
      return false;
     }
   // REQ-7.6 note: multiple valid variants are tracked independently.
   if(g_symCount > 1)
      PrintFormat(LOG_PREFIX + "%d Gold variants active simultaneously — normally only one variant should be enabled per broker (Q7.1)", g_symCount);
   return true;
  }

// REQ-11.1: parse allowed session-bar open hours (broker time).
void ParseSessionHours()
  {
   string parts[];
   int n = StringSplit(SessionBarOpenHours, ',', parts);
   g_sessN = 0;
   for(int i = 0; i < n && g_sessN < MAX_SESS; i++)
     {
      string p = parts[i];
      StringTrimLeft(p);
      StringTrimRight(p);
      if(StringLen(p) == 0)
         continue;
      int h = (int)StringToInteger(p);
      if(h >= 0 && h <= 23)
         g_sessHours[g_sessN++] = h;
     }
  }

// Q4.1: optional equity tier table "minEquity:lots:orders;..." — empty input
// means fixed LotsFixed / OrdersPerSignal.
void ParseEquityTiers()
  {
   g_tierN = 0;
   if(StringLen(EquityTiers) == 0)
      return;
   string rows[];
   int n = StringSplit(EquityTiers, ';', rows);
   for(int i = 0; i < n && g_tierN < MAX_TIERS; i++)
     {
      string cols[];
      if(StringSplit(rows[i], ':', cols) != 3)
        {
         PrintFormat(LOG_PREFIX + "bad EquityTiers row '%s' — expected minEquity:lots:orders, skipped", rows[i]);
         continue;
        }
      g_tierEq[g_tierN]   = StringToDouble(cols[0]);
      g_tierLots[g_tierN] = StringToDouble(cols[1]);
      g_tierOrd[g_tierN]  = (int)StringToInteger(cols[2]);
      g_tierN++;
     }
   // simple ascending insertion sort by equity threshold
   for(int i = 1; i < g_tierN; i++)
      for(int j = i; j > 0 && g_tierEq[j] < g_tierEq[j-1]; j--)
        {
         double te = g_tierEq[j];   g_tierEq[j] = g_tierEq[j-1];   g_tierEq[j-1] = te;
         double tl = g_tierLots[j]; g_tierLots[j] = g_tierLots[j-1]; g_tierLots[j-1] = tl;
         int    to = g_tierOrd[j];  g_tierOrd[j] = g_tierOrd[j-1];  g_tierOrd[j-1] = to;
        }
  }

//+------------------------------------------------------------------+
//| HTF alignment (file 01)                                          |
//+------------------------------------------------------------------+
// REQ-1.3: per-timeframe alignment test on the last closed bar (shift 1).
// Bullish: close above tenkan, kijun and cloud AND chikou (= that close,
// plotted Kijun bars back) above tenkan, kijun and cloud at chikou's own
// chart position. Chikou-position offsets: lines at shift 1+Kijun, cloud at
// chikou's position read at buffer 1+2*Kijun (raw-buffer convention).
// Returns +1 bullish, -1 bearish, 0 none.
// REQ-1.8: insufficient history on the TF -> 0, never an error.
int CheckAlign(int s, int tfIdx)
  {
   string sym = g_syms[s];
   ENUM_TIMEFRAMES tf = g_tfs[tfIdx];
   int need = 2 + 2 * InpKijun + MathMax(InpSenkouB, InpKijun) + 2;
   if(Bars(sym, tf) < need)
      return 0;                                        // REQ-1.8

   double c1 = iClose(sym, tf, 1);
   if(c1 <= 0)
      return 0;

   double T1, K1, sa, sb;
   if(!LineAt(s, tfIdx, BUF_TENKAN, 1, T1))  return 0;
   if(!LineAt(s, tfIdx, BUF_KIJUN, 1, K1))   return 0;
   if(!CloudAtChart(s, tfIdx, 1, sa, sb))    return 0;
   double cloudTop = MathMax(sa, sb), cloudBot = MathMin(sa, sb);

   int cp = 1 + InpKijun;                              // chikou's chart position
   double Tc, Kc, sac, sbc;
   if(!LineAt(s, tfIdx, BUF_TENKAN, cp, Tc)) return 0;
   if(!LineAt(s, tfIdx, BUF_KIJUN, cp, Kc))  return 0;
   if(!CloudAtChart(s, tfIdx, cp, sac, sbc)) return 0;
   double cTopC = MathMax(sac, sbc), cBotC = MathMin(sac, sbc);

   double chikou = c1;                                 // chikou span value = current close
   bool bull = (c1 > T1 && c1 > K1 && c1 > cloudTop &&
                chikou > Tc && chikou > Kc && chikou > cTopC);
   bool bear = (c1 < T1 && c1 < K1 && c1 < cloudBot &&
                chikou < Tc && chikou < Kc && chikou < cBotC);
   if(bull) return 1;
   if(bear) return -1;
   return 0;
  }

// REQ-1.5: MN1, W1, D1 must all share a non-zero direction (uses cached
// values per Q1.1 — refreshed in UpdateCaches on each TF's own bar close).
int HTFContext(int s)
  {
   int a = g_align[s][IDX_MN1];
   if(a == 0)
      return 0;
   if(g_align[s][IDX_W1] != a || g_align[s][IDX_D1] != a)
      return 0;
   return a;
  }

//+------------------------------------------------------------------+
//| Cache maintenance (Q1.1, REQ-10.3, REQ-11.5)                     |
//+------------------------------------------------------------------+
// Per-TF caches (alignment, magnet map, swing map) rebuild only when that
// timeframe's own bar rolls over. Never session-gated (REQ-11.5).
void UpdateCaches(int s)
  {
   for(int t = 0; t < TF_COUNT; t++)
     {
      datetime bt = iTime(g_syms[s], g_tfs[t], 0);
      if(bt <= 0 || bt == g_mapBar[s][t])
         continue;
      g_mapBar[s][t] = bt;

      g_align[s][t]    = CheckAlign(s, t);
      g_alignBar[s][t] = bt;

      RebuildMagnets(s, t);                            // REQ-10.3/10.4: all four TFs
      if(t == IDX_H4 || t == IDX_D1 || UseHTFSwings)   // REQ-10.16 / REQ-10.9.3
         RebuildSwings(s, t);
      else
         g_swingN[s][t] = 0;

      if(t == IDX_H4 && VerboseScenarioLog)
         DumpMaps(s);
     }
  }

//+------------------------------------------------------------------+
//| Flat-line detection & magnet map (file 10 §2)                    |
//+------------------------------------------------------------------+
// REQ-10.1: a kijun/SSB line is flat when unchanged (within FlatTolerance
// points) for >= FlatMinBars consecutive closed bars, scanning back up to
// FlatScanDepth bars. Each qualifying run becomes one magnet entry.
// REQ-10.2: tenkan is deliberately NOT scanned (stretch guard instead).
void AddMagnet(int s, int tfIdx, double price, int lineType, int flatBars)
  {
   int n = g_magN[s][tfIdx];
   if(n >= MAX_MAGNETS)
      return;
   // merge with an existing magnet at (near) the same price to avoid duplicates
   double tol = FlatTolerance * SymbolInfoDouble(g_syms[s], SYMBOL_POINT);
   for(int i = 0; i < n; i++)
      if(g_mag[s][tfIdx][i].lineType == lineType && MathAbs(g_mag[s][tfIdx][i].price - price) <= tol)
        {
         if(flatBars > g_mag[s][tfIdx][i].flatBars)
            g_mag[s][tfIdx][i].flatBars = flatBars;
         return;
        }
   g_mag[s][tfIdx][n].price    = price;
   g_mag[s][tfIdx][n].lineType = lineType;
   g_mag[s][tfIdx][n].flatBars = flatBars;
   g_magN[s][tfIdx] = n + 1;
  }

// Value of a line as DRAWN at a chart shift. Kijun draws with no shift;
// SSB draws Kijun bars forward, so its known forward segment (chart shifts
// 0..-(Kijun-1)) is included — the classic "flat SSB ahead" magnet — and
// comes entirely from already-closed bars (no repaint).
bool DrawnLineAt(int s, int tfIdx, int lineType, int chartShift, double &val)
  {
   if(lineType == LINE_KIJUN)
     {
      if(chartShift < 1)
         return false;                                 // closed bars only for kijun
      return LineAt(s, tfIdx, BUF_KIJUN, chartShift, val);
     }
   double sa, sb;
   if(!CloudAtChart(s, tfIdx, chartShift, sa, sb))
      return false;
   val = sb;
   return true;
  }

void BuildFlatRuns(int s, int tfIdx, int lineType)
  {
   double tol = FlatTolerance * SymbolInfoDouble(g_syms[s], SYMBOL_POINT);
   int minBars = (lineType == LINE_KIJUN) ? FlatMinBars_Kijun : FlatMinBars_SSB;
   int startShift = 1;
   if(lineType == LINE_SSB && !SpanBuffersPreShifted)
      startShift = 1 - InpKijun;                       // include known forward cloud

   double runVal = 0.0;
   int    runLen = 0;
   for(int p = startShift; p <= FlatScanDepth; p++)
     {
      double v;
      if(!DrawnLineAt(s, tfIdx, lineType, p, v))
        {
         if(runLen >= minBars)
            AddMagnet(s, tfIdx, runVal, lineType, runLen);
         runLen = 0;
         continue;
        }
      if(runLen > 0 && MathAbs(v - runVal) <= tol)
         runLen++;
      else
        {
         if(runLen >= minBars)
            AddMagnet(s, tfIdx, runVal, lineType, runLen);
         runVal = v;
         runLen = 1;
        }
     }
   if(runLen >= minBars)
      AddMagnet(s, tfIdx, runVal, lineType, runLen);
  }

void RebuildMagnets(int s, int tfIdx)
  {
   g_magN[s][tfIdx] = 0;
   BuildFlatRuns(s, tfIdx, LINE_KIJUN);
   BuildFlatRuns(s, tfIdx, LINE_SSB);
  }

//+------------------------------------------------------------------+
//| Swing detection (file 10 §7)                                     |
//+------------------------------------------------------------------+
// REQ-10.14: fractal swing — high strictly greater than SwingStrength bars'
// highs on each side (mirror for lows). Closed bars only (REQ-10.16).
// REQ-10.15: significant when prominence >= SwingProminence * ATR(H4).
// Prominence: swing high minus the lowest intervening low between it and the
// nearest equal-or-higher prior swing (or the window end if none).
// REQ-10.17: a swing already CLOSED beyond by SwingBreakBuffer*ATR on its own
// TF is consumed — implemented by filtering during the rebuild-from-history
// scan (also makes swing state restart-safe, REQ-5.7).
void RebuildSwings(int s, int tfIdx)
  {
   g_swingN[s][tfIdx] = 0;
   string sym = g_syms[s];
   ENUM_TIMEFRAMES tf = g_tfs[tfIdx];
   int depth = (tfIdx == IDX_H4) ? SwingScanDepth_H4 : SwingScanDepth_D1;
   double atr = AtrH4(s);
   if(atr <= 0)
      return;
   int maxBar = MathMin(depth, Bars(sym, tf) - SwingStrength - 2);

   for(int i = 1 + SwingStrength; i <= maxBar; i++)
     {
      double hi = iHigh(sym, tf, i);
      double lo = iLow(sym, tf, i);
      if(hi <= 0 || lo <= 0)
         continue;

      // --- swing high ---
      bool isHigh = true;
      for(int j = 1; j <= SwingStrength && isHigh; j++)
         if(!(hi > iHigh(sym, tf, i - j) && hi > iHigh(sym, tf, i + j)))
            isHigh = false;
      if(isHigh)
        {
         // consumed? (REQ-10.17) any later close beyond swing + buffer
         bool consumed = false;
         for(int m = 1; m < i && !consumed; m++)
            if(iClose(sym, tf, m) > hi + SwingBreakBuffer * atr)
               consumed = true;
         if(!consumed)
           {
            // prominence (REQ-10.15)
            double col = DBL_MAX;
            for(int k = i + 1; k <= maxBar + SwingStrength; k++)
              {
               double lk = iLow(sym, tf, k);
               if(lk > 0 && lk < col)
                  col = lk;
               if(iHigh(sym, tf, k) >= hi)
                  break;                                // nearest equal-or-higher prior extreme found
              }
            if(col == DBL_MAX)
               col = lo;
            double prom = hi - col;
            if(prom >= SwingProminence * atr && g_swingN[s][tfIdx] < MAX_SWINGS)
              {
               int n = g_swingN[s][tfIdx];
               g_swing[s][tfIdx][n].price   = hi;
               g_swing[s][tfIdx][n].isHigh  = true;
               g_swing[s][tfIdx][n].barTime = iTime(sym, tf, i);
               g_swingN[s][tfIdx] = n + 1;
              }
           }
        }

      // --- swing low (mirror) ---
      bool isLow = true;
      for(int j = 1; j <= SwingStrength && isLow; j++)
         if(!(lo < iLow(sym, tf, i - j) && lo < iLow(sym, tf, i + j)))
            isLow = false;
      if(isLow)
        {
         bool consumed = false;
         for(int m = 1; m < i && !consumed; m++)
            if(iClose(sym, tf, m) < lo - SwingBreakBuffer * atr)
               consumed = true;
         if(!consumed)
           {
            double col = -DBL_MAX;
            for(int k = i + 1; k <= maxBar + SwingStrength; k++)
              {
               double hk = iHigh(sym, tf, k);
               if(hk > col)
                  col = hk;
               if(iLow(sym, tf, k) > 0 && iLow(sym, tf, k) <= lo)
                  break;
              }
            if(col == -DBL_MAX)
               col = hi;
            double prom = col - lo;
            if(prom >= SwingProminence * atr && g_swingN[s][tfIdx] < MAX_SWINGS)
              {
               int n = g_swingN[s][tfIdx];
               g_swing[s][tfIdx][n].price   = lo;
               g_swing[s][tfIdx][n].isHigh  = false;
               g_swing[s][tfIdx][n].barTime = iTime(sym, tf, i);
               g_swingN[s][tfIdx] = n + 1;
              }
           }
        }
     }
  }

// Debug dump of magnet + swing maps (prompt 3 requirement) so detection
// quality can be eyeballed against a chart before trusting downstream logic.
void DumpMaps(int s)
  {
   double atr = AtrH4(s);
   double c = iClose(g_syms[s], PERIOD_H4, 1);
   PrintFormat(LOG_PREFIX + "%s MAP DUMP (close=%.2f, ATR=%.2f)", g_syms[s], c, atr);
   for(int t = 0; t < TF_COUNT; t++)
     {
      for(int i = 0; i < g_magN[s][t]; i++)
        {
         double d = (atr > 0) ? MathAbs(g_mag[s][t][i].price - c) / atr : 0;
         PrintFormat(LOG_PREFIX + "  magnet %s %s %.2f flatBars=%d %s %.2f ATR",
                     TfName(t), g_mag[s][t][i].lineType == LINE_KIJUN ? "kijun" : "SSB",
                     g_mag[s][t][i].price, g_mag[s][t][i].flatBars,
                     g_mag[s][t][i].price > c ? "above" : "below", d);
        }
      for(int i = 0; i < g_swingN[s][t]; i++)
        {
         double d = (atr > 0) ? MathAbs(g_swing[s][t][i].price - c) / atr : 0;
         PrintFormat(LOG_PREFIX + "  swing  %s %s %.2f (%s) %s %.2f ATR",
                     TfName(t), g_swing[s][t][i].isHigh ? "high" : "low",
                     g_swing[s][t][i].price, TimeToString(g_swing[s][t][i].barTime, TIME_DATE),
                     g_swing[s][t][i].price > c ? "above" : "below", d);
        }
     }
  }

//+------------------------------------------------------------------+
//| Freedom checks (file 10 §3-4)                                    |
//+------------------------------------------------------------------+
// REQ-10.5: ChikouFree. Chikou (= close of the evaluated bar) needs open air
// at its chart position: scanning ChikouScanBars bars back and forward from
// that position (forward = the bars between chikou's position and now).
// Interpretation of "no candle highs within ChikouClearance*ATR above the
// chikou value" (Q10.1 margin reading): chikou must exceed every candle high
// in the window by at least ChikouClearance*ATR. Set ChikouClearance=0 for a
// pure above-all-highs test. Mirror for shorts.
bool ChikouFreeAt(int s, int dir, double atr, int shift)
  {
   string sym = g_syms[s];
   double chikou = iClose(sym, PERIOD_H4, shift);
   if(chikou <= 0 || atr <= 0)
      return false;
   int cp = shift + InpKijun;
   int from = MathMax(shift, cp - ChikouScanBars);
   int to   = cp + ChikouScanBars;
   for(int j = from; j <= to; j++)
     {
      if(j == shift)
         continue;                                     // the evaluated bar itself is not an obstacle to its own chikou
      if(dir > 0)
        {
         double h = iHigh(sym, PERIOD_H4, j);
         if(h <= 0)
            continue;
         if(h > chikou - ChikouClearance * atr)
            return false;
        }
      else
        {
         double l = iLow(sym, PERIOD_H4, j);
         if(l <= 0)
            continue;
         if(l < chikou + ChikouClearance * atr)
            return false;
        }
     }
   return true;
  }

// REQ-10.2: tenkan stretch guard — entry vetoed when price is over-extended
// away from H4 tenkan (due a rebalance before continuing).
bool TenkanStretchOK(int s, double atr, string &why)
  {
   double T;
   if(!LineAt(s, IDX_H4, BUF_TENKAN, 1, T) || atr <= 0)
     {
      why = "tenkan/ATR unavailable";
      return false;
     }
   double c = iClose(g_syms[s], PERIOD_H4, 1);
   double stretch = MathAbs(c - T) / atr;
   if(stretch > MaxTenkanStretch)
     {
      why = StringFormat("tenkan stretch %.2f ATR > max %.2f", stretch, MaxTenkanStretch);
      return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//| Obstacle map, veto weighting, target selection (file 10 §5-6)    |
//+------------------------------------------------------------------+
// REQ-10.7/10.8/10.9/10.10/10.11/10.12: build the obstacle set in the trade
// direction, find the nearest, apply timeframe-weighted veto rules, and pick
// the target. All decisions are logged with obstacle kind, TF and distance.
// Result is written into r (passed by reference — MQL5 structs with string
// members must not travel by value).
void EvaluateObstacles(int s, int dir, double atr, ObsResult &r)
  {
   r.veto = false;
   r.reason = "";
   r.sizeFactor = 1.0;
   r.target = 0.0;
   r.targetDesc = "open-ended";
   r.targetDistATR = 0.0;

   string sym = g_syms[s];
   double c = iClose(sym, PERIOD_H4, 1);
   if(c <= 0 || atr <= 0)
     {
      r.veto = true;
      r.reason = "no price/ATR data";
      return;
     }

   double nearestDist = DBL_MAX;
   int    nearestTf = -1, nearestKind = -1, nearestLine = -1;
   double nearestPrice = 0.0;

   // helper lambda substitute: consider(price, tfIdx, kind, lineType)
   // implemented inline below since MQL5 has no closures.

   // 1) flat-line magnets, all four TFs (REQ-10.9.1)
   for(int t = 0; t < TF_COUNT; t++)
      for(int i = 0; i < g_magN[s][t]; i++)
        {
         double p = g_mag[s][t][i].price;
         if((dir > 0 && p <= c) || (dir < 0 && p >= c))
            continue;
         double d = MathAbs(p - c) / atr;
         if(d > ObstacleScanRange)
            continue;
         if(d < nearestDist)
           {
            nearestDist = d; nearestTf = t; nearestKind = OBS_FLAT;
            nearestLine = g_mag[s][t][i].lineType; nearestPrice = p;
           }
        }

   // 2) HTF cloud boundaries on D1/W1/MN1 (REQ-10.9.2). Nearest boundary in
   // the trade direction: below the cloud -> cloud bottom overhead; inside
   // the cloud -> cloud top overhead (mirror for shorts). Read at chart
   // shift 0 — the cloud at price's CURRENT position (its drawn value there
   // was computed Kijun bars ago from closed bars, so it does not repaint).
   for(int t = IDX_MN1; t <= IDX_D1; t++)
     {
      double sa, sb;
      if(!CloudAtChart(s, t, 0, sa, sb))
         continue;
      double ct = MathMax(sa, sb), cb = MathMin(sa, sb);
      double p = 0.0;
      if(dir > 0)
        {
         if(c < cb)       p = cb;
         else if(c < ct)  p = ct;
         else             continue;                    // above the HTF cloud — no overhead boundary
        }
      else
        {
         if(c > ct)       p = ct;
         else if(c > cb)  p = cb;
         else             continue;
        }
      double d = MathAbs(p - c) / atr;
      if(d <= ObstacleScanRange && d < nearestDist)
        {
         nearestDist = d; nearestTf = t; nearestKind = OBS_CLOUD;
         nearestLine = -1; nearestPrice = p;
        }
     }

   // 3) significant swings on H4/D1 (+W1/MN1 if UseHTFSwings) (REQ-10.9.3)
   for(int t = 0; t < TF_COUNT; t++)
     {
      if((t == IDX_MN1 || t == IDX_W1) && !UseHTFSwings)
         continue;
      for(int i = 0; i < g_swingN[s][t]; i++)
        {
         // for a long, only swing HIGHS above price obstruct; mirror for shorts
         if(dir > 0 && (!g_swing[s][t][i].isHigh || g_swing[s][t][i].price <= c))
            continue;
         if(dir < 0 && (g_swing[s][t][i].isHigh || g_swing[s][t][i].price >= c))
            continue;
         double p = g_swing[s][t][i].price;
         double d = MathAbs(p - c) / atr;
         if(d > ObstacleScanRange)
            continue;
         if(d < nearestDist)
           {
            nearestDist = d; nearestTf = t; nearestKind = OBS_SWING;
            nearestLine = -1; nearestPrice = p;
           }
        }
     }

   // 4) non-flat HTF kijun within MinRoomToMove (REQ-10.9.4)
   for(int t = IDX_MN1; t <= IDX_D1; t++)
     {
      double K;
      if(!LineAt(s, t, BUF_KIJUN, 1, K))
         continue;
      if((dir > 0 && K <= c) || (dir < 0 && K >= c))
         continue;
      double d = MathAbs(K - c) / atr;
      if(d >= MinRoomToMove)
         continue;                                     // only counts as obstacle when close overhead
      if(d < nearestDist)
        {
         nearestDist = d; nearestTf = t; nearestKind = OBS_HTFKIJUN;
         nearestLine = -1; nearestPrice = K;
        }
     }

   // --- veto weighting (REQ-10.7 / REQ-10.10) ---
   if(nearestTf >= 0 && nearestDist < MinRoomToMove)
     {
      string kindStr = ObsKindName(nearestKind, nearestTf, nearestLine);
      if(nearestTf == IDX_D1 && AllowNearD1Obstacle)
        {
         r.sizeFactor = NearD1SizeFactor;              // Q10.4 downgrade path
         r.reason = StringFormat("near-D1 obstacle %s at %.2f (%.2f ATR) — size reduced to %.0f%%",
                                 kindStr, nearestPrice, nearestDist, r.sizeFactor * 100.0);
         LogPipe(s, "stage4: " + r.reason);
        }
      else
        {
         r.veto = true;
         r.reason = StringFormat("vetoed: %s overhead at %.2f (%.2f ATR < MinRoomToMove %.2f)",
                                 kindStr, nearestPrice, nearestDist, MinRoomToMove);
         return;                                       // REQ-10.11: caller logs
        }
     }

   // --- target selection (REQ-10.12): nearest of H4/D1 flat magnets and H4
   // swing highs/lows in the trade direction at >= MinRoomToMove; else
   // open-ended (target 0; exit rules manage the trade). ---
   double bestT = DBL_MAX;
   for(int t = IDX_D1; t <= IDX_H4; t++)
      for(int i = 0; i < g_magN[s][t]; i++)
        {
         double p = g_mag[s][t][i].price;
         if((dir > 0 && p <= c) || (dir < 0 && p >= c))
            continue;
         double d = MathAbs(p - c) / atr;
         if(d < MinRoomToMove || d > ObstacleScanRange)
            continue;
         if(d < bestT)
           {
            bestT = d;
            r.target = p;
            r.targetDistATR = d;
            r.targetDesc = ObsKindName(OBS_FLAT, t, g_mag[s][t][i].lineType);
           }
        }
   for(int i = 0; i < g_swingN[s][IDX_H4]; i++)
     {
      if(dir > 0 && (!g_swing[s][IDX_H4][i].isHigh || g_swing[s][IDX_H4][i].price <= c))
         continue;
      if(dir < 0 && (g_swing[s][IDX_H4][i].isHigh || g_swing[s][IDX_H4][i].price >= c))
         continue;
      double p = g_swing[s][IDX_H4][i].price;
      double d = MathAbs(p - c) / atr;
      if(d < MinRoomToMove || d > ObstacleScanRange)
         continue;
      if(d < bestT)
        {
         bestT = d;
         r.target = p;
         r.targetDistATR = d;
         r.targetDesc = ObsKindName(OBS_SWING, IDX_H4, -1);
        }
     }

   if(nearestTf >= 0)
      r.reason = StringFormat("nearest obstacle %s at %.2f (%.2f ATR); target: %s%s",
                              ObsKindName(nearestKind, nearestTf, nearestLine), nearestPrice, nearestDist,
                              r.targetDesc, r.target > 0 ? StringFormat(" %.2f (%.2f ATR)", r.target, r.targetDistATR) : "");
   else
      r.reason = StringFormat("no obstacle within %.1f ATR — price unconditionally free (REQ-10.8); target: %s",
                              ObstacleScanRange, r.targetDesc);
  }

// S6 overlay (file 02 §4, Q2.4 resolved: target-selection only). Looks for a
// qualifying flat H4/D1 magnet in the trade direction within
// [MinMagnetDistance, MaxMagnetDistance] ATR; if found, it becomes the target.
bool ApplyS6Overlay(int s, int dir, double atr, ObsResult &r)
  {
   if(!EnableS6Overlay || atr <= 0)
      return false;
   double c = iClose(g_syms[s], PERIOD_H4, 1);
   double best = DBL_MAX;
   double bestPrice = 0.0;
   int bestTf = -1, bestLine = -1;
   for(int t = IDX_D1; t <= IDX_H4; t++)
      for(int i = 0; i < g_magN[s][t]; i++)
        {
         double p = g_mag[s][t][i].price;
         if((dir > 0 && p <= c) || (dir < 0 && p >= c))
            continue;
         double d = MathAbs(p - c) / atr;
         if(d < MinMagnetDistance || d > MaxMagnetDistance)
            continue;
         if(d < best)
           {
            best = d; bestPrice = p; bestTf = t;
            bestLine = g_mag[s][t][i].lineType;
           }
        }
   if(bestTf < 0)
      return false;
   r.target = bestPrice;
   r.targetDistATR = best;
   r.targetDesc = "S6-magnet " + ObsKindName(OBS_FLAT, bestTf, bestLine);
   return true;
  }

//+------------------------------------------------------------------+
//| Rejection candle (file 02 §3)                                    |
//+------------------------------------------------------------------+
// REQ-2.1/2.2: bullish rejection at level L on the last closed H4 bar —
// touched/pierced L (with buffer), closed back above it, and formed either a
// pin bar or an engulfing pattern. Direction-symmetric.
bool RejectionCandle(int s, int dir, double L)
  {
   string sym = g_syms[s];
   double o = iOpen(sym, PERIOD_H4, 1),  c = iClose(sym, PERIOD_H4, 1);
   double h = iHigh(sym, PERIOD_H4, 1),  l = iLow(sym, PERIOD_H4, 1);
   double o2 = iOpen(sym, PERIOD_H4, 2), c2 = iClose(sym, PERIOD_H4, 2);
   if(o <= 0 || c <= 0 || h <= 0 || l <= 0)
      return false;
   double range = h - l;
   if(range <= 0)
      return false;
   double buf = RejectTouchBuffer * SymbolInfoDouble(sym, SYMBOL_POINT);

   if(dir > 0)
     {
      if(!(l <= L + buf && c > L))
         return false;
      double lowerWick = MathMin(o, c) - l;
      bool pin = (lowerWick >= PinWickRatio * range) && (c >= h - PinCloseZone * range);
      bool engulf = (MathMin(o, c) <= MathMin(o2, c2) && MathMax(o, c) >= MathMax(o2, c2) && c > o2);
      return pin || engulf;
     }
   else
     {
      if(!(h >= L - buf && c < L))
         return false;
      double upperWick = h - MathMax(o, c);
      bool pin = (upperWick >= PinWickRatio * range) && (c <= l + PinCloseZone * range);
      bool engulf = (MathMin(o, c) <= MathMin(o2, c2) && MathMax(o, c) >= MathMax(o2, c2) && c < o2);
      return pin || engulf;
     }
  }

//+------------------------------------------------------------------+
//| Scenario detectors (file 02 §4)                                  |
//+------------------------------------------------------------------+
// All read the last closed H4 bar (shift 1). Written for longs (dir=+1),
// exact mirrors for shorts. Values struct avoids repeated buffer reads.
struct H4Vals
  {
   double o, h, l, c;      // evaluated bar OHLC
   double T, K;            // tenkan / kijun at evaluated bar
   double cloudTop, cloudBot;
   bool   ok;
  };

H4Vals GetH4Vals(int s, int shift)
  {
   H4Vals v;
   v.ok = false;
   string sym = g_syms[s];
   v.o = iOpen(sym, PERIOD_H4, shift);
   v.h = iHigh(sym, PERIOD_H4, shift);
   v.l = iLow(sym, PERIOD_H4, shift);
   v.c = iClose(sym, PERIOD_H4, shift);
   if(v.o <= 0 || v.c <= 0)
      return v;
   double sa, sb;
   if(!LineAt(s, IDX_H4, BUF_TENKAN, shift, v.T))  return v;
   if(!LineAt(s, IDX_H4, BUF_KIJUN, shift, v.K))   return v;
   if(!CloudAtChart(s, IDX_H4, shift, sa, sb))     return v;
   v.cloudTop = MathMax(sa, sb);
   v.cloudBot = MathMin(sa, sb);
   v.ok = true;
   return v;
  }

// S1 core condition set at a given shift: full price + chikou stack plus
// chikou freedom. Used at shift 1 and shift 2 for the transition test —
// computing the previous bar's state from history (instead of a stored flag)
// makes S1 restart-safe per REQ-5.7: no false "fresh transition" after a
// terminal restart.
bool S1CoreAt(int s, int dir, double atr, int shift)
  {
   H4Vals v = GetH4Vals(s, shift);
   if(!v.ok)
      return false;
   int cp = shift + InpKijun;
   double Tc, Kc, sac, sbc;
   if(!LineAt(s, IDX_H4, BUF_TENKAN, cp, Tc))  return false;
   if(!LineAt(s, IDX_H4, BUF_KIJUN, cp, Kc))   return false;
   if(!CloudAtChart(s, IDX_H4, cp, sac, sbc))  return false;
   double cTopC = MathMax(sac, sbc), cBotC = MathMin(sac, sbc);
   double chikou = v.c;

   if(dir > 0)
     {
      if(!(v.c > v.T && v.c > v.K && v.c > v.cloudTop))
         return false;
      if(!(chikou > Tc && chikou > Kc && chikou > cTopC))
         return false;
     }
   else
     {
      if(!(v.c < v.T && v.c < v.K && v.c < v.cloudBot))
         return false;
      if(!(chikou < Tc && chikou < Kc && chikou < cBotC))
         return false;
     }
   return ChikouFreeAt(s, dir, atr, shift);
  }

// S1 — Full Breakout: core satisfied on the just-closed bar AND NOT on the
// previous closed bar (fresh transition, not stale alignment).
bool ScenS1(int s, int dir, double atr)
  {
   return S1CoreAt(s, dir, atr, 1) && !S1CoreAt(s, dir, atr, 2);
  }

// S2 — Kijun Bounce: price still above the cloud, rejection candle at kijun.
// Chikou requirement is ChikouFree only (Q2.2 as specced) — checked centrally
// at pipeline stage 3 (REQ-10.6).
bool ScenS2(int s, int dir, double atr)
  {
   H4Vals v = GetH4Vals(s, 1);
   if(!v.ok)
      return false;
   if(dir > 0 && !(v.c > v.cloudTop))
      return false;
   if(dir < 0 && !(v.c < v.cloudBot))
      return false;
   return RejectionCandle(s, dir, v.K);
  }

// S3 — Tenkan Bounce: as S2 at tenkan, with momentum-structure guard T>K.
bool ScenS3(int s, int dir, double atr)
  {
   H4Vals v = GetH4Vals(s, 1);
   if(!v.ok)
      return false;
   if(dir > 0 && !(v.c > v.cloudTop && v.T > v.K))
      return false;
   if(dir < 0 && !(v.c < v.cloudBot && v.T < v.K))
      return false;
   return RejectionCandle(s, dir, v.T);
  }

// S4 — Cloud Bounce: bar dipped into the cloud and closed back out, OR a
// rejection candle at the cloud boundary. Flat SSB at/below the touch is
// flagged in logs (strengthens signal) but not required.
bool ScenS4(int s, int dir, double atr, string &note)
  {
   H4Vals v = GetH4Vals(s, 1);
   if(!v.ok)
      return false;
   bool hit;
   if(dir > 0)
      hit = (v.l <= v.cloudTop && v.c > v.cloudTop) || RejectionCandle(s, dir, v.cloudTop);
   else
      hit = (v.h >= v.cloudBot && v.c < v.cloudBot) || RejectionCandle(s, dir, v.cloudBot);
   if(!hit)
      return false;
   // flat-SSB flag: any H4 flat SSB magnet at/inside the touched boundary
   double boundary = (dir > 0) ? v.cloudTop : v.cloudBot;
   for(int i = 0; i < g_magN[s][IDX_H4]; i++)
      if(g_mag[s][IDX_H4][i].lineType == LINE_SSB)
         if((dir > 0 && g_mag[s][IDX_H4][i].price <= boundary + FlatTolerance * SymbolInfoDouble(g_syms[s], SYMBOL_POINT)) ||
            (dir < 0 && g_mag[s][IDX_H4][i].price >= boundary - FlatTolerance * SymbolInfoDouble(g_syms[s], SYMBOL_POINT)))
           {
            note = StringFormat(" [flat SSB support at %.2f — strong]", g_mag[s][IDX_H4][i].price);
            break;
           }
   return true;
  }

// S5 — Cloud Breakout: previous closed bar inside or beyond the cloud against
// the direction, current closed bar out of it. Chikou freedom is checked at
// stage 3 (matters most here per the spec note).
bool ScenS5(int s, int dir, double atr)
  {
   H4Vals v1 = GetH4Vals(s, 1);
   H4Vals v2 = GetH4Vals(s, 2);
   if(!v1.ok || !v2.ok)
      return false;
   if(dir > 0)
      return (v2.c <= v2.cloudTop) && (v1.c > v1.cloudTop);
   else
      return (v2.c >= v2.cloudBot) && (v1.c < v1.cloudBot);
  }

// REQ-2.3: priority-ordered dispatcher S1 -> S5 -> S2 -> S4 -> S3, first
// enabled match wins. REQ-2.4: per-scenario enable inputs. REQ-2.8: when
// verbose, every detection (including disabled/outprioritized ones) is logged.
int DetectScenario(int s, int dir, double atr, string &note)
  {
   note = "";
   string s4note = "";
   bool m1 = ScenS1(s, dir, atr);
   bool m5 = ScenS5(s, dir, atr);
   bool m2 = ScenS2(s, dir, atr);
   bool m4 = ScenS4(s, dir, atr, s4note);
   bool m3 = ScenS3(s, dir, atr);

   if(VerboseScenarioLog && (m1 || m2 || m3 || m4 || m5))
      LogPipe(s, StringFormat("stage2 detections dir=%s: S1=%d S5=%d S2=%d S4=%d S3=%d%s",
                              dir > 0 ? "LONG" : "SHORT", m1, m5, m2, m4, m3, s4note));

   if(m1 && EnableS1) return 1;
   if(m5 && EnableS5) return 5;
   if(m2 && EnableS2) return 2;
   if(m4 && EnableS4) { note = s4note; return 4; }
   if(m3 && EnableS3) return 3;
   return 0;
  }

//+------------------------------------------------------------------+
//| Session gate (file 11)                                           |
//+------------------------------------------------------------------+
// REQ-11.1/11.2: the entry pipeline runs on the CLOSE of H4 bars whose OPEN
// hour (broker time) is in SessionBarOpenHours — Q11.1 resolved to the spec
// default "close of the session bar": with "12,16" signals fire at 16:00 and
// 20:00 broker time on the closed London / NY bars respectively.
bool SessionOK(int s, string &why)
  {
   datetime ot = iTime(g_syms[s], PERIOD_H4, 1);
   if(ot <= 0)
     {
      why = "no H4 bar time";
      return false;
     }
   MqlDateTime dt;
   TimeToStruct(ot, dt);
   bool inList = false;
   for(int i = 0; i < g_sessN; i++)
      if(g_sessHours[i] == dt.hour)
        {
         inList = true;
         break;
        }
   if(!inList)
     {
      why = StringFormat("closed bar opened %02d:00 — outside session hours", dt.hour);
      return false;
     }
   if(ExcludeFriday16Bar && dt.day_of_week == 5 && dt.hour == 16)
     {
      why = "Friday 16:00 bar excluded (Q11.3 weekend-gap guard)";
      return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//| Sizing & order placement (file 04)                               |
//+------------------------------------------------------------------+
// Q4.1 default: fixed single order (LotsFixed / OrdersPerSignal); optional
// equity-tier table via EquityTiers input (REQ-4.1). Q4.2/Q4.3: no
// strength/ATR scaling in v1 (only the near-D1 size factor from file 10).
void GetSizing(double &lots, int &orders)
  {
   lots = LotsFixed;
   orders = OrdersPerSignal;
   if(g_tierN == 0)
      return;
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   for(int i = 0; i < g_tierN; i++)
      if(eq >= g_tierEq[i])
        {
         lots = g_tierLots[i];
         orders = g_tierOrd[i];
        }
  }

// Pipeline stage 6. REQ-4.2: magic already set in OnInit. REQ-4.3: SL from
// the hard-stop backstop (exit Candidate 6), TP only when UseHardTP. REQ-4.4:
// the batch counts as open if at least one order fills.
bool PlaceEntry(int s, int dir, int scen, ObsResult &obs, double atr, bool s6)
  {
   string sym = g_syms[s];
   double lots;
   int orders;
   GetSizing(lots, orders);
   lots = NormVolume(sym, lots * obs.sizeFactor);
   if(lots <= 0 || orders <= 0)
     {
      LogPipe(s, "stage6: sizing produced no volume — entry aborted");
      return false;
     }

   double price = (dir > 0) ? SymbolInfoDouble(sym, SYMBOL_ASK) : SymbolInfoDouble(sym, SYMBOL_BID);
   double sl = 0.0, tp = 0.0;
   if(UseHardStop && atr > 0)
      sl = NormPrice(sym, (dir > 0) ? price - StopATRMult * atr : price + StopATRMult * atr);
   if(UseHardTP && obs.target > 0)
      tp = NormPrice(sym, obs.target);

   string comment = ScenName(scen) + (s6 ? "+S6" : "");
   int filled = 0;
   for(int i = 0; i < orders; i++)
     {
      bool ok = (dir > 0)
                ? trade.Buy(lots, sym, 0.0, sl, tp, comment)
                : trade.Sell(lots, sym, 0.0, sl, tp, comment);
      uint rc = trade.ResultRetcode();
      if(ok && (rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_DONE_PARTIAL || rc == TRADE_RETCODE_PLACED))
         filled++;
      else
         LogPipe(s, StringFormat("stage6: order %d/%d failed, retcode=%u (%s)", i + 1, orders, rc, trade.ResultRetcodeDescription()));
     }

   if(filled > 0)                                      // REQ-4.4
     {
      g_state[s]     = dir;
      g_entryScen[s] = scen;
      g_entryTime[s] = TimeCurrent();
      g_target[s]    = obs.target;
      string msg = StringFormat("ENTRY %s %s %s%s lots=%.2f x%d target=%s",
                                sym, dir > 0 ? "LONG" : "SHORT", ScenName(scen), s6 ? "+S6" : "",
                                lots, filled,
                                obs.target > 0 ? StringFormat("%.2f (%.2f ATR)", obs.target, obs.targetDistATR) : "open-ended");
      Notify(msg);                                     // prompt 8: symbol, direction, scenario, target, distance
      return true;
     }
   LogPipe(s, "stage6: no orders filled — state stays flat (REQ-4.4)");
   return false;
  }

//+------------------------------------------------------------------+
//| Entry pipeline (file 02 §1 / REQ-2.6)                            |
//+------------------------------------------------------------------+
// Fixed stage order: HTF context -> scenario -> freedom -> target/obstacle
// -> session -> sizing. Any failure aborts and logs stage + reason. The
// session gate sits at stage 5 by default so vetoed-scenario logging still
// captures what WOULD have fired outside session hours (file 11 §3);
// SessionGateFirst moves it to stage 0.
void EvaluateEntry(int s)
  {
   if(g_state[s] != 0)                                 // REQ-2.5: no re-entry while open
      return;

   string why;
   if(SessionGateFirst && EnableSessionFilter && !SessionOK(s, why))
     {
      if(VerboseScenarioLog)
         LogPipe(s, "stage0 (session-first): " + why);
      return;
     }

   // stage 1 — HTF context (REQ-2.7 / REQ-1.5). Note REQ-1.6: H4 alignment is
   // not a separate precondition; each scenario imposes its own H4 structure.
   int dir = HTFContext(s);
   if(VerboseScenarioLog)
      LogPipe(s, StringFormat("stage1: align MN1=%d W1=%d D1=%d H4=%d -> context=%s",
                              g_align[s][IDX_MN1], g_align[s][IDX_W1], g_align[s][IDX_D1], g_align[s][IDX_H4],
                              dir == 0 ? "none" : (dir > 0 ? "LONG" : "SHORT")));
   if(dir == 0)
      return;

   double atr = AtrH4(s);
   if(atr <= 0)
     {
      LogPipe(s, "stage1: ATR unavailable/zero — evaluation skipped");
      return;
     }

   // stage 2 — scenario detection
   string note;
   int scen = DetectScenario(s, dir, atr, note);
   if(scen == 0)
      return;

   // stage 3 — freedom to move (REQ-10.6: ChikouFree required by every
   // scenario; REQ-10.2: tenkan stretch guard)
   if(!ChikouFreeAt(s, dir, atr, 1))
     {
      LogPipe(s, StringFormat("%s detected but vetoed at stage3: chikou not free", ScenName(scen)));
      return;
     }
   if(!TenkanStretchOK(s, atr, why))
     {
      LogPipe(s, StringFormat("%s detected but vetoed at stage3: %s", ScenName(scen), why));
      return;
     }

   // stage 4 — obstacle map & target (file 10 §5-6)
   ObsResult obs;
   EvaluateObstacles(s, dir, atr, obs);
   LogPipe(s, StringFormat("stage4 [%s]: %s", ScenName(scen), obs.reason));   // REQ-10.11
   if(obs.veto)
      return;
   bool s6 = ApplyS6Overlay(s, dir, atr, obs);
   if(s6 && VerboseScenarioLog)
      LogPipe(s, StringFormat("S6 overlay: target -> %s %.2f (%.2f ATR)", obs.targetDesc, obs.target, obs.targetDistATR));

   // stage 5 — session gate (REQ-11.1, placement per file 11 §3)
   if(!SessionGateFirst && EnableSessionFilter && !SessionOK(s, why))
     {
      LogPipe(s, StringFormat("%s valid but vetoed at stage5: %s", ScenName(scen), why));
      return;
     }

   // stage 6 — sizing & order placement
   PlaceEntry(s, dir, scen, obs, atr, s6);
  }

//+------------------------------------------------------------------+
//| Exit engine (file 03)                                            |
//+------------------------------------------------------------------+
// REQ-3.2: close every position for the symbol under our magic, reset state.
// REQ-3.5: log/alert symbol, closed direction, and the rule that fired.
void DoExit(int s, string rule)
  {
   string sym = g_syms[s];
   int dir = g_state[s];
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != sym)
         continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic)   // REQ-3.6
         continue;
      if(!trade.PositionClose(ticket))
         LogPipe(s, StringFormat("exit: failed to close ticket %I64u, retcode=%u", ticket, trade.ResultRetcode()));
     }
   g_state[s] = 0;
   g_entryScen[s] = 0;
   g_entryTime[s] = 0;
   g_target[s] = 0;
   Notify(StringFormat("EXIT %s closed %s — rule: %s", sym, dir > 0 ? "LONG" : "SHORT", rule));
  }

// H4-gated exits (REQ-3.3: once per newly closed H4 bar). Q3.3 resolved:
// enabled exit rules apply uniformly regardless of which scenario entered.
void EvaluateExitsH4(int s)
  {
   int dir = g_state[s];
   if(dir == 0)
      return;
   string sym = g_syms[s];

   // Candidate 2 — H4 kijun cross
   if(ExitH4KijunCross)
     {
      double c = iClose(sym, PERIOD_H4, 1), K;
      if(c > 0 && LineAt(s, IDX_H4, BUF_KIJUN, 1, K))
         if((dir > 0 && c < K) || (dir < 0 && c > K))
           {
            DoExit(s, "Candidate 2 — H4 kijun cross");
            return;
           }
     }

   // Candidate 4 — H4 cloud re-entry
   if(ExitCloudReentryH4)
     {
      double c = iClose(sym, PERIOD_H4, 1), sa, sb;
      if(c > 0 && CloudAtChart(s, IDX_H4, 1, sa, sb))
        {
         double ct = MathMax(sa, sb), cb = MathMin(sa, sb);
         if(c <= ct && c >= cb)
           {
            DoExit(s, "Candidate 4 — H4 cloud re-entry");
            return;
           }
        }
     }

   // Candidate 3 — realignment loss: any of the four TFs flips out of the
   // position direction (uses the cached alignment refreshed in UpdateCaches).
   if(ExitRealignLoss)
     {
      for(int t = 0; t < TF_COUNT; t++)
         if(g_align[s][t] != dir)
           {
            DoExit(s, StringFormat("Candidate 3 — realignment loss on %s", TfName(t)));
            return;
           }
     }

   // Candidate 5 — chikou re-obstruction
   if(ExitChikouReobstruct)
     {
      double atr = AtrH4(s);
      if(atr > 0 && !ChikouFreeAt(s, dir, atr, 1))
        {
         DoExit(s, "Candidate 5 — chikou re-obstructed");
         return;
        }
     }

   // Candidate 7 — time-based exit
   if(MaxHoldH4Bars > 0 && g_entryTime[s] > 0)
     {
      int held = iBarShift(sym, PERIOD_H4, g_entryTime[s]);
      if(held >= MaxHoldH4Bars)
        {
         DoExit(s, StringFormat("Candidate 7 — max hold %d H4 bars reached", MaxHoldH4Bars));
         return;
        }
     }
  }

// D1-gated exits (REQ-5.3: independent gate on new closed Daily bars).
// Never session-gated (REQ-11.4) — positions are managed around the clock.
void EvaluateExitsD1(int s)
  {
   int dir = g_state[s];
   if(dir == 0)
      return;
   string sym = g_syms[s];

   // Candidate 1 — Daily kijun cross (primary default, Q3.1)
   if(ExitDailyKijunCross)
     {
      double c = iClose(sym, PERIOD_D1, 1), K;
      if(c > 0 && LineAt(s, IDX_D1, BUF_KIJUN, 1, K))
         if((dir > 0 && c < K) || (dir < 0 && c > K))
           {
            DoExit(s, "Candidate 1 — Daily kijun cross");
            return;
           }
     }

   // Candidate 4 — D1 cloud re-entry
   if(ExitCloudReentryD1)
     {
      double c = iClose(sym, PERIOD_D1, 1), sa, sb;
      if(c > 0 && CloudAtChart(s, IDX_D1, 1, sa, sb))
        {
         double ct = MathMax(sa, sb), cb = MathMin(sa, sb);
         if(c <= ct && c >= cb)
           {
            DoExit(s, "Candidate 4 — D1 cloud re-entry");
            return;
           }
        }
     }
  }

//+------------------------------------------------------------------+
//| State sync / restart recovery (file 05)                          |
//+------------------------------------------------------------------+
// REQ-5.4/5.6: reconstruct per-symbol state from open positions under our
// magic at init and periodically, so a terminal/EA restart never loses track
// of open trades. REQ-5.7: scenario/transition tracking is NOT recoverable —
// recovered positions get scenario 0 and their broker open time, and entry
// edge detection re-derives previous-bar state from history.
void SyncStateSym(int s)
  {
   string sym = g_syms[s];
   int dir = 0;
   datetime earliest = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      ulong ticket = PositionGetTicket(i);
      if(ticket == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) != sym)
         continue;
      if(PositionGetInteger(POSITION_MAGIC) != InpMagic)
         continue;
      long type = PositionGetInteger(POSITION_TYPE);
      dir = (type == POSITION_TYPE_BUY) ? 1 : -1;
      datetime t = (datetime)PositionGetInteger(POSITION_TIME);
      if(earliest == 0 || t < earliest)
         earliest = t;
     }
   if(dir == 0 && g_state[s] != 0)
     {
      LogPipe(s, "state sync: positions gone (SL/TP or manual close) — reset to flat");
      g_state[s] = 0;
      g_entryScen[s] = 0;
      g_entryTime[s] = 0;
      g_target[s] = 0;
     }
   else if(dir != 0 && g_state[s] == 0)
     {
      g_state[s] = dir;
      g_entryScen[s] = 0;                              // unknown after restart (REQ-5.7)
      g_entryTime[s] = earliest;
      LogPipe(s, StringFormat("state sync: recovered open %s position (opened %s)",
                              dir > 0 ? "LONG" : "SHORT", TimeToString(earliest)));
     }
   else if(dir != 0 && dir != g_state[s])
     {
      LogPipe(s, "state sync: direction mismatch with open positions — corrected");
      g_state[s] = dir;
     }
  }

//+------------------------------------------------------------------+
//| Equity alert (file 06)                                           |
//+------------------------------------------------------------------+
// REQ-6.1: persistent account-scoped baseline. REQ-6.2: on the configured
// weekday, alert when profit over baseline exceeds the trigger, suggesting a
// withdrawal. REQ-6.3: at most once per calendar day. REQ-6.6/Q6.1: H4-gated
// (caller runs this on new H4 bars). Q6.2: floating equity by default,
// switchable to balance via AlertUseFloatingEquity.
void InitEquityBaseline()
  {
   long login = AccountInfoInteger(ACCOUNT_LOGIN);
   g_gvBase = StringFormat("IchiGoldH4.Base.%I64d", login);
   g_gvDay  = StringFormat("IchiGoldH4.AlertDay.%I64d", login);
   double cur = AlertUseFloatingEquity ? AccountInfoDouble(ACCOUNT_EQUITY) : AccountInfoDouble(ACCOUNT_BALANCE);
   if(ResetEquityBaseline || !GlobalVariableCheck(g_gvBase))
     {
      GlobalVariableSet(g_gvBase, cur);
      PrintFormat(LOG_PREFIX + "equity baseline set to %.2f (%s)", cur, ResetEquityBaseline ? "reset requested" : "first run");
     }
  }

void EquityAlertCheck()
  {
   if(!EnableEquityAlert)
      return;
   MqlDateTime dt;
   TimeToStruct(TimeCurrent(), dt);
   if(dt.day_of_week != EquityCheckDay)
      return;
   double cur = AlertUseFloatingEquity ? AccountInfoDouble(ACCOUNT_EQUITY) : AccountInfoDouble(ACCOUNT_BALANCE);
   double base = GlobalVariableCheck(g_gvBase) ? GlobalVariableGet(g_gvBase) : cur;
   double profit = cur - base;
   if(profit < MinProfitTrigger)
      return;
   long today = (long)(TimeCurrent() / 86400);
   if(GlobalVariableCheck(g_gvDay) && (long)GlobalVariableGet(g_gvDay) == today)
      return;                                          // REQ-6.3: once per calendar day
   GlobalVariableSet(g_gvDay, (double)today);
   Notify(StringFormat("Weekly equity check: profit %.2f over baseline %.2f — suggested withdrawal %.2f (%.0f%% of profit)",
                       profit, base, profit * WithdrawPct / 100.0, WithdrawPct));   // REQ-6.2/6.4
  }

//+------------------------------------------------------------------+
//| Per-symbol processing & event handlers                           |
//+------------------------------------------------------------------+
// REQ-5.1/5.2: entries evaluate once per newly closed H4 bar per symbol.
// REQ-5.3: exits gate independently on their own timeframe's bar closes.
void ProcessSymbol(int s)
  {
   string sym = g_syms[s];

   UpdateCaches(s);                                    // never session-gated (REQ-11.5)

   // D1 exit gate
   datetime d1t = iTime(sym, PERIOD_D1, 0);
   if(d1t > 0 && d1t != g_lastD1Exit[s])
     {
      g_lastD1Exit[s] = d1t;
      SyncStateSym(s);
      EvaluateExitsD1(s);
     }

   // H4 exit gate + equity alert clock
   datetime h4t = iTime(sym, PERIOD_H4, 0);
   if(h4t > 0 && h4t != g_lastH4Exit[s])
     {
      g_lastH4Exit[s] = h4t;
      SyncStateSym(s);                                 // REQ-5.6: periodic re-sync
      EvaluateExitsH4(s);
      if(s == 0)
         EquityAlertCheck();                           // account-level, clocked once (REQ-6.6)
     }

   // H4 entry gate (initialized to the current bar at OnInit — Q5.1)
   if(h4t > 0 && h4t != g_lastH4Entry[s])
     {
      g_lastH4Entry[s] = h4t;
      EvaluateEntry(s);
     }
  }

void ProcessAll()
  {
   for(int s = 0; s < g_symCount; s++)
      ProcessSymbol(s);
  }

int OnInit()
  {
   trade.SetExpertMagicNumber(InpMagic);               // REQ-4.2 / REQ-3.6

   if(!ParseSymbols())
      return INIT_FAILED;
   ParseSessionHours();
   if(g_sessN == 0 && EnableSessionFilter)
     {
      Print(LOG_PREFIX + "SessionBarOpenHours parsed to an empty list with the filter enabled — no entries would ever fire");
      return INIT_FAILED;
     }
   ParseEquityTiers();

   for(int s = 0; s < g_symCount; s++)
     {
      for(int t = 0; t < TF_COUNT; t++)
        {
         g_ich[s][t] = iIchimoku(g_syms[s], g_tfs[t], InpTenkan, InpKijun, InpSenkouB);   // REQ-1.2
         if(g_ich[s][t] == INVALID_HANDLE)
           {
            PrintFormat(LOG_PREFIX + "failed to create Ichimoku handle for %s %s", g_syms[s], TfName(t));
            return INIT_FAILED;
           }
        }
      g_atr[s] = iATR(g_syms[s], PERIOD_H4, ATRPeriod);
      if(g_atr[s] == INVALID_HANDLE)
        {
         PrintFormat(LOG_PREFIX + "failed to create ATR handle for %s", g_syms[s]);
         return INIT_FAILED;
        }

      g_state[s] = 0;
      g_entryScen[s] = 0;
      g_entryTime[s] = 0;
      g_target[s] = 0;
      g_lastH4Entry[s] = iTime(g_syms[s], PERIOD_H4, 0);   // Q5.1: wait for a fresh close
      g_lastH4Exit[s]  = 0;                            // exits evaluate immediately
      g_lastD1Exit[s]  = 0;
      for(int t = 0; t < TF_COUNT; t++)
        {
         g_align[s][t] = 0;
         g_alignBar[s][t] = 0;
         g_mapBar[s][t] = 0;
         g_magN[s][t] = 0;
         g_swingN[s][t] = 0;
        }

      // REQ-1.7 / Q7.2: warn (don't fail) when MN1/W1 history is too shallow —
      // affected TFs will simply report "no alignment" per REQ-1.8.
      int need = 2 + 2 * InpKijun + MathMax(InpSenkouB, InpKijun) + 2;
      if(Bars(g_syms[s], PERIOD_MN1) < need)
         PrintFormat(LOG_PREFIX + "WARNING %s: only %d MN1 bars (< %d needed) — MN1 will read as no-alignment (REQ-1.8)",
                     g_syms[s], Bars(g_syms[s], PERIOD_MN1), need);
      if(Bars(g_syms[s], PERIOD_W1) < need)
         PrintFormat(LOG_PREFIX + "WARNING %s: only %d W1 bars (< %d needed) — W1 will read as no-alignment (REQ-1.8)",
                     g_syms[s], Bars(g_syms[s], PERIOD_W1), need);

      SyncStateSym(s);                                 // REQ-5.6: restart recovery
     }

   InitEquityBaseline();

   // REQ-11.3: make the active session configuration visible
   string hrs = "";
   for(int i = 0; i < g_sessN; i++)
      hrs += StringFormat("%s%02d:00", i > 0 ? ", " : "", g_sessHours[i]);
   PrintFormat(LOG_PREFIX + "Session bars: %s broker time (filter %s, gate %s, Friday-16 excluded: %s)",
               hrs, EnableSessionFilter ? "ON" : "OFF",
               SessionGateFirst ? "stage 0" : "stage 5",
               ExcludeFriday16Bar ? "yes" : "no");
   PrintFormat(LOG_PREFIX + "Evaluation moment (Q11.1): CLOSE of the session bars — signals fire when the 12:00/16:00 bars close (16:00/20:00 broker time)");

   EventSetTimer(30);                                  // fallback clock: bar detection even without incoming ticks
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   for(int s = 0; s < g_symCount; s++)
     {
      for(int t = 0; t < TF_COUNT; t++)
         if(g_ich[s][t] != INVALID_HANDLE)
            IndicatorRelease(g_ich[s][t]);             // REQ-1.2: release in OnDeinit
      if(g_atr[s] != INVALID_HANDLE)
         IndicatorRelease(g_atr[s]);
     }
  }

void OnTick()
  {
   ProcessAll();
  }

void OnTimer()
  {
   ProcessAll();
  }
//+------------------------------------------------------------------+
