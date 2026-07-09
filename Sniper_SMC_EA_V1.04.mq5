//+------------------------------------------------------------------+
//|                                             Sniper_SMC_EA_V1.03.mq5 |
//|                        SMC/ICT Sniper Architecture                |
//|                              Symbol-Agnostic SMC Architecture     |
//+------------------------------------------------------------------+
#property copyright "Your Name"
#property link      "https://www.example.com"
#property version   "1.04"
#property description "Sniper SMC EA V1.04 — OB-LD / TDCE / ARPE / VPIN / Hurst"
#property description "Build: 2026-07-08 | Quantitative Liquidity & Execution Pulse"
#property description "Institutional-grade SMC/ICT engine. Symbol-agnostic."

// --- Trade permission ---
#property script_show_inputs

//+------------------------------------------------------------------+
//| Input Parameters                                                  |
//+------------------------------------------------------------------+
input ENUM_TIMEFRAMES InpHighTF = PERIOD_H1;  // High timeframe (POI identification)
input ENUM_TIMEFRAMES InpLowTF  = PERIOD_M1;  // Low timeframe (CHoCH detection)
input int InpBarsToFetch         = 100;       // Number of historical bars to keep in memory
input bool InpUseNewsFilter      = false;     // Enable/disable file-based news restriction
input int InpNewsRefreshSeconds  = 1;         // News control file refresh interval
input int InpSMCLookbackBars     = 90;        // Closed HTF bars scanned for SMC setup
input int InpSMCSwingStrength    = 2;         // Bars left/right required for a swing
input int InpSMCSessionStartHour = 0;         // Previous session start hour, broker time
input int InpSMCSessionStartMin  = 0;         // Previous session start minute, broker time
input int InpSMCSessionEndHour   = 8;         // Previous session end hour, broker time
input int InpSMCSessionEndMin    = 0;         // Previous session end minute, broker time
input double InpSMCEqualLevelTolerancePips = 2.0;   // EQH/EQL max distance
input int InpSMCEqualLevelMinBarsApart     = 3;     // Minimum bars between equal swings
input double InpSMCSweepMaxPiercePips      = 1.0;   // Minimum liquidity pierce
input double InpSMCSweepMaxPiercePips      = 25.0;  // Maximum valid liquidity pierce
input double InpSMCRejectionMinWickPips    = 2.0;   // Minimum rejection wick
input double InpSMCRejectionWickBodyRatio  = 1.5;   // Wick must exceed body by this multiple
input double InpSMCRejectionWickRangeRatio = 0.45;  // Wick must be this fraction of range
input int InpSMCMSSMaxBarsAfterSweep       = 12;    // Max bars from sweep to MSS
input int InpSMCMSSSwingSearchBars         = 16;    // Swing search depth for MSS
input double InpSMCMSSBreakPips            = 0.5;   // Body close beyond swing
input int InpSMCDisplacementAvgBars        = 10;    // Average range window
input double InpSMCDisplacementATRMultiple = 1.15;  // Body multiple of average range
input double InpSMCDisplacementBodyRatio   = 0.60;  // Body/range minimum
input double InpSMCInvalidationBufferPips  = 0.5;   // Close-through invalidation buffer
input int InpSMCMaxUsedZones               = 100;   // Used POI key memory
input bool InpSMCDrawStructures            = true;  // Draw institutional SMC zones
input bool InpSMCDeleteMitigatedZones      = false; // Delete instead of dim mitigated zones
input int InpSMCVisualExtendBars           = 80;    // Bars to extend structure rectangles
input int InpSMCMaxVisualZones             = 120;   // Maximum active visual structures

// --- Production Trading Parameters ---
input ENUM_TIMEFRAMES InpTrendTF1 = PERIOD_H4;   // Primary trend filter TF
input ENUM_TIMEFRAMES InpTrendTF2 = PERIOD_H1;   // Secondary trend filter TF
input int InpTrendEMAPeriod = 50;                // EMA period for trend bias
input double InpRiskPercent = 1.0;               // Risk % per trade (0.1-5.0)
input double InpSnowballGrowthRate = 0.1;        // Snowball: lot growth per 10% gain
input double InpPartialTPRatio = 2.0;            // RR ratio for 50% partial close
input double InpPartialTPClosePct = 50.0;        // % volume to close at partial TP
input int InpATRPeriod = 14;                     // ATR period for volatility scaling
input double InpMaxLotSize = 10.0;               // Maximum lot size cap
input double InpMinLotSize = 0.01;               // Minimum lot size floor
input string InpNewsBiasFile = "g_news_bias.txt";// AI news bias filename (Python)
input int InpSlippage = 50;                      // Max slippage in points
input bool InpUseTrailingStop = true;            // Enable ATR-based trailing stop
input double InpTrailATRMultiplier = 2.0;        // ATR multiplier for trailing stop distance

// --- V1.02: Chrono-Switch Engine (ICT Killzone hours) ---
input bool   InpUseICTHours          = true;     // Enable ICT session-based switching
input int    InpLondonKZStartHour    = 8;        // London Killzone start hour (broker time)
input int    InpLondonKZStartMin     = 0;        // London Killzone start minute
input int    InpLondonKZEndHour      = 10;       // London Killzone end hour
input int    InpLondonKZEndMin       = 0;        // London Killzone end minute
input int    InpNewYorkKZStartHour   = 13;       // NY Killzone start hour (broker time)
input int    InpNewYorkKZStartMin    = 0;        // NY Killzone start minute
input int    InpNewYorkKZEndHour     = 16;       // NY Killzone end hour
input int    InpNewYorkKZEndMin      = 0;        // NY Killzone end minute
input int    InpAsianKZStartHour     = 1;        // Asian Killzone start hour (broker time)
input int    InpAsianKZStartMin      = 0;        // Asian Killzone start minute
input int    InpAsianKZEndHour       = 4;        // Asian Killzone end hour
input int    InpAsianKZEndMin        = 0;        // Asian Killzone end minute

// --- V1.02: News-Flash AI Pullback & Staleness Guard ---
input int    InpNewsPreCloseMinutes  = 5;        // Minutes before news to pause new entries
input int    InpNewsSpikeWaitSeconds = 120;      // Seconds to wait after event for spike to settle
input double InpNewsBiasThreshold    = 0.7;      // Minimum |bias| to trigger news-flash mode
input int    InpBiasMaxAgeSeconds    = 300;      // Max bias file age (seconds) before fallback to 0.0

// --- V1.02: Neutral Market — Pure Technical Mode ---
input double InpTechnicalModeLotPct  = 0.5;      // Lot size multiplier when AI bias = 0.0 (neutral)

// --- V1.02: Speed Engine — event-driven re-scan ---
input int    InpMaxCHoCHScanBars     = 10;       // Max M1 bars to scan for CHoCH (speed)

// --- V1.03: OB Liquidity Decay (LD) ---
input double InpZoneHalfLifeHours    = 3.0;      // Hours until zone strength halves
input int    InpMaxRetestsBeforeExpiry = 3;      // Retests before zone is expired
input double InpMinZoneStrength      = 0.30;     // Minimum strength (0-1) to consider zone valid

// --- V1.03: Tick-Density Chrono-Expansion (TDCE) ---
input int    InpTDCEWindowSeconds    = 10;       // Rolling window for tick density (max 20)
input double InpTDCEThresholdMult    = 0.5;      // Density must exceed MA * this for ICT confirm
input bool   InpUseTickDensityGate   = true;     // Gate ICT mode with tick-density validation

// --- V1.03: Adaptive Risk Pulse Engine (ARPE) ---
input int    InpSpreadAvgBars        = 50;       // Bars for average spread EMA
input double InpToxicSpreadMult      = 2.0;      // Spread multiple above avg = toxic
input double InpToxicLotMult         = 0.25;     // Lot reduction in toxic conditions
input bool   InpSkipOnExtremeToxic   = true;     // Skip trade when spread > 3x avg

// --- V1.04: VPIN + Hurst inputs ---
input double InpVPINToxicThreshold   = 0.75;     // VPIN above this = block new entries
input double InpVPINSweepThreshold   = 0.55;     // VPIN above this + normal spread = 0.25x lot
input double InpHurstMRThreshold     = 0.45;     // Below this = mean-reversion regime
input double InpHurstTrendThreshold  = 0.55;     // Above this = trending regime

//+------------------------------------------------------------------+
//| All file I/O uses MQL5 sandboxed File* functions (MQL5\Files\)    |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| Global Constants & Enums                                          |
//+------------------------------------------------------------------+
// State machine: tracks where price is relative to POI and trigger
enum ENUM_SNIPER_STATE
  {
   OUTSIDE_POI,            // Price has not entered the zone of interest
   INSIDE_POI,             // Price is inside the POI, waiting for a CHoCH
   TRIGGERED               // CHoCH confirmed; entry triggered (reset required)
  };

enum ENUM_SMC_DIRECTION
  {
   SMC_DIR_NONE    = 0,
   SMC_DIR_BULLISH = 1,
   SMC_DIR_BEARISH = -1
  };

enum ENUM_SMC_LEVEL_SIDE
  {
   SMC_LEVEL_BUY_SIDE  = 1,
   SMC_LEVEL_SELL_SIDE = -1
  };

enum ENUM_SMC_OB_VARIANT
  {
   SMC_OB_STANDARD = 0,
   SMC_OB_BREAKER = 1,
   SMC_OB_MITIGATION = 2,
   SMC_OB_REJECTION = 3
  };

enum ENUM_SMC_FVG_VARIANT
  {
   SMC_FVG_STANDARD = 0,
   SMC_FVG_INVERSION = 1,
   SMC_FVG_IMPLIED = 2
  };

enum ENUM_SMC_VISUAL_KIND
  {
   SMC_VISUAL_OB = 0,
   SMC_VISUAL_FVG = 1,
   SMC_VISUAL_POI = 2
  };

enum ENUM_NEWS_STATE
  {
   NEWS_STATE_NORMAL,            // No active news event
   NEWS_STATE_PRE_EVENT,         // Pre-news: bias just changed, pause entries
   NEWS_STATE_SPIKE,             // Post-news: initial volatility spike
   NEWS_STATE_RETRACEMENT        // Post-news: watching for retracement entry
  };

struct SMCLiquidityLevel
  {
   double price;
   int side;
   string source;
   datetime time;
  };

struct SMCDetectedSweep
  {
   int direction;
   int index;
   double levelPrice;
   string levelSource;
   datetime levelTime;
   datetime sweepTime;
  };

struct SMCPOICandidate
  {
   int direction;
   double low;
   double high;
   double obLow;
   double obHigh;
   double fvgLow;
   double fvgHigh;
   int sweepIndex;
   int mssIndex;
   int obIndex;
   int fvgIndex;
   int obVariant;
   int fvgVariant;
   string key;
  };

struct SMCVisualZone
  {
   string key;
   string rectName;
   string labelName;
   string label;
   int kind;
   int variant;
   int direction;
   double low;
   double high;
   datetime startTime;
   datetime endTime;
   bool mitigated;
   datetime creationTime;       // V1.03: time zone was first created
   int      retestCount;        // V1.03: number of times price has retested this zone
  };

//+------------------------------------------------------------------+
//| Global Variables (clean, no magic numbers)                        |
//+------------------------------------------------------------------+
// Data arrays for the two timeframes
MqlRates m_ratesHigh[];   // High TF candle data
MqlRates m_ratesLow[];    // Low TF candle data
double m_highOpen[];
double m_highHigh[];
double m_highLow[];
double m_highClose[];
datetime m_highTime[];
int m_highBarsAvailable = 0;

// State
ENUM_SNIPER_STATE m_state;           // Current sniper state
bool m_ratesFetched;                 // Safety flag – true when both arrays are filled
bool IsHighNewsDay = false;          // File-based news filter status
datetime m_lastNewsFileCheck = 0;    // Last local time the news file was checked
bool m_newsFileLoaded = false;       // Prevents repeated startup/status logs
bool m_newsFilterLogged = false;    // V1.04a: one-time news-filter log
string m_lastNewsSignalValue = "";   // Last raw news control value
string m_usedPoiKeys[];
datetime m_usedPoiKeyTimes[];
string m_activePoiKey = "";
double m_activePoiLow = 0.0;
double m_activePoiHigh = 0.0;
int m_activePoiDirection = SMC_DIR_NONE;
SMCVisualZone m_visualZones[];

// Trade execution & position tracking
struct TradeTracker
  {
   long   ticket;            // Position ticket
   double entryPrice;        // Entry price
   double slPrice;           // Stop loss
   double partialTPPrice;    // Price for 50% partial close
   bool   partialClosed;     // True after 50% closure
   double lotSize;           // Position lot size
   int    direction;         // SMC_DIR_BULLISH or BEARISH
   datetime openTime;        // Open time
  };

double m_gNewsBias = 0.0;           // AI news bias: +1.0 = bullish USD, -1.0 = bearish USD, 0 = neutral
int    m_trendBias = SMC_DIR_NONE;  // Multi-TF trend direction
double m_atrValue = 0.0;            // Current ATR value
TradeTracker m_trades[];            // Open trade registry
datetime m_lastBiasFileRead = 0;    // Last news bias file check
int m_magicNumber = 250725;         // EA magic number
double m_snowballBaseEquity = 0.0;  // Equity baseline for snowball calc

// --- V1.02: Chrono-Switch state ---
bool   m_isICTHours      = false;   // True when current time is within ICT killzone
bool   m_ictModeActive   = false;   // Which algorithm the EA is currently using
datetime m_lastModeUpdateTime = 0;  // V1.04b: last M1 candle when mode was updated

// --- V1.02: News-Flash state machine ---
ENUM_NEWS_STATE m_newsState      = NEWS_STATE_NORMAL;
datetime        m_newsEventTime  = 0;        // Time when bias was last changed
datetime        m_newsStateSince = 0;        // Time when current news state began
double          m_newsBiasAtEvent = 0.0;     // Bias value captured at state entry
double          m_retraceEntryPrice = 0.0;   // Calculated retracement entry price
double          m_retraceSLPrice   = 0.0;    // Calculated retracement stop loss
double          m_retraceTPPrice   = 0.0;    // Calculated retracement take profit
bool            m_retraceQuoteFilled = false;// True when retracement zone has been quoted

// --- V1.02: Speed Engine — cache last HTF bar to avoid re-scanning ---
datetime m_lastHTFBarTime = 0;       // Time of last scanned HTF bar (0 = force scan)

// --- V1.03: Tick-Density Chrono-Expansion (TDCE) ---
ulong    m_tdcBuffer[20];           // Ring buffer of tick counts per second
uint     m_tdcIndex = 0;            // Current ring position
datetime m_tdcSecond = 0;           // Current second being counted
int      m_tdcSize = 0;             // Entries populated in buffer

// --- V1.03: Adaptive Risk Pulse Engine (ARPE) ---
double   m_avgSpread = 0.0;         // Rolling average spread (price units)
bool     m_avgSpreadInit = false;   // Whether avg spread has been seeded

// --- V1.04: VPIN + Hurst engine cache ---
double   m_gVpin  = 0.5;            // VPIN toxicity [0.0, 1.0], default cautious
double   m_gHurst = 0.5;            // Hurst exponent [0.1, 0.9], default neutral

// --- V1.04: Tick feed file for Python bridge ---
datetime m_lastTickFeedWrite = 0;   // Last time tick_feed.txt was written

//+------------------------------------------------------------------+
//| Read news_signal.txt from MQL5\Files\ (sandboxed)                 |
//+------------------------------------------------------------------+
void CheckNewsFile()
  {
   string news_value = "0";

   ResetLastError();
   int hFile = FileOpen("news_signal.txt", FILE_READ|FILE_TXT, ';', CP_UTF8);
   if(hFile != INVALID_HANDLE)
     {
      news_value = FileReadString(hFile);
      StringTrimLeft(news_value);
      StringTrimRight(news_value);
      FileClose(hFile);
     }

   bool signalHighNews = (StringLen(news_value) > 0 && StringSubstr(news_value, 0, 1) == "1");
   bool statusChanged = (!m_newsFileLoaded || news_value != m_lastNewsSignalValue);

   m_lastNewsSignalValue = news_value;
   m_newsFileLoaded = true;
   m_lastNewsFileCheck = TimeLocal();
   IsHighNewsDay = (InpUseNewsFilter && signalHighNews);

   if(!statusChanged)
      return;

   if(!InpUseNewsFilter)
     {
      if(!m_newsFilterLogged)
        {
         Print("NEWS FILTER DISABLED - TRADING LOGIC ACTIVE");
         m_newsFilterLogged = true;
        }
      return;
     }

   if(IsHighNewsDay)
      Print("NEWS FILTER: High Impact News Today! Trading Restricted.");
   else
      Print("NEWS FILTER: Safe to trade.");
  }
//+------------------------------------------------------------------+
//| Refresh news file only when the configured interval has elapsed   |
//+------------------------------------------------------------------+
void RefreshNewsFileIfDue()
  {
   if(InpNewsRefreshSeconds <= 0 ||
      m_lastNewsFileCheck == 0 ||
      TimeLocal() - m_lastNewsFileCheck >= InpNewsRefreshSeconds)
      CheckNewsFile();
  }

//+------------------------------------------------------------------+
//| Helper to scan double values from JSON content                   |
//+------------------------------------------------------------------+
double GetJsonDoubleValue(string json, string key, double default_val)
  {
   // Search for the key inside double quotes, e.g. "bias"
   string search_key = "\"" + key + "\"";
   int key_pos = StringFind(json, search_key);
   if(key_pos < 0)
     {
      // Fallback search without quotes
      key_pos = StringFind(json, key);
      if(key_pos < 0)
         return default_val;
     }

   // Find the colon ':' after the key
   int colon_pos = StringFind(json, ":", key_pos + StringLen(key));
   if(colon_pos < 0)
      return default_val;

   // Extract the substring after the colon
   int start_pos = colon_pos + 1;
   int len = StringLen(json);

   // Skip spaces, tabs, colons
   while(start_pos < len)
     {
      ushort ch = StringGetCharacter(json, start_pos);
      if(ch == ' ' || ch == '\t' || ch == '\r' || ch == '\n' || ch == ':')
         start_pos++;
      else
         break;
     }

   // Find the end of the numeric value (terminated by comma, closing brace, space, etc.)
   int end_pos = start_pos;
   while(end_pos < len)
     {
      ushort ch = StringGetCharacter(json, end_pos);
      if((ch >= '0' && ch <= '9') || ch == '.' || ch == '-' || ch == '+')
         end_pos++;
      else
         break;
     }

   if(end_pos == start_pos)
      return default_val;

   string val_str = StringSubstr(json, start_pos, end_pos - start_pos);
   return StringToDouble(val_str);
  }

//+------------------------------------------------------------------+
//| Read news bias, VPIN, and Hurst values from Python bridge JSON  |
//+------------------------------------------------------------------+
void ReadNewsBiasFromFile()
  {
   ResetLastError();
   int hFile = FileOpen(InpNewsBiasFile, FILE_READ | FILE_SHARE_READ | FILE_TXT | FILE_ANSI);
   if(hFile == INVALID_HANDLE)
      return;

   // Check file age for staleness guard
   datetime last_mod = (datetime)FileGetInteger(hFile, FILE_MODIFY_DATE);
   if(TimeLocal() - last_mod > InpBiasMaxAgeSeconds)
     {
      m_gNewsBias = 0.0;
      m_gVpin = 0.5;
      m_gHurst = 0.5;
      FileClose(hFile);
      return;
     }

   string content = "";
   while(!FileIsEnding(hFile))
     {
      content += FileReadString(hFile);
     }
   FileClose(hFile);

   StringTrimLeft(content);
   StringTrimRight(content);

   if(StringLen(content) == 0)
      return;

   // Parse fields using our JSON scanning helper
   m_gNewsBias = GetJsonDoubleValue(content, "bias", m_gNewsBias);
   m_gVpin     = GetJsonDoubleValue(content, "vpin", m_gVpin);
   m_gHurst    = GetJsonDoubleValue(content, "hurst", m_gHurst);
  }

//+------------------------------------------------------------------+
//| Write tick feed for Python bridge (VPIN + Hurst)                 |
//+------------------------------------------------------------------+
void WriteTickFeedForBridge()
  {
   MqlTick last_tick;
   if(!SymbolInfoTick(_Symbol, last_tick))
      return;

   int fileHandle = FileOpen("tick_feed.txt", FILE_WRITE | FILE_SHARE_READ | FILE_TXT | FILE_ANSI);
   if(fileHandle != INVALID_HANDLE)
     {
      string content = DoubleToString(last_tick.bid, _Digits) + "," + DoubleToString((double)last_tick.tick_volume, 0);
      FileWriteString(fileHandle, content);
      FileClose(fileHandle);
     }
  }

//+------------------------------------------------------------------+
//| Trade result logger (CSV)                                         |
//+------------------------------------------------------------------+
void LogTradeResult(datetime time, string symbol, long magic, ENUM_DEAL_TYPE type, double profit, string comment)
  {
   ResetLastError();
   int fileHandle = FileOpen("trade_history.csv",
                             FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ | FILE_SHARE_WRITE,
                             ',');
   if(fileHandle == INVALID_HANDLE)
     {
      Print("TRADE LOG: Failed to open trade_history.csv. Error code: ", GetLastError());
      return;
     }

   if(FileSize(fileHandle) == 0)
      FileWrite(fileHandle, "DateTime", "Symbol", "MagicNumber", "Type", "ProfitLoss", "Comment");

   FileSeek(fileHandle, 0, SEEK_END);

   string timeStr = TimeToString(time, TIME_DATE | TIME_SECONDS);
   string typeStr = (type == DEAL_TYPE_BUY ? "Buy" :
                     type == DEAL_TYPE_SELL ? "Sell" :
                     EnumToString(type));
   FileWrite(fileHandle, timeStr, symbol, IntegerToString(magic), typeStr, DoubleToString(profit, 2), comment);
   FileClose(fileHandle);
  }
//+------------------------------------------------------------------+
//| V1.04a: Activity Ledger — writes key events to sniper_activity.log|
//+------------------------------------------------------------------+
void LogActivity(string message)
  {
   ResetLastError();
   int hFile = FileOpen("sniper_activity.log", FILE_READ|FILE_WRITE|FILE_TXT, ';', CP_UTF8);
   if(hFile == INVALID_HANDLE) return;
   FileSeek(hFile, 0, SEEK_END);
   string line = TimeToString(TimeCurrent(), TIME_DATE|TIME_SECONDS) + " | " + message;
   FileWrite(hFile, line);
   FileClose(hFile);
  }
//+------------------------------------------------------------------+
//| Expert initialization function                                    |
//+------------------------------------------------------------------+
int OnInit()
  {
   CheckNewsFile();
   EventSetTimer(1);

//--- Symbol-agnostic: no hardcoded symbol checks; works on any instrument

//--- Reset the state machine
   m_state = OUTSIDE_POI;
   m_ratesFetched = false;

//--- Set array as series (default behaviour for CopyRates)
   ArraySetAsSeries(m_ratesHigh, true);
   ArraySetAsSeries(m_ratesLow, true);

//--- Initial data fetch (will be refreshed in OnTick as well)
   if(!FetchAllRates())
      Print("Error: Failed to initialise rate data. Check timeframes and symbol availability.");
   else
      m_ratesFetched = true;

//--- Read initial news bias & multi-TF trend
   ReadNewsBiasFromFile();
   m_trendBias = CheckMultiTimeframeBias();
   m_atrValue = CalculateATR();
   LoadSnowballEquity();

//--- V1.03: seed ARPE average spread
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   m_avgSpread = ask - bid;
   m_avgSpreadInit = true;

      LogActivity("EA initialised — V1.04a");
   Print("Sniper SMC EA V1.04 initialised successfully. [OB-LD + TDCE + ARPE + VPIN + Hurst]");
   Print("PRODUCTION: Magic=", m_magicNumber,
         " Trend=", (m_trendBias == SMC_DIR_BULLISH ? "Bullish" : m_trendBias == SMC_DIR_BEARISH ? "Bearish" : "Neutral"),
         " NewsBias=", m_gNewsBias,
         " VPIN=", m_gVpin, " Hurst=", m_gHurst,
         " Equity=", m_snowballBaseEquity);
   return(INIT_SUCCEEDED);
  }
//+------------------------------------------------------------------+
//| Expert deinitialization function                                  |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   LogActivity("EA deinitialised. Reason: " + IntegerToString(reason));
   Print("Sniper SMC EA V1.04 removed. Reason code: ", reason);
   EventKillTimer();
   DeleteAllSMCVisualObjects();
   DeleteDashboard();
   // Cleanup arrays
   ArrayFree(m_ratesHigh);
   ArrayFree(m_ratesLow);
   ArrayFree(m_highOpen);
   ArrayFree(m_highHigh);
   ArrayFree(m_highLow);
   ArrayFree(m_highClose);
   ArrayFree(m_highTime);
   SaveSnowballEquity();
   ArrayFree(m_usedPoiKeys);
   ArrayFree(m_usedPoiKeyTimes);
   ArrayFree(m_visualZones);
  }
//+------------------------------------------------------------------+
//| Timer event                                                       |
//+------------------------------------------------------------------+
void OnTimer()
  {
   RefreshNewsFileIfDue();
   ReadNewsBiasFromFile();
   ManageNewsFlashState();
   ManageOpenPositions();
   PruneOldPOIKeys();
  }
//+------------------------------------------------------------------+
//| V1.02: News-Flash state machine                                    |
//+------------------------------------------------------------------+
void ManageNewsFlashState()
  {
   switch(m_newsState)
     {
      case NEWS_STATE_NORMAL:
        {
         double absBias = MathAbs(m_gNewsBias);
         if(absBias >= InpNewsBiasThreshold && absBias > 0.0)
           {
            m_newsState = NEWS_STATE_PRE_EVENT;
            m_newsEventTime = TimeCurrent();
            m_newsStateSince = TimeCurrent();
            m_newsBiasAtEvent = m_gNewsBias;
            Print("NEWS-FLASH: Strong bias (", m_gNewsBias, ") — PRE-EVENT (", InpNewsPreCloseMinutes, "min pause)");
           }
         break;
        }

      case NEWS_STATE_PRE_EVENT:
        {
         if(TimeCurrent() - m_newsStateSince >= InpNewsPreCloseMinutes * 60)
           {
            m_newsState = NEWS_STATE_SPIKE;
            m_newsStateSince = TimeCurrent();
            m_retraceQuoteFilled = false;
            Print("NEWS-FLASH: Pause ended — SPIKE wait (", InpNewsSpikeWaitSeconds, "s)");
           }
         if(m_gNewsBias == 0.0)
           {
            m_newsState = NEWS_STATE_NORMAL;
            Print("NEWS-FLASH: Bias reset — returning to normal");
           }
         break;
        }

      case NEWS_STATE_SPIKE:
        {
         if(TimeCurrent() - m_newsStateSince >= InpNewsSpikeWaitSeconds)
           {
            m_newsState = NEWS_STATE_RETRACEMENT;
            m_newsStateSince = TimeCurrent();
            Print("NEWS-FLASH: Spike settled — RETRACEMENT watch active");
           }
         if(m_gNewsBias == 0.0)
           {
            m_newsState = NEWS_STATE_NORMAL;
            Print("NEWS-FLASH: Bias reset during spike — returning to normal");
           }
         break;
        }

      case NEWS_STATE_RETRACEMENT:
        {
         if(ExecuteNewsRetracement())
           {
            m_newsState = NEWS_STATE_NORMAL;
            Print("NEWS-FLASH: Retracement entry executed");
           }
         if(m_gNewsBias == 0.0)
           {
            m_newsState = NEWS_STATE_NORMAL;
            Print("NEWS-FLASH: Bias reset during retracement — aborting");
           }
         break;
        }
     }
  }
//+------------------------------------------------------------------+
//| V1.02: News retracement entry — wait for pullback into FVG/OB     |
//+------------------------------------------------------------------+
bool ExecuteNewsRetracement()
  {
   if(m_retraceQuoteFilled)
      return false;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double currentPrice = (bid + ask) / 2.0;
   int tradeDir = (m_newsBiasAtEvent > 0.0) ? SMC_DIR_BEARISH : SMC_DIR_BULLISH;

//--- Check if a valid POI exists in the bias direction
   if(m_activePoiKey == "" || m_activePoiDirection != tradeDir)
      return false;

   if(!PriceInsideSMCZone(currentPrice, m_activePoiLow, m_activePoiHigh))
      return false;

//--- We are inside the retracement zone — execute
   double entryPrice = (tradeDir == SMC_DIR_BULLISH) ? ask : bid;
   double slPrice = (tradeDir == SMC_DIR_BULLISH) ? m_activePoiLow : m_activePoiHigh;
   double slBuffer = SMCPips(InpSMCInvalidationBufferPips);
   slPrice += (tradeDir == SMC_DIR_BULLISH) ? -slBuffer : slBuffer;
   double slDistance = MathAbs(entryPrice - slPrice);
   if(slDistance <= _Point)
      return false;

   double lot = CalculateSMDynamicLotSize(slDistance);
   if(lot < InpMinLotSize)
      return false;

//--- V1.04 ARPE for news-flash
   double currSpread = SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(!m_avgSpreadInit || m_avgSpread <= 0.0)
     { m_avgSpread = currSpread; m_avgSpreadInit = true; }
   else
      m_avgSpread = m_avgSpread * 0.95 + currSpread * 0.05;

   double spreadRatio = (m_avgSpread > 0.0) ? currSpread / m_avgSpread : 1.0;
   double arpeScalar = ARPE_GetLotScalar(m_gVpin, spreadRatio);
   if(arpeScalar == 0.0)
     {
      Print("NEWS-FLASH ARPE: VPIN=", m_gVpin, " sprd=", DoubleToString(spreadRatio,1),
            "x — blocked");
      return false;
     }
   lot *= arpeScalar;
   double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   int volDigits = (lotStep > 0) ? (int)MathRound(-MathLog10(lotStep)) : 2;
   lot = NormalizeDouble(lot, volDigits);
   if(arpeScalar < 1.0)
      Print("NEWS-FLASH ARPE: scalar=", arpeScalar, " lot=", lot);
   if(lot < InpMinLotSize) return false;

   MqlTradeRequest req = {};
   MqlTradeResult  res = {};
   req.action   = TRADE_ACTION_DEAL;
   req.symbol   = _Symbol;
   req.volume   = lot;
   req.type     = (tradeDir == SMC_DIR_BULLISH) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL;
   req.price    = entryPrice;
   req.sl       = slPrice;
   req.deviation = InpSlippage;
   req.magic    = m_magicNumber;
   req.comment  = "NewsFlash";

   ResetLastError();
   if(!OrderSend(req, res))
     {
      Print("NEWS-FLASH: OrderSend FAILED. Error: ", GetLastError(), " Retcode: ", res.retcode);
      return false;
     }

   Print("NEWS-FLASH: Retracement entry. Ticket: ", res.order,
         " Dir: ", (tradeDir == SMC_DIR_BULLISH ? "Buy" : "Sell"),
         " Lot: ", lot, " Entry: ", entryPrice, " SL: ", slPrice);

   m_retraceQuoteFilled = true;
   m_retraceEntryPrice = entryPrice;
   m_retraceSLPrice = slPrice;

//--- Register trade tracker for partial TP & trailing stop management
   int idx = ArraySize(m_trades);
   ArrayResize(m_trades, idx + 1);
   m_trades[idx].ticket = (long)res.order;
   m_trades[idx].entryPrice = entryPrice;
   m_trades[idx].slPrice = slPrice;
   m_trades[idx].direction = tradeDir;
   m_trades[idx].lotSize = lot;
   m_trades[idx].partialClosed = false;
   m_trades[idx].openTime = TimeCurrent();
   double rrDist = slDistance * InpPartialTPRatio;
   m_trades[idx].partialTPPrice = (tradeDir == SMC_DIR_BULLISH) ? entryPrice + rrDist : entryPrice - rrDist;
   return true;
  }
//+------------------------------------------------------------------+
//| Expert tick function — V1.03 Hybrid Speed Engine + TDCE + ARPE   |
//+------------------------------------------------------------------+
void OnTick()
  {
//--- V1.03 TDCE: count ticks per second (non-blocking, O(1))
   datetime curSec = TimeCurrent();
   if(curSec != m_tdcSecond)
     {
      m_tdcSecond = curSec;
      m_tdcIndex = (m_tdcIndex + 1) % 20;
      m_tdcBuffer[m_tdcIndex] = 0;
      if(m_tdcSize < 20) m_tdcSize++;
     }
   m_tdcBuffer[m_tdcIndex]++;

//--- V1.04: write tick feed for Python bridge (VPIN + Hurst)
   WriteTickFeedForBridge();

//--- Keep the external news-control state fresh
   RefreshNewsFileIfDue();

//--- Trading restriction: only applies when the news filter is explicitly enabled
   if(InpUseNewsFilter && IsHighNewsDay)
      return;

//--- V1.02: News-Flash state — pre-event and spike pause all trading
   if(m_newsState == NEWS_STATE_PRE_EVENT || m_newsState == NEWS_STATE_SPIKE)
     {
      UpdateAllVisualZoneStates(0);
      DrawDashboard();
      return;
     }

//--- Safety: refresh candle data on every tick
   if(!FetchAllRates())
     {
      Print("Failed to fetch rates. Skipping tick.");
      return;
     }
   m_ratesFetched = true;

//--- V1.02 Speed Engine: detect new HTF bar to gate expensive scans
   datetime currentHTFBar = iTime(_Symbol, InpHighTF, 0);
   bool newHTFBar = (currentHTFBar != m_lastHTFBarTime);
   if(newHTFBar)
      m_lastHTFBarTime = currentHTFBar;

//--- Refresh multi-timeframe trend bias on new bars
   static datetime lastTrendCheck = 0;
   datetime trendCheckTime = iTime(_Symbol, InpTrendTF1, 0);
   if(trendCheckTime != lastTrendCheck)
     {
      lastTrendCheck = trendCheckTime;
      m_trendBias = CheckMultiTimeframeBias();
      m_atrValue = CalculateATR();
     }

//--- V1.03 Chrono-Switch + TDCE: validate ICT hours with tick-density
   m_isICTHours = IsWithinICTKillzone();
   if(InpUseTickDensityGate && m_isICTHours && m_tdcSize >= 3)
     {
      double curDensity = (double)m_tdcBuffer[m_tdcIndex];
      double avgDensity = 0;
      for(int d = 0; d < m_tdcSize; d++)
         avgDensity += (double)m_tdcBuffer[d];
      avgDensity /= (double)m_tdcSize;
if(curDensity < avgDensity * InpTDCEThresholdMult)
           m_isICTHours = false;
     }
//--- V1.04b: debounce mode change — only update at new M1 candle
   datetime m1Time = iTime(_Symbol, PERIOD_M1, 0);
   if(m1Time != m_lastModeUpdateTime)
     {
      m_lastModeUpdateTime = m1Time;
      m_ictModeActive = m_isICTHours;
     }

//--- Get current Bid/Ask for price checks
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double currentPrice = (bid + ask) / 2.0;

//--- V1.02 State machine (ICT/SMC via CheckHighTimeframePOI)
   switch(m_state)
     {
      case OUTSIDE_POI:
         if(CheckHighTimeframePOI(currentPrice, newHTFBar))
           {
            LogActivity("State: OUTSIDE_POI -> INSIDE_POI");
            m_state = INSIDE_POI;
           }
         break;

      case INSIDE_POI:
         if(!CheckHighTimeframePOI(currentPrice, newHTFBar))
           {
            LogActivity("State: INSIDE_POI -> OUTSIDE_POI");
            m_state = OUTSIDE_POI;
           }
         else if(CheckLowTimeframeCHoCH())
           {
            LogActivity("CHoCH triggered — executing entry");
            ExecuteSniperEntry();
            m_state = TRIGGERED;
           }
         break;

      case TRIGGERED:
         ResetActivePOI();
         m_state = OUTSIDE_POI;
         break;
     }

//--- Update SMC zone visualization mitigation status
   UpdateAllVisualZoneStates(currentPrice);

//--- Redraw the on-chart dashboard
   DrawDashboard();
  }
//+------------------------------------------------------------------+
//| Trade transaction event                                           |
//+------------------------------------------------------------------+
void OnTradeTransaction(const MqlTradeTransaction &trans,
                        const MqlTradeRequest &request,
                        const MqlTradeResult &result)
  {
   if(trans.type != TRADE_TRANSACTION_DEAL_ADD)
      return;

   ulong dealTicket = trans.deal;
   if(dealTicket == 0)
      return;

   if(!HistoryDealSelect(dealTicket))
      return;

   ENUM_DEAL_ENTRY dealEntry = (ENUM_DEAL_ENTRY)HistoryDealGetInteger(dealTicket, DEAL_ENTRY);
   if(dealEntry != DEAL_ENTRY_OUT && dealEntry != DEAL_ENTRY_INOUT && dealEntry != DEAL_ENTRY_OUT_BY)
      return;

   double profit = HistoryDealGetDouble(dealTicket, DEAL_PROFIT)
                   + HistoryDealGetDouble(dealTicket, DEAL_SWAP)
                   + HistoryDealGetDouble(dealTicket, DEAL_COMMISSION);
   string symbol = HistoryDealGetString(dealTicket, DEAL_SYMBOL);
   ENUM_DEAL_TYPE dealType = (ENUM_DEAL_TYPE)HistoryDealGetInteger(dealTicket, DEAL_TYPE);

   LogTradeResult((datetime)HistoryDealGetInteger(dealTicket, DEAL_TIME),
                  symbol,
                  HistoryDealGetInteger(dealTicket, DEAL_MAGIC),
                  dealType,
                  profit,
                  HistoryDealGetString(dealTicket, DEAL_COMMENT));
  }
//+------------------------------------------------------------------+
//| Data collection: fetch rates for both timeframes                  |
//+------------------------------------------------------------------+
bool FetchAllRates()
  {
//--- Copy High Timeframe rates (latest bars first because series flag is set)
   int copiedHigh = CopyRates(_Symbol, InpHighTF, 0, InpBarsToFetch, m_ratesHigh);
   if(copiedHigh <= 0)
     {
      Print("Error copying High TF rates. Error code: ", GetLastError());
      return false;
     }
   SyncHighTimeframeArrays(copiedHigh);
//--- Copy Low Timeframe rates
   int copiedLow = CopyRates(_Symbol, InpLowTF, 0, InpBarsToFetch, m_ratesLow);
   if(copiedLow <= 0)
     {
      Print("Error copying Low TF rates. Error code: ", GetLastError());
      return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//| V1.02: ICT Killzone time checking                                 |
//+------------------------------------------------------------------+
bool TimeWithinRange(int currentMin, int startHour, int startMin, int endHour, int endMin)
  {
   int start = startHour * 60 + startMin;
   int end   = endHour * 60 + endMin;

   if(start < end)
      return (currentMin >= start && currentMin < end);

   return (currentMin >= start || currentMin < end);
  }

bool IsWithinICTKillzone()
  {
   if(!InpUseICTHours)
      return false;

   MqlDateTime dt;
   TimeCurrent(dt);
   int cur = dt.hour * 60 + dt.min;
   if(TimeWithinRange(cur, InpLondonKZStartHour, InpLondonKZStartMin, InpLondonKZEndHour, InpLondonKZEndMin))
      return true;
   if(TimeWithinRange(cur, InpNewYorkKZStartHour, InpNewYorkKZStartMin, InpNewYorkKZEndHour, InpNewYorkKZEndMin))
      return true;
   if(TimeWithinRange(cur, InpAsianKZStartHour, InpAsianKZStartMin, InpAsianKZEndHour, InpAsianKZEndMin))
      return true;
   return false;
  }
//+------------------------------------------------------------------+
//| High Timeframe POI engine (Liquidity -> MSS -> FVG/OB mitigation)          |
//+------------------------------------------------------------------+