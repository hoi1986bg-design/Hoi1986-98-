//+------------------------------------------------------------------+
//|                                             MMIndicatorBot.mq5   |
//|                                                        hoi1986   |
//|                                                                  |
//| BOT 4 KHUNG M5 / M15 / M30 / H1 ĐÃ TÍCH HỢP SẴN CHỈ BÁO           |
//| "MarketMaker Full Suite". Chỉ cần MỘT file .ex5 này: không cần   |
//| file chỉ báo, không cần bật "Allow DLL imports".                 |
//|                                                                  |
//| BỘ CHỈ BÁO BÊN TRONG (đối chiếu từng mũi tên với chỉ báo gốc)     |
//|  - Phiên Á 00:00-07:00 UTC: đỉnh ASIA H, đáy ASIA L.             |
//|  - PFL (BUY) : nến thủng ASIA L hơn 0.1 ATR rồi đóng cửa trên    |
//|    ASIA L. PFH (SELL): ngược lại tại ASIA H.                     |
//|  - Điểm 50-100: độ sâu cú quét, EMA5/13, xu hướng EMA, biên độ   |
//|    phiên Á, cấp ngày (RISE/FALL level). Mặc định lấy từ 60 điểm. |
//|  - SL = đáy/đỉnh ngày -/+ 0.2 ATR. TP = biên phiên Á đối diện    |
//|    và 2R: cái gần là TP1, cái xa là TP2.                         |
//|                                                                  |
//| LUẬT VÀO LỆNH                                                    |
//|  - Mỗi khung một lệnh riêng, vào ngay khi nến có mũi tên đóng.   |
//|  - Chỉ vào khi XU HƯỚNG RÕ theo các EMA của chỉ báo.             |
//|  - Bật/tắt từng khung, BUY, SELL, bộ lọc ngay trên bảng.         |
//|                                                                  |
//| QUẢN LÝ LỆNH                                                     |
//|  - SL ẢO: sàn không thấy. Sàn chỉ thấy SL CỨU HỘ đặt xa hơn.     |
//|  - Lãi từ 2.5 giá: KHÓA LÃI, mức khóa bám theo giá.              |
//|  - Chạm TP1: chốt một phần. Chạm TP2: chốt hết.                  |
//|                                                                  |
//| Chạy mọi sàn: tự nhận hậu tố symbol, số lẻ, kiểu khớp lệnh,      |
//| stops/freeze level, lot min/step, tài khoản USD/CENT/ECN,        |
//| Hedging và Netting.                                              |
//+------------------------------------------------------------------+
#property copyright   "hoi1986"
#property version     "2.00"
#property description "Bot 4 khung M5, M15, M30, H1 đã tích hợp sẵn bộ chỉ báo MarketMaker Full Suite."
#property description "Không cần file chỉ báo, không cần bật DLL. SL ảo, khóa lãi từ 2.5 giá, chốt TP1/TP2 của chỉ báo."
#property description "Gắn vào MỘT chart vàng (khung nào cũng được) và bật Algo Trading."

#resource "\\Indicators\\MMB_EMA.ex5"

#define EA_NAME    "MM BOT 4 KHUNG"
#define EA_VERSION "2.00"
#define PFX        "MMB_"
#define NTF        4
#define WARMUP     5000

//--- lý do đóng lệnh
#define WHY_NONE   0
#define WHY_SL     1
#define WHY_LOCK   2
#define WHY_TP2    3
#define WHY_FLIP   4
#define WHY_FRIDAY 5
#define WHY_DAY    6
#define WHY_HAND   7

//--- kết quả một tín hiệu của chỉ báo
#define RES_OPEN   0
#define RES_TP     1
#define RES_SL     2
#define RES_FLIP   3

#define C_BG     C'14,16,22'
#define C_BG2    C'26,29,38'
#define C_LINE   C'52,56,70'
#define C_TXT    C'228,230,236'
#define C_DIM    C'140,144,156'
#define C_GREEN  C'52,211,153'
#define C_RED    C'248,113,113'
#define C_ORANGE C'240,170,40'
#define C_GOLD   C'212,175,55'
#define C_VIOLET C'167,139,250'
#define C_ASIA   C'41,46,78'
#define C_ASIAN  C'60,54,100'

#define PW 330
#define IW 232

enum ENUM_TREND_MODE
  {
   TREND_AUTO  = 0, // TỰ ĐỘNG: M5 theo EMA200-EMA800, M15/M30/H1 theo EMA STACK
   TREND_STACK = 1, // CHẶT: EMA STACK (5>13>50>200>800) đủ bậc trên cả 4 khung
   TREND_PRICE = 2, // Giá đóng nến cùng phía EMA50 và EMA200
   TREND_LONG  = 3, // EMA200 so với EMA800 trên cả 4 khung
   TREND_OFF   = 4  // TẮT: vào mọi mũi tên (nhiều lệnh, rủi ro cao)
  };

input group "=== 1. KHUNG GIỜ VÀ CHIỀU VÀO LỆNH ==="
input bool   InpM5                = true;   // Chạy khung M5
input bool   InpM15               = true;   // Chạy khung M15
input bool   InpM30               = true;   // Chạy khung M30
input bool   InpH1                = true;   // Chạy khung H1
input bool   InpAllowBuy          = true;   // Cho phép BUY
input bool   InpAllowSell         = true;   // Cho phép SELL
input ENUM_TREND_MODE InpTrendMode = TREND_AUTO; // Xu hướng rõ ràng theo chỉ báo
input int    InpStackMin          = 3;      // EMA STACK: số bậc tối thiểu (1-4)
input int    InpMaxEntryDelayMin  = 5;      // Chỉ vào trong N phút đầu nến mới (M5: 2 phút)
input double InpMaxRunATR         = 0.3;    // Chờ nếu giá đã chạy xa giá đóng nến > x ATR (0 = tắt)
input bool   InpCloseOnOpposite   = true;   // Có tín hiệu ngược chiều hợp lệ: đóng lệnh cũ

input group "=== 2. THAM SỐ CHỈ BÁO (giống hệt chỉ báo gốc) ==="
input int    InpAsiaEndH          = 7;      // Phiên Á kết thúc (giờ UTC)
input int    InpNyStartH          = 12;     // Phiên New York bắt đầu (giờ UTC)
input int    InpNyEndH            = 20;     // Phiên New York kết thúc (giờ UTC)
input double InpSweepAtr          = 0.1;    // Độ sâu quét đỉnh/đáy phiên Á (x ATR)
input int    InpMinScore          = 60;     // Điểm tín hiệu tối thiểu (50-100)
input bool   InpNyToo             = true;   // Lấy cả tín hiệu phiên New York
input int    InpAtrPeriod         = 14;     // Chu kỳ ATR
input int    InpMaxBarsCalc       = 3000;   // Số nến tính tín hiệu mỗi khung
input double InpTp1R              = 1.0;    // TP1 dự phòng (x R) khi giá đã vượt biên phiên Á
input double InpTp2R              = 2.0;    // TP2 (x R)
input int    InpServerGMT         = 99;     // Giờ server = GMT+? (99 = tự nhận)

input group "=== 3. SL ẢO ==="
input double InpSLBufferATR       = 0.2;    // Đệm SL ngoài đỉnh/đáy ngày (x ATR, chỉ báo dùng 0.2)
input double InpMaxSLATR          = 1.5;    // Ép SL ảo không rộng hơn x ATR của khung (0 = đúng SL chỉ báo)
input bool   InpEmergencySL       = true;   // Đặt SL CỨU HỘ thật trên sàn, xa hơn SL ảo (nên bật)
input double InpEmergencyMult     = 1.5;    // SL cứu hộ = x lần khoảng SL ảo

input group "=== 4. KHÓA LÃI VÀ CHỐT LỜI ==="
input double InpLockStart         = 2.5;    // Lãi bao nhiêu GIÁ thì khóa lãi (vàng: 1 giá = 1$)
input double InpLockMin           = 0.5;    // Khóa lãi luôn giữ ít nhất bao nhiêu GIÁ
input double InpLockTrail         = 1.5;    // Mức khóa bám sau đỉnh lãi: ít nhất bao nhiêu GIÁ
input double InpLockTrailATR      = 1.5;    // ...và ít nhất x ATR của khung (0 = bám sát, khó tới TP)
input double InpTP1ClosePct       = 50.0;   // Chạm TP1 của chỉ báo: chốt % lot (0 = không chốt)
input bool   InpTP2CloseAll       = true;   // Chạm TP2 của chỉ báo: chốt hết (false = gồng theo mức khóa)
input bool   InpRealTP            = true;   // Đặt TP2 thật trên sàn
input bool   InpLockRealSL        = true;   // Khi đã khóa lãi: dời SL thật trên sàn về mức khóa tối thiểu
input double InpPriceUnit         = 0.0;    // 1 "giá" = bao nhiêu đơn vị giá (0 = tự động: vàng 1)

input group "=== 5. VỐN VÀ BẢO VỆ ==="
input double InpRiskPct           = 0.5;    // Rủi ro mỗi lệnh, % vốn (0 = lot cố định)
input double InpFixedLot          = 0.01;   // Lot cố định khi Rủi ro = 0
input bool   InpAllowMinLot       = true;   // Rủi ro không đủ lot tối thiểu: vẫn mở lot tối thiểu...
input double InpMaxMinLotRiskPct  = 5.0;    // ...nhưng bỏ lệnh nếu 1 SL > % vốn này
input double InpMaxTotalRiskPct   = 6.0;    // Tổng rủi ro các lệnh đang mở, tối đa % vốn (0 = tắt)
input int    InpMaxTrades         = 4;      // Số lệnh mở cùng lúc tối đa (mỗi khung 1 lệnh)
input double InpMaxDailyLossPct   = 5.0;    // Lỗ tối đa trong ngày, % vốn: đóng hết, nghỉ đến mai (0 = tắt)
input int    InpMaxLossTradesDay  = 4;      // Thua N lệnh trong ngày: nghỉ đến mai (0 = tắt)
input double InpMaxSpread         = 0.8;    // Spread tối đa để vào lệnh (GIÁ)
input double InpCommissionPerLot  = -1.0;   // Phí 2 chiều / 1 lot (tiền tài khoản). -1 = tự tính từ lịch sử
input bool   InpFridayClose       = true;   // Tối thứ Sáu: đóng lệnh, không giữ qua cuối tuần
input int    InpFridayHourGMT     = 20;     // Giờ GMT đóng thứ Sáu
input bool   InpNewsFilter        = false;  // Không vào lệnh quanh tin mạnh USD (chỉ khi chạy thật)
input int    InpNewsBeforeMin     = 30;     // Số phút trước tin
input int    InpNewsAfterMin      = 30;     // Số phút sau tin

input group "=== 6. HIỂN THỊ VÀ KHÁC ==="
input bool   InpPanel             = true;   // Hiện bảng điều khiển của bot
input bool   InpShowIndicator     = true;   // Vẽ chỉ báo lên chart (EMA, phiên Á, mũi tên, bảng số liệu)
input int    InpAsiaBoxes         = 10;     // Số ngày vẽ hộp phiên Á
input ulong  InpMagic             = 20261224; // Magic number (M5 +5, M15 +15, M30 +30, H1 +0)
input double InpSlippage          = 0.3;    // Trượt giá tối đa (GIÁ)
input bool   InpSounds            = true;   // Âm thanh
input bool   InpPush              = false;  // Gửi thông báo về điện thoại (MetaQuotes ID)
input bool   InpWriteCSV          = true;   // Ghi nhật ký CSV vào MQL5\Files

//+------------------------------------------------------------------+
//| Dữ liệu                                                          |
//+------------------------------------------------------------------+
const ENUM_TIMEFRAMES TFS[NTF] = {PERIOD_M5, PERIOD_M15, PERIOD_M30, PERIOD_H1};
const string          TFN[NTF] = {"M5", "M15", "M30", "H1"};
const int             TFM[NTF] = {5, 15, 30, 0};      // cộng vào magic

struct SSig                 // một mũi tên của chỉ báo
  {
   datetime bar;            // giờ mở của nến tín hiệu
   int      dir;            // +1 BUY (PFL), -1 SELL (PFH)
   int      score;
   double   close;
   double   atr;
   double   sl;
   double   t1;
   double   t2;
   double   ext;            // đáy (BUY) / đỉnh (SELL) của nến
   double   e[5];
   int      idx;            // thứ tự nến
   int      res;            // RES_*
   double   pts;            // kết quả (đơn vị giá)
  };

struct SDay                 // một ngày UTC
  {
   long     key;
   double   hi;
   double   lo;
   double   cl;
   int      hiH;
   int      loH;
   datetime hiT;
   datetime loT;
   bool     asia;
   double   ah;
   double   al;
   datetime a0;
  };

struct STrade
  {
   bool     on;
   bool     seen;       // đã thấy vị thế trên sàn
   ulong    ticket;
   long     posId;
   int      dir;        // +1 BUY, -1 SELL
   double   entry;
   datetime sig;        // giờ nến tín hiệu
   double   sl;         // SL ảo (giá)
   double   t1;         // TP1 (giá)
   double   t2;         // TP2 (giá)
   double   atr;        // ATR của khung lúc vào lệnh
   double   peak;       // lãi lớn nhất đã đạt (đơn vị giá)
   bool     locked;
   double   lockLv;     // mức khóa (đơn vị giá, tính từ entry)
   bool     done1;
   bool     realMoved;  // SL thật đã về mức khóa tối thiểu
   int      why;        // lý do đang đóng (0 = không)
   double   lots0;
   ulong    openMs;
  };

string   g_sym = "";
int      g_digits = 0;
double   g_point = 0.0;
double   g_tick = 0.0;
double   g_unit = 1.0;      // 1 "giá"
bool     g_netting = false;
bool     g_tester = false;
bool     g_draw = true;
bool     g_ready = false;
string   g_gvp = "";
MqlTick  g_tk;
STrade   g_t[NTF];
SSig     g_pend[NTF];           // tín hiệu đang chờ vào lệnh
bool     g_pendOn[NTF];
datetime g_pendTo[NTF];         // hạn vào lệnh
datetime g_sigDone[NTF];        // nến tín hiệu đã xử lý xong
string   g_wait[NTF];           // đang chờ điều kiện gì
string   g_log[5];              // nhật ký ngắn trên bảng
color    g_logC[5];

int      g_off = 0;               // giờ server - GMT (giây)
bool     g_offOk = false;
int      g_offBad = 0;
datetime g_offBar = 0;
int      g_hEma = INVALID_HANDLE;

bool     g_tf[NTF];
bool     g_buy = true;
bool     g_sell = true;
bool     g_paused = false;
bool     g_info = true;
int      g_trend = TREND_AUTO;

ENUM_ORDER_TYPE_FILLING g_fill = ORDER_FILLING_FOK;
bool     g_fillOk = false;
ulong    g_nextOpenMs = 0;
ulong    g_nextClose[NTF];
ulong    g_nextMod[NTF];
double   g_comm = 0.0;

int      g_dayKey = -1;
double   g_dayEq = 0.0;
bool     g_dayStop = false;
double   g_todayPL = 0.0;
int      g_todayWin = 0;
int      g_todayLoss = 0;
bool     g_statsDirty = true;
ulong    g_statsMs = 0;
ulong    g_visMs = 0;
ulong    g_handMs = 0;
string   g_state = "";            // kết quả tự kiểm tra
color    g_stateC = C_DIM;
bool     g_stateOk = false;
ulong    g_stateMs = 0;
int      g_width = 0;             // bề rộng chart
int      g_shiftOld = -1;         // khoảng đẩy nến trước khi gắn bot
double   g_shiftSize = 20.0;
string   g_objN[];                // object đã vẽ
string   g_objK[];                // nội dung đã vẽ
bool     g_drawn = false;
bool     g_orig = false;          // chart đã có chỉ báo gốc
int      g_suiteRev = -1;
int      g_suiteTf = -1;
datetime g_news[];
datetime g_newsLoaded = 0;

//+------------------------------------------------------------------+
//| Tiện ích                                                         |
//+------------------------------------------------------------------+
ulong NowMs()
  {
   if(g_tester)
      return (ulong)TimeCurrent() * 1000;
   return GetTickCount64();
  }

double NormPrice(const double p)
  {
   return NormalizeDouble(MathRound(p / g_tick) * g_tick, g_digits);
  }

string Px(const double p)    { return DoubleToString(p, g_digits); }
string Gia(const double d)   { return (d >= 0.0 ? "+" : "") + DoubleToString(d / g_unit, 1); }
string Money(const double v) { return (v >= 0.0 ? "+" : "") + DoubleToString(v, 2); }
string DirName(const int d)  { return (d > 0 ? "BUY" : "SELL"); }
double Spread()              { return MathMax(0.0, g_tk.ask - g_tk.bid); }
double StopsDist()           { return (double)SymbolInfoInteger(g_sym, SYMBOL_TRADE_STOPS_LEVEL) * g_point; }
double FreezeDist()          { return (double)SymbolInfoInteger(g_sym, SYMBOL_TRADE_FREEZE_LEVEL) * g_point; }

//+------------------------------------------------------------------+
//| BỘ CHỈ BÁO: tính y như chỉ báo gốc trên từng nến đã đóng         |
//+------------------------------------------------------------------+
class CSuite
  {
public:
   int      k;              // khung thứ mấy
   int      sec;
   bool     ok;
   string   msg;
   int      rev;            // tăng mỗi khi có nến mới / nạp lại
   datetime last;           // nến đã đóng cuối cùng
   datetime cur;            // nến đang chạy
   int      bars;           // số nến của khung lúc nạp + số nến đã thêm
   ulong    firstMs;
   ulong    retryMs;
   double   e[5];
   double   atr;
   double   close;
   SDay     d;              // ngày hiện tại
   bool     hasDay;
   SDay     days[];         // các ngày đã xong (ngày đầu có thể thiếu)
   SSig     sg[];
   int      nsg;
   int      active;         // tín hiệu đang chạy (-1 = không)
   double   asum;
   int      acnt;

private:
   int      m_n;            // số nến đã tính
   int      m_st;           // nến bắt đầu tính tín hiệu
   double   m_k[5];
   double   m_ring[];
   double   m_sum;
   double   m_pc;
   bool     m_doneB;
   bool     m_doneS;
   bool     m_hit1;

public:
   void Reset(const int kk)
     {
      k = kk;
      sec = PeriodSeconds(TFS[kk]);
      ok = false;
      msg = "đang tải";
      last = 0;
      cur = 0;
      bars = 0;
      firstMs = 0;
      retryMs = 0;
      rev = 0;
      Clear();
     }

   void Clear()
     {
      m_n = 0;
      m_st = 64;
      const int per[5] = {5, 13, 50, 200, 800};
      for(int q = 0; q < 5; q++)
        {
         m_k[q] = 2.0 / (per[q] + 1.0);
         e[q] = 0.0;
        }
      ArrayResize(m_ring, InpAtrPeriod);
      ArrayInitialize(m_ring, 0.0);
      m_sum = 0.0;
      m_pc = 0.0;
      atr = 0.0;
      close = 0.0;
      hasDay = false;
      ZeroMemory(d);
      ArrayResize(days, 0, 256);
      ArrayResize(sg, 0, 256);
      nsg = 0;
      active = -1;
      asum = 0.0;
      acnt = 0;
      m_doneB = false;
      m_doneS = false;
      m_hit1 = false;
     }

   //--- số bậc EMA STACK cùng chiều dir
   int Stack(const int dir) const
     {
      int n = 0;
      for(int q = 0; q < 4; q++)
         if(dir * (e[q] - e[q + 1]) > 0.0)
            n++;
      return n;
     }

   //--- cấp ngày: số ngày liền trước cùng hạ (BUY) / cùng tăng (SELL)
   int Level(const int dir) const
     {
      int m = 0;
      for(int q = ArraySize(days) - 1; q > 0; q--)
        {
         bool on = (dir > 0 ? (days[q].lo < days[q - 1].lo && days[q].cl < days[q - 1].cl)
                    : (days[q].hi > days[q - 1].hi && days[q].cl > days[q - 1].cl));
         if(!on)
            break;
         m++;
        }
      return m;
     }

private:
   void CloseActive(const int res, const double px)
     {
      sg[active].res = res;
      sg[active].pts = sg[active].dir * (px - sg[active].close);
      active = -1;
     }

   void Track(const MqlRates &b)
     {
      if(active < 0)
         return;
      int dir = sg[active].dir;
      bool s  = (dir > 0 ? b.low <= sg[active].sl : b.high >= sg[active].sl);
      bool h1 = (dir > 0 ? b.high >= sg[active].t1 : b.low <= sg[active].t1);
      bool h2 = (dir > 0 ? b.high >= sg[active].t2 : b.low <= sg[active].t2);
      if(s && !m_hit1 && !h1)
        {
         CloseActive(RES_SL, sg[active].sl);
         return;
        }
      if(h2 && !(s && !m_hit1))
        {
         CloseActive(RES_TP, sg[active].t2);
         return;
        }
      if(s)
        {
         CloseActive(RES_TP, sg[active].t1);
         return;
        }
      if(h1)
         m_hit1 = true;
     }

   int Score(const MqlRates &b, const int dir, const double depth) const
     {
      int s = 50;
      if(depth >= 0.3 * atr)
         s += 10;
      if(dir * (b.close - e[1]) > 0.0)
         s += 10;
      if(dir * (e[0] - e[1]) > 0.0)
         s += 5;
      if((Stack(1) >= 2) == (dir > 0))
         s += 5;
      if(acnt > 0 && d.ah - d.al <= asum / acnt)
         s += 5;
      int lv = Level(dir);
      s += (lv >= 3 ? 20 : (lv == 2 ? 10 : 0));
      return MathMin(s, 100);
     }

   void AddSignal(const MqlRates &b, const int dir, const int score)
     {
      if(active >= 0)                       // tín hiệu ngược chiều thay tín hiệu cũ
         CloseActive(RES_FLIP, b.close);
      ArrayResize(sg, nsg + 1, 256);
      sg[nsg].bar = b.time;
      sg[nsg].dir = dir;
      sg[nsg].score = score;
      sg[nsg].close = b.close;
      sg[nsg].atr = atr;
      sg[nsg].ext = (dir > 0 ? b.low : b.high);
      sg[nsg].idx = m_n;
      sg[nsg].res = RES_OPEN;
      sg[nsg].pts = 0.0;
      for(int q = 0; q < 5; q++)
         sg[nsg].e[q] = e[q];
      double sl = (dir > 0 ? d.lo - InpSLBufferATR * atr : d.hi + InpSLBufferATR * atr);
      double R = MathAbs(b.close - sl);
      double w = (dir > 0 ? d.ah - b.close : b.close - d.al);
      double x1 = InpTp1R * R, x2 = InpTp2R * R;
      if(w > 0.0)
        {
         x1 = MathMin(w, InpTp2R * R);
         x2 = MathMax(w, InpTp2R * R);
        }
      sg[nsg].sl = sl;
      sg[nsg].t1 = b.close + dir * x1;
      sg[nsg].t2 = b.close + dir * x2;
      active = nsg;
      m_hit1 = false;
      nsg++;
     }

   void Signals(const MqlRates &b)
     {
      Track(b);
      long u = (long)b.time - g_off;
      long key = u / 86400;
      int  h = (int)((u % 86400) / 3600);
      if(!hasDay || key != d.key)
        {
         if(hasDay)
           {
            d.cl = m_pc;
            int n = ArraySize(days);
            ArrayResize(days, n + 1, 256);
            days[n] = d;
            if(d.asia)
              {
               asum += d.ah - d.al;
               acnt++;
              }
           }
         ZeroMemory(d);
         d.key = key;
         d.hi = b.high;
         d.lo = b.low;
         d.hiH = h;
         d.loH = h;
         d.hiT = b.time;
         d.loT = b.time;
         hasDay = true;
         m_doneB = false;
         m_doneS = false;
        }
      if(b.high > d.hi)
        {
         d.hi = b.high;
         d.hiH = h;
         d.hiT = b.time;
        }
      if(b.low < d.lo)
        {
         d.lo = b.low;
         d.loH = h;
         d.loT = b.time;
        }
      if(h < InpAsiaEndH)
        {
         if(!d.asia)
           {
            d.asia = true;
            d.ah = b.high;
            d.al = b.low;
            d.a0 = b.time;
           }
         else
           {
            d.ah = MathMax(d.ah, b.high);
            d.al = MathMin(d.al, b.low);
           }
         return;
        }
      if(!d.asia || atr <= 0.0 || h >= InpNyEndH || (h >= InpNyStartH && !InpNyToo))
         return;
      //--- cùng một nến: chỉ báo xét SELL trước, BUY sau
      for(int z = 0; z < 2; z++)
        {
         int dir = (z == 0 ? -1 : 1);
         if(dir > 0 ? m_doneB : m_doneS)
            continue;
         double depth = (dir > 0 ? d.al - b.low : b.high - d.ah);
         if(depth <= InpSweepAtr * atr || (dir > 0 ? b.close <= d.al : b.close >= d.ah))
            continue;
         int s = Score(b, dir, depth);
         if(s < InpMinScore)
            continue;
         if(dir > 0)
            m_doneB = true;
         else
            m_doneS = true;
         if(active >= 0 && sg[active].dir == dir)
            continue;                       // tín hiệu cùng chiều cũ còn chạy
         AddSignal(b, dir, s);
         break;
        }
     }

   void Step(const MqlRates &b)
     {
      for(int q = 0; q < 5; q++)
         e[q] = (m_n == 0 ? b.close : e[q] + m_k[q] * (b.close - e[q]));
      double tr = (m_n == 0 ? 0.0 : MathMax(b.high, m_pc) - MathMin(b.low, m_pc));
      int r = m_n % InpAtrPeriod;
      m_sum += tr - m_ring[r];
      m_ring[r] = tr;
      atr = (m_n >= InpAtrPeriod ? m_sum / InpAtrPeriod : 0.0);
      close = b.close;
      if(m_n >= m_st)
         Signals(b);
      m_pc = b.close;
      last = b.time;
      m_n++;
     }

public:
   int Count() const { return m_n; }

   bool Load()
     {
      if(firstMs == 0)
         firstMs = NowMs();
      retryMs = NowMs() + 1000;
      ok = false;
      int total = Bars(g_sym, TFS[k]);
      //--- lần đầu gắn bot MT5 còn đang tải lịch sử: chờ tối đa 30 giây
      bool young = (!g_tester && total < 1000 + InpMaxBarsCalc && NowMs() - firstMs < 30000);
      int want = (InpMaxBarsCalc > 0 ? MathMin(total, InpMaxBarsCalc + WARMUP) : total);
      MqlRates r[];
      int c = (want > 0 ? CopyRates(g_sym, TFS[k], 0, want, r) : 0);
      if(c < want || c < 120 || young)
        {
         msg = "đang tải";
         return false;
        }
      Clear();
      int st = (InpMaxBarsCalc > 0 && total > InpMaxBarsCalc ? MathMax(64, total - InpMaxBarsCalc) : 64);
      m_st = MathMax(0, st - (total - c));
      for(int i = 0; i < c - 1; i++)
         Step(r[i]);
      cur = r[c - 1].time;
      bars = total;
      ok = true;
      msg = "";
      rev++;
      PrintFormat("[MMB] %s: nạp %d nến, %d tín hiệu trong %d ngày, giờ server = GMT%+d", TFN[k], c, nsg, ArraySize(days), g_off / 3600);
      return true;
     }

   //--- gọi mỗi tick; true = vừa có nến mới đóng
   bool Update()
     {
      if(!ok)
        {
         if(NowMs() < retryMs)
            return false;
         return Load();
        }
      datetime b0 = iTime(g_sym, TFS[k], 0);
      if(b0 == 0 || b0 == cur)
         return false;
      MqlRates r[];
      int c = CopyRates(g_sym, TFS[k], 0, 60, r);
      if(c < 2 || r[c - 1].time != b0)
         return false;                      // dữ liệu chưa kịp cập nhật, thử lại ở tick sau
      int p = -1;
      for(int i = c - 2; i >= 0; i--)
         if(r[i].time == last)
           {
            p = i;
            break;
           }
      int total = Bars(g_sym, TFS[k]);
      if(p < 0 || total > bars + (c - 2 - p) + 50)
         return Load();                     // mất mạng lâu hoặc MT5 vừa tải thêm lịch sử
      for(int i = p + 1; i < c - 1; i++)
         Step(r[i]);
      bars = total;
      cur = b0;
      rev++;
      return true;
     }
  };

CSuite g_s[NTF];

//+------------------------------------------------------------------+
//| Xu hướng rõ ràng theo EMA của chỉ báo                            |
//+------------------------------------------------------------------+
bool TrendOk(const int k, const double &e[], const double cl, const int dir)
  {
   int mode = g_trend;
   if(mode == TREND_AUTO)
      mode = (k == 0 ? TREND_LONG : TREND_STACK);
   if(mode == TREND_LONG)
      return (dir * (e[3] - e[4]) > 0.0);
   if(mode == TREND_PRICE)
      return (dir * (cl - e[2]) > 0.0 && dir * (cl - e[3]) > 0.0);
   if(mode == TREND_STACK)
     {
      int n = 0;
      for(int q = 0; q < 4; q++)
         if(dir * (e[q] - e[q + 1]) > 0.0)
            n++;
      return (n >= InpStackMin);
     }
   return true;
  }

string TrendName(const int m)
  {
   switch(m)
     {
      case TREND_AUTO:  return "TỰ ĐỘNG";
      case TREND_STACK: return "CHẶT";
      case TREND_PRICE: return "EMA50+200";
      case TREND_LONG:  return "EMA200/800";
     }
   return "TẮT";
  }

ulong  MagicOf(const int k)  { return InpMagic + (ulong)TFM[k]; }
int    SlotOf(const ulong m)
  {
   for(int k = 0; k < NTF; k++)
      if(MagicOf(k) == m)
         return k;
   return -1;
  }

string WhyName(const int w)
  {
   switch(w)
     {
      case WHY_SL:     return "SL ẢO";
      case WHY_LOCK:   return "KHÓA LÃI";
      case WHY_TP2:    return "TP2";
      case WHY_FLIP:   return "TÍN HIỆU NGƯỢC";
      case WHY_FRIDAY: return "THỨ SÁU";
      case WHY_DAY:    return "GIỚI HẠN NGÀY";
      case WHY_HAND:   return "NÚT ĐÓNG";
     }
   return "";
  }

//--- ghi chú lệnh gửi lên sàn: chỉ dùng chữ không dấu
string WhyTag(const int w)
  {
   const string t[8] = {"", "SL", "LOCK", "TP2", "FLIP", "FRI", "DAY", "HAND"};
   return (w >= 0 && w < 8 ? t[w] : "");
  }

string GvName(const string n) { return g_gvp + n; }
double GvGet(const string n, const double def)
  {
   string s = GvName(n);
   return (GlobalVariableCheck(s) ? GlobalVariableGet(s) : def);
  }
void GvSet(const string n, const double v) { GlobalVariableSet(GvName(n), v); }
//--- H1 giữ tên cũ để nhận lại lệnh của bản 1.00
string Sk(const int k, const string n) { return (k == 3 ? n : TFN[k] + "_" + n); }

//--- 1 "giá" theo loại symbol
double DetectUnit()
  {
   if(InpPriceUnit > 0.0)
      return InpPriceUnit;
   string s = g_sym;
   StringToUpper(s);
   if(StringFind(s, "XAU") >= 0 || StringFind(s, "GOLD") >= 0)
      return 1.0;
   if(StringFind(s, "XAG") >= 0 || StringFind(s, "SILVER") >= 0)
      return 0.05;
   if(StringFind(s, "BTC") >= 0 || StringFind(s, "XBT") >= 0)
      return 100.0;
   if(g_digits == 3 || g_digits == 5)
      return g_point * 100.0;
   return g_point * 10.0;
  }

//+------------------------------------------------------------------+
//| Giờ server so với GMT                                            |
//+------------------------------------------------------------------+
//--- giờ mùa hè của Mỹ (giờ nghỉ của thị trường vàng/ngoại hối theo New York)
bool UsDst(const datetime utc)
  {
   MqlDateTime s;
   TimeToStruct(utc, s);
   if(s.mon < 3 || s.mon > 11)
      return false;
   if(s.mon > 3 && s.mon < 11)
      return true;
   int sun = s.day - s.day_of_week;          // ngày Chủ nhật gần nhất (<= hôm nay)
   if(s.mon == 3)
      return (sun > 14 || (sun >= 8 && (s.day_of_week > 0 || s.hour >= 7)));
   return !(sun > 7 || (sun >= 1 && (s.day_of_week > 0 || s.hour >= 6)));
  }

//--- nhận giờ server từ khoảng nghỉ cuối tuần trong lịch sử (dùng trong Strategy Tester,
//--- vì ở đó TimeGMT() luôn bằng giờ server). false = không đủ dữ liệu.
bool DetectOffset(int &off)
  {
   MqlRates r[];
   int c = CopyRates(g_sym, PERIOD_H1, 0, 1600, r);
   int vote[2] = {0, 0}, best[2] = {99, 99}, seen = 0;
   for(int i = c - 1; i > 0 && seen < 10; i--)
     {
      long gap = (long)r[i].time - (long)r[i - 1].time;
      if(gap < 40 * 3600 || gap > 60 * 3600)
         continue;
      int oc = 99, oo[2] = {99, 99};
      for(int h = -12; h <= 14; h++)
        {
         MqlDateTime a, b;
         datetime ua = (datetime)((long)r[i - 1].time - h * 3600), ub = (datetime)((long)r[i].time - h * 3600);
         TimeToStruct(ua, a);
         TimeToStruct(ub, b);
         if(a.day_of_week == 5 && a.hour == (UsDst(ua) ? 20 : 21))
            oc = h;
         for(int q = 0; q < 2; q++)          // mở cửa Chủ nhật 17h (ngoại hối) hoặc 18h (vàng) giờ New York
            if(b.day_of_week == 0 && b.hour == (UsDst(ub) ? 21 : 22) + q)
               oo[q] = h;
        }
      for(int q = 0; q < 2; q++)
        {
         if(oo[q] == 99)
            continue;
         if(best[q] == 99)
            best[q] = oo[q];
         if(oo[q] == oc)
            vote[q]++;
        }
      seen++;
     }
   int q = (vote[1] >= vote[0] ? 1 : 0);
   if(vote[q] == 0 || best[q] == 99)
      return false;
   off = best[q] * 3600;
   return true;
  }

int WantOffset()
  {
   if(InpServerGMT >= -12 && InpServerGMT <= 14)
      return InpServerGMT * 3600;
   if(g_tester)
     {
      int o = 0;
      if(DetectOffset(o))
         return o;
      return (UsDst(TimeCurrent()) ? 3 : 2) * 3600;   // đa số sàn: GMT+2, mùa hè GMT+3
     }
   //--- cùng công thức với chỉ báo gốc
   return (int)(MathRound((double)((long)TimeCurrent() - (long)TimeGMT()) / 3600.0) * 3600.0);
  }

void GmtNow(MqlDateTime &s) { TimeToStruct((datetime)((long)TimeCurrent() - g_off), s); }

bool IsFridayStop()
  {
   if(!InpFridayClose || !g_offOk)         // chưa biết giờ GMT thì chưa quyết định
      return false;
   MqlDateTime s;
   GmtNow(s);
   return (s.day_of_week == 5 && s.hour >= InpFridayHourGMT);
  }

//+------------------------------------------------------------------+
//| Khối lượng / phí                                                 |
//+------------------------------------------------------------------+
int VolDigits()
  {
   double step = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_STEP);
   if(step <= 0.0)
      step = 0.01;
   return (int)MathMax(0.0, MathCeil(-MathLog10(step) - 1e-9));
  }

double FloorLots(double lots)
  {
   double vmin = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
   double vmax = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MAX);
   double step = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_STEP);
   if(step <= 0.0)
      step = (vmin > 0.0 ? vmin : 0.01);
   lots = MathFloor(lots / step + 1e-7) * step;
   if(vmax > 0.0 && lots > vmax)
      lots = vmax;
   return NormalizeDouble(lots, VolDigits());
  }

//--- tiền lỗ (tiền tài khoản: USD, CENT...) của 1 lot khi giá chạy ngược dist
double LossPerLot(const int dir, const double entry, const double dist)
  {
   if(dist <= 0.0 || entry <= 0.0)
      return 0.0;
   double p = 0.0;
   ENUM_ORDER_TYPE t = (dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   double close = (dir > 0 ? entry - dist : entry + dist);
   if(OrderCalcProfit(t, g_sym, 1.0, entry, close, p) && p < 0.0)
      return -p;
   double tv = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tv <= 0.0)
      tv = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_VALUE);
   return (g_tick > 0.0 && tv > 0.0 ? dist / g_tick * tv : 0.0);
  }

double CommissionPrice()
  {
   if(g_comm <= 0.0 || g_tk.bid <= 0.0)
      return 0.0;
   double v = LossPerLot(1, g_tk.bid, g_unit) / g_unit;
   return (v > 0.0 ? g_comm / v : 0.0);
  }

void CalcCommission()
  {
   if(InpCommissionPerLot >= 0.0)
     {
      g_comm = InpCommissionPerLot;
      return;
     }
   datetime to = TimeCurrent();
   if(!HistorySelect((datetime)((long)to - 90L * 86400L), (datetime)((long)to + 3600)))
      return;
   double comm = 0.0, vol = 0.0;
   int seen = 0;
   for(int i = HistoryDealsTotal() - 1; i >= 0 && seen < 2000; i--)
     {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0 || HistoryDealGetString(d, DEAL_SYMBOL) != g_sym)
         continue;
      long tp = HistoryDealGetInteger(d, DEAL_TYPE);
      if(tp != DEAL_TYPE_BUY && tp != DEAL_TYPE_SELL)
         continue;
      seen++;
      comm += MathAbs(HistoryDealGetDouble(d, DEAL_COMMISSION));
      if(HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN)
         vol += HistoryDealGetDouble(d, DEAL_VOLUME);
     }
   if(vol > 0.0)
      g_comm = comm / vol;
  }

//+------------------------------------------------------------------+
//| Nhật ký / thông báo                                              |
//+------------------------------------------------------------------+
void Log(const string msg, const color c = C_DIM)
  {
   for(int i = ArraySize(g_log) - 1; i > 0; i--)
     {
      g_log[i] = g_log[i - 1];
      g_logC[i] = g_logC[i - 1];
     }
   g_log[0] = TimeToString(TimeCurrent(), TIME_MINUTES) + " " + msg;
   g_logC[0] = c;
   Print("[MMB] ", msg);
  }

void Notify(const string msg, const color c)
  {
   Log(msg, c);
   if(InpPush && !g_tester)
      SendNotification(EA_NAME + " " + g_sym + ": " + msg);
  }

void Snd(const string f)
  {
   if(InpSounds && !g_tester)
      PlaySound(f);
  }

void Csv(const int k, const string ev, const int dir, const double lots, const double price, const double sl,
         const double t1, const double t2, const double profit, const string note)
  {
   if(!InpWriteCSV || MQLInfoInteger(MQL_OPTIMIZATION) != 0)
      return;
   string s = g_sym;
   StringReplace(s, "/", "_");
   StringReplace(s, "\\", "_");
   string fn = "MMBot4Khung_" + IntegerToString(AccountInfoInteger(ACCOUNT_LOGIN)) + "_" + s + ".csv";
   int h = FileOpen(fn, FILE_READ | FILE_WRITE | FILE_CSV | FILE_ANSI | FILE_SHARE_READ, ',', CP_UTF8);
   if(h == INVALID_HANDLE)
      return;
   bool empty = (FileSize(h) == 0);
   FileSeek(h, 0, SEEK_END);
   if(empty)
      FileWrite(h, "time", "tf", "event", "type", "lots", "price", "sl_ao", "tp1", "tp2", "profit", "note");
   FileWrite(h, TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS), TFN[k], ev, (dir > 0 ? "buy" : (dir < 0 ? "sell" : "")),
             DoubleToString(lots, VolDigits()), Px(price), Px(sl), Px(t1), Px(t2), DoubleToString(profit, 2), note);
   FileClose(h);
  }

//+------------------------------------------------------------------+
//| Gửi lệnh (tự thử FOK/IOC/RETURN)                                 |
//+------------------------------------------------------------------+
bool IsDone(const uint rc)
  {
   return (rc == TRADE_RETCODE_DONE || rc == TRADE_RETCODE_PLACED || rc == TRADE_RETCODE_DONE_PARTIAL);
  }

void AddFill(ENUM_ORDER_TYPE_FILLING &arr[], int &n, const ENUM_ORDER_TYPE_FILLING v)
  {
   for(int i = 0; i < n; i++)
      if(arr[i] == v)
         return;
   if(n < ArraySize(arr))
      arr[n++] = v;
  }

bool SendDeal(MqlTradeRequest &req, MqlTradeResult &res)
  {
   ENUM_ORDER_TYPE_FILLING cand[4];
   int n = 0;
   if(g_fillOk)
      AddFill(cand, n, g_fill);
   long flags = SymbolInfoInteger(g_sym, SYMBOL_FILLING_MODE);
   if((flags & SYMBOL_FILLING_FOK) != 0)
      AddFill(cand, n, ORDER_FILLING_FOK);
   if((flags & SYMBOL_FILLING_IOC) != 0)
      AddFill(cand, n, ORDER_FILLING_IOC);
   AddFill(cand, n, ORDER_FILLING_RETURN);
   AddFill(cand, n, ORDER_FILLING_FOK);
   AddFill(cand, n, ORDER_FILLING_IOC);
   for(int i = 0; i < n; i++)
     {
      req.type_filling = cand[i];
      ZeroMemory(res);
      bool sent = OrderSend(req, res);
      if(sent && IsDone(res.retcode))
        {
         g_fill = cand[i];
         g_fillOk = true;
         return true;
        }
      if(res.retcode != TRADE_RETCODE_INVALID_FILL)
         return false;
     }
   return false;
  }

//--- sàn từ chối: nghỉ một lúc rồi thử lại
ulong Backoff(const uint rc)
  {
   ulong wait = 1000;
   if(rc == TRADE_RETCODE_TOO_MANY_REQUESTS || rc == TRADE_RETCODE_CONNECTION || rc == TRADE_RETCODE_TIMEOUT || rc == TRADE_RETCODE_LOCKED)
      wait = 3000;
   if(rc == TRADE_RETCODE_SERVER_DISABLES_AT || rc == TRADE_RETCODE_CLIENT_DISABLES_AT)
      wait = 10000;
   if(rc == TRADE_RETCODE_MARKET_CLOSED || rc == TRADE_RETCODE_TRADE_DISABLED || rc == TRADE_RETCODE_NO_MONEY)
      wait = 30000;
   return NowMs() + wait;
  }

ulong SlipPoints() { return (ulong)MathMax(0.0, MathRound(InpSlippage * g_unit / g_point)); }

bool OpenMarket(const int k, const int dir, const double lots, const double sl, const double tp, long &posId, double &fill, string &err)
  {
   posId = 0;
   fill = 0.0;
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action    = TRADE_ACTION_DEAL;
   req.symbol    = g_sym;
   req.volume    = lots;
   req.type      = (dir > 0 ? ORDER_TYPE_BUY : ORDER_TYPE_SELL);
   req.price     = (dir > 0 ? g_tk.ask : g_tk.bid);
   req.deviation = SlipPoints();
   req.magic     = MagicOf(k);
   req.comment   = "MMB " + TFN[k] + " " + DirName(dir);
   req.type_time = ORDER_TIME_GTC;
   req.sl        = sl;
   req.tp        = tp;
   bool ok = SendDeal(req, res);
   if(!ok && res.retcode == TRADE_RETCODE_INVALID_STOPS)
     {
      // sàn ECN không nhận SL/TP lúc mở: mở trước, SyncRealStops() đặt sau
      req.sl = 0.0;
      req.tp = 0.0;
      ok = SendDeal(req, res);
     }
   if(!ok)
     {
      err = StringFormat("sàn từ chối %u %s", res.retcode, res.comment);
      g_nextOpenMs = Backoff(res.retcode);
      return false;
     }
   posId = (long)res.order;
   fill = (res.price > 0.0 ? res.price : req.price);
   if(res.deal > 0 && HistoryDealSelect(res.deal))
     {
      long pid = HistoryDealGetInteger(res.deal, DEAL_POSITION_ID);
      if(pid > 0)
         posId = pid;
      double dp = HistoryDealGetDouble(res.deal, DEAL_PRICE);
      if(dp > 0.0)
         fill = dp;
     }
   return true;
  }

bool CloseVolume(const int k, const ulong ticket, const int dir, const double vol, const string why)
  {
   if(NowMs() < g_nextClose[k])
      return false;
   SymbolInfoTick(g_sym, g_tk);
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action    = TRADE_ACTION_DEAL;
   req.position  = ticket;
   req.symbol    = g_sym;
   req.volume    = vol;
   req.type      = (dir > 0 ? ORDER_TYPE_SELL : ORDER_TYPE_BUY);
   req.price     = (dir > 0 ? g_tk.bid : g_tk.ask);
   req.deviation = SlipPoints();
   req.magic     = MagicOf(k);
   req.comment   = "MMB " + TFN[k] + " " + why;
   if(SendDeal(req, res))
      return true;
   Log(StringFormat("%s đóng lệnh (%s) chưa được: %u %s", TFN[k], why, res.retcode, res.comment), C_RED);
   g_nextClose[k] = Backoff(res.retcode);
   return false;
  }

bool ModifyStops(const int k, const ulong ticket, const double sl, const double tp)
  {
   MqlTradeRequest req;
   MqlTradeResult  res;
   ZeroMemory(req);
   ZeroMemory(res);
   req.action   = TRADE_ACTION_SLTP;
   req.position = ticket;
   req.symbol   = g_sym;
   req.sl       = sl;
   req.tp       = tp;
   req.magic    = MagicOf(k);
   if(OrderSend(req, res) && IsDone(res.retcode))
      return true;
   PrintFormat("[MMB] %s đặt SL/TP trên sàn thất bại: %u %s", TFN[k], res.retcode, res.comment);
   return false;
  }

//+------------------------------------------------------------------+
//| Tin tức                                                          |
//+------------------------------------------------------------------+
bool NewsBlocked(string &why)
  {
   if(!InpNewsFilter || g_tester)
      return false;
   datetime now = TimeTradeServer();
   if(g_newsLoaded == 0 || (long)now - (long)g_newsLoaded >= 1800)
     {
      g_newsLoaded = now;
      ArrayResize(g_news, 0);
      MqlCalendarValue v[];
      if(CalendarValueHistory(v, (datetime)((long)now - 6 * 3600), (datetime)((long)now + 36 * 3600), NULL, "USD"))
         for(int i = 0; i < ArraySize(v); i++)
           {
            MqlCalendarEvent ev;
            if(!CalendarEventById(v[i].event_id, ev) || ev.importance != CALENDAR_IMPORTANCE_HIGH)
               continue;
            int k = ArraySize(g_news);
            ArrayResize(g_news, k + 1);
            g_news[k] = v[i].time;
           }
     }
   for(int i = 0; i < ArraySize(g_news); i++)
      if((long)now >= (long)g_news[i] - InpNewsBeforeMin * 60 && (long)now <= (long)g_news[i] + InpNewsAfterMin * 60)
        {
         why = "tin mạnh USD lúc " + TimeToString(g_news[i], TIME_MINUTES);
         return true;
        }
   return false;
  }
//+------------------------------------------------------------------+
//| Lưu / khôi phục lệnh (tắt máy, đổi khung, khởi động lại)          |
//+------------------------------------------------------------------+
void SaveTrade(const int k)
  {
   GvSet(Sk(k, "tk"), (double)g_t[k].ticket);
   GvSet(Sk(k, "sg"), (double)(long)g_t[k].sig);
   GvSet(Sk(k, "sl"), g_t[k].sl);
   GvSet(Sk(k, "t1"), g_t[k].t1);
   GvSet(Sk(k, "t2"), g_t[k].t2);
   GvSet(Sk(k, "at"), g_t[k].atr);
   GvSet(Sk(k, "pk"), g_t[k].peak);
   GvSet(Sk(k, "lk"), (g_t[k].locked ? 1.0 : 0.0));
   GvSet(Sk(k, "lv"), g_t[k].lockLv);
   GvSet(Sk(k, "d1"), (g_t[k].done1 ? 1.0 : 0.0));
   GvSet(Sk(k, "rm"), (g_t[k].realMoved ? 1.0 : 0.0));
   GvSet(Sk(k, "l0"), g_t[k].lots0);
   GvSet(Sk(k, "wy"), (double)g_t[k].why);
  }

ulong FindOwn(const int k)
  {
   ulong mg = MagicOf(k);
   for(int p = PositionsTotal() - 1; p >= 0; p--)
     {
      ulong t = PositionGetTicket(p);
      if(t == 0)
         continue;
      if(PositionGetString(POSITION_SYMBOL) == g_sym && (ulong)PositionGetInteger(POSITION_MAGIC) == mg)
         return t;
     }
   return 0;
  }

//--- tài khoản Netting chỉ giữ 1 vị thế mỗi symbol: lệnh bot sẽ bị gộp vào lệnh tay / EA khác
bool NettingBusy()
  {
   if(!g_netting)
      return false;
   for(int p = PositionsTotal() - 1; p >= 0; p--)
      if(PositionGetTicket(p) != 0 && PositionGetString(POSITION_SYMBOL) == g_sym && SlotOf((ulong)PositionGetInteger(POSITION_MAGIC)) < 0)
         return true;
   return false;
  }

int OpenCount()
  {
   int n = 0;
   for(int k = 0; k < NTF; k++)
      if(g_t[k].on)
         n++;
   return n;
  }

//--- gọi khi vị thế đã được chọn (FindOwn)
void AdoptPosition(const int k, const ulong tk)
  {
   int dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1);
   ZeroMemory(g_t[k]);
   g_t[k].on = true;
   g_t[k].seen = true;
   g_t[k].ticket = tk;
   g_t[k].posId = PositionGetInteger(POSITION_IDENTIFIER);
   g_t[k].dir = dir;
   g_t[k].entry = PositionGetDouble(POSITION_PRICE_OPEN);
   g_t[k].lots0 = PositionGetDouble(POSITION_VOLUME);
   g_t[k].openMs = NowMs();
   if((ulong)GvGet(Sk(k, "tk"), 0) == tk && GvGet(Sk(k, "sl"), 0) > 0.0)
     {
      g_t[k].sig = (datetime)(long)GvGet(Sk(k, "sg"), 0);
      g_t[k].sl = GvGet(Sk(k, "sl"), 0);
      g_t[k].t1 = GvGet(Sk(k, "t1"), 0);
      g_t[k].t2 = GvGet(Sk(k, "t2"), 0);
      g_t[k].atr = GvGet(Sk(k, "at"), 0);
      g_t[k].peak = GvGet(Sk(k, "pk"), 0);
      g_t[k].locked = (GvGet(Sk(k, "lk"), 0) > 0.5);
      g_t[k].lockLv = GvGet(Sk(k, "lv"), 0);
      g_t[k].done1 = (GvGet(Sk(k, "d1"), 0) > 0.5);
      g_t[k].realMoved = (GvGet(Sk(k, "rm"), 0) > 0.5);
      g_t[k].lots0 = GvGet(Sk(k, "l0"), g_t[k].lots0);
      g_t[k].why = (int)GvGet(Sk(k, "wy"), 0);
      Log(StringFormat("%s nhận lại %s #%I64u, SL ảo %s", TFN[k], DirName(dir), tk, Px(g_t[k].sl)));
      return;
     }
   //--- mất dữ liệu lưu: tính lại từ ATR của khung
   if(!g_s[k].ok || g_s[k].atr <= 0.0)
     {
      g_t[k].on = false;                    // chưa có dữ liệu: thử lại ở tick sau
      return;
     }
   double a = g_s[k].atr;
   datetime ot = (datetime)PositionGetInteger(POSITION_TIME);
   g_t[k].sl = NormPrice(g_t[k].entry - dir * 1.5 * a);
   g_t[k].t1 = NormPrice(g_t[k].entry + dir * 1.5 * a);
   g_t[k].t2 = NormPrice(g_t[k].entry + dir * 3.0 * a);
   for(int i = g_s[k].nsg - 1; i >= 0; i--)
      if(g_s[k].sg[i].bar < ot)
        {
         if(g_s[k].sg[i].dir == dir && (long)ot - (long)g_s[k].sg[i].bar <= 2 * g_s[k].sec)
           {
            double sl = NormPrice(ClampSL(g_s[k].sg[i]));
            if(dir * (g_t[k].entry - sl) > 0.0)
              {
               g_t[k].sig = g_s[k].sg[i].bar;
               g_t[k].sl = sl;
               g_t[k].t1 = NormPrice(g_s[k].sg[i].t1);
               g_t[k].t2 = NormPrice(g_s[k].sg[i].t2);
               a = g_s[k].sg[i].atr;
              }
           }
         break;
        }
   g_t[k].atr = a;
   SaveTrade(k);
   Log(StringFormat("%s không có dữ liệu lưu, tính lại SL ảo %s cho #%I64u", TFN[k], Px(g_t[k].sl), tk), C_ORANGE);
  }

//--- SL ảo: SL của chỉ báo, nhưng không rộng hơn InpMaxSLATR
double ClampSL(const SSig &s)
  {
   if(InpMaxSLATR > 0.0 && s.dir * (s.close - s.sl) > InpMaxSLATR * s.atr)
      return s.close - s.dir * InpMaxSLATR * s.atr;
   return s.sl;
  }

void FinalizeTrade(const int k)
  {
   double net = 0.0;
   long rs = -1;
   if(HistorySelectByPosition(g_t[k].posId))
      for(int i = 0; i < HistoryDealsTotal(); i++)
        {
         ulong d = HistoryDealGetTicket(i);
         net += HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_SWAP) +
                HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_FEE);
         if(HistoryDealGetInteger(d, DEAL_ENTRY) != DEAL_ENTRY_IN)
            rs = HistoryDealGetInteger(d, DEAL_REASON);
        }
   string why = WhyName(g_t[k].why);
   if(rs == DEAL_REASON_SL)
      why = (g_t[k].realMoved ? "SL thật tại mức khóa" : "SL CỨU HỘ trên sàn");
   else
      if(rs == DEAL_REASON_TP)
         why = "TP2 trên sàn";
      else
         if(why == "")
            why = "đóng tay / sàn đóng";
   Notify(StringFormat("%s ĐÓNG %s %s: %s (đỉnh lãi %s giá)", TFN[k], DirName(g_t[k].dir), Money(net), why, Gia(g_t[k].peak)),
          (net >= 0.0 ? C_GREEN : C_RED));
   Csv(k, "CLOSE", g_t[k].dir, g_t[k].lots0, (g_t[k].dir > 0 ? g_tk.bid : g_tk.ask), g_t[k].sl, g_t[k].t1, g_t[k].t2, net, why);
   Snd(net >= 0.0 ? "news.wav" : "stops.wav");
   ZeroMemory(g_t[k]);
   GvSet(Sk(k, "tk"), 0.0);
   g_statsDirty = true;
  }

//+------------------------------------------------------------------+
//| Quản lý lệnh đang mở                                             |
//+------------------------------------------------------------------+
double LockMinPrice()
  {
   return MathMax(InpLockMin * g_unit, CommissionPrice() + g_tick);
  }

//--- SL cứu hộ / TP2 thật trên sàn
void SyncRealStops(const int k, const double cp)
  {
   if(NowMs() < g_nextMod[k] || g_t[k].why != WHY_NONE)
      return;
   int d = g_t[k].dir;
   double curSL = PositionGetDouble(POSITION_SL), curTP = PositionGetDouble(POSITION_TP);
   double wantSL = curSL, wantTP = curTP;
   if(InpEmergencySL && curSL <= 0.0)
      wantSL = NormPrice(g_t[k].entry - d * MathAbs(g_t[k].entry - g_t[k].sl) * InpEmergencyMult);
   if(InpLockRealSL && g_t[k].locked && !g_t[k].realMoved)
      wantSL = NormPrice(g_t[k].entry + d * LockMinPrice());
   if(InpRealTP && InpTP2CloseAll && curTP <= 0.0)
      wantTP = g_t[k].t2;
   bool chSL = (MathAbs(wantSL - curSL) > g_tick * 0.5), chTP = (MathAbs(wantTP - curTP) > g_tick * 0.5);
   if(!chSL && !chTP)
      return;
   double gap = MathMax(StopsDist(), FreezeDist()) + g_tick;
   //--- SL/TP đang có nằm quá sát giá: sàn sẽ từ chối mọi lần sửa, chờ giá đi xa
   if((curTP > 0.0 && d * (curTP - cp) < gap) || (curSL > 0.0 && d * (cp - curSL) < gap))
      return;
   if(chSL && wantSL > 0.0 && d * (cp - wantSL) < gap)
     {
      wantSL = curSL;
      chSL = false;
     }
   if(chTP && wantTP > 0.0 && d * (wantTP - cp) < gap)
     {
      wantTP = curTP;
      chTP = false;
     }
   if(!chSL && !chTP)
      return;
   g_nextMod[k] = NowMs() + 1000;
   if(ModifyStops(k, g_t[k].ticket, wantSL, wantTP))
     {
      if(chSL && g_t[k].locked)
        {
         g_t[k].realMoved = true;
         SaveTrade(k);
        }
     }
   else
      g_nextMod[k] = NowMs() + 3000;
  }

void ManageTrade(const int k)
  {
   ulong tk = FindOwn(k);
   if(tk == 0)
     {
      if(!g_t[k].on)
         return;
      if(!g_t[k].seen && NowMs() - g_t[k].openMs < 10000)
         return;                       // vị thế chưa kịp hiện trên terminal
      FinalizeTrade(k);
      return;
     }
   if(!g_t[k].on || (g_t[k].seen && g_t[k].ticket != tk))
     {
      if(g_t[k].on)
         FinalizeTrade(k);
      if(!PositionSelectByTicket(tk))
         return;
      AdoptPosition(k, tk);
      if(!g_t[k].on)
         return;
     }
   if(!PositionSelectByTicket(tk))
      return;
   if(!g_t[k].seen)
     {
      g_t[k].seen = true;
      g_t[k].ticket = tk;
      g_t[k].posId = PositionGetInteger(POSITION_IDENTIFIER);
      g_t[k].entry = PositionGetDouble(POSITION_PRICE_OPEN);
      SaveTrade(k);
     }
   double vol = PositionGetDouble(POSITION_VOLUME);
   int    d = g_t[k].dir;
   double cp = (d > 0 ? g_tk.bid : g_tk.ask);          // giá đóng thật
   //--- giá kiểm soát: spread giãn đột ngột không được làm dính SL ảo / mức khóa
   double ms = InpMaxSpread * g_unit;
   double cc = (d > 0 ? MathMax(g_tk.bid, g_tk.ask - ms) : MathMin(g_tk.ask, g_tk.bid + ms));
   double prof = d * (cp - g_t[k].entry);
   double profC = d * (cc - g_t[k].entry);
   bool save = false;

   if(prof > g_t[k].peak)
     {
      save = (g_t[k].locked || prof - g_t[k].peak > 0.2 * g_unit);
      g_t[k].peak = prof;
     }

   //--- khóa lãi từ InpLockStart giá, kéo bám giá
   if(!g_t[k].locked && g_t[k].peak >= InpLockStart * g_unit)
     {
      g_t[k].locked = true;
      g_t[k].lockLv = 0.0;
      save = true;
     }
   if(g_t[k].locked)
     {
      double trail = MathMax(InpLockTrail * g_unit, InpLockTrailATR * g_t[k].atr);
      double lv = MathMax(LockMinPrice(), g_t[k].peak - trail);
      if(lv > g_t[k].lockLv + g_tick * 0.5)
        {
         if(g_t[k].lockLv <= 0.0)
            Notify(StringFormat("%s KHÓA LÃI %s: lãi %s giá, giữ ít nhất %s giá", TFN[k], DirName(d), Gia(g_t[k].peak), Gia(lv)), C_GOLD);
         g_t[k].lockLv = lv;
         save = true;
        }
     }

   //--- điều kiện đóng
   if(g_t[k].why == WHY_NONE)
     {
      if(d * (cc - g_t[k].sl) <= 0.0)
         g_t[k].why = WHY_SL;
      else
         if(g_t[k].locked && profC <= g_t[k].lockLv)
            g_t[k].why = WHY_LOCK;
         else
            if(InpTP2CloseAll && d * (cp - g_t[k].t2) >= 0.0)
               g_t[k].why = WHY_TP2;
            else
               if(IsFridayStop())
                  g_t[k].why = WHY_FRIDAY;
               else
                  if(g_dayStop)
                     g_t[k].why = WHY_DAY;
      if(g_t[k].why != WHY_NONE)
         save = true;
     }
   if(save)
      SaveTrade(k);
   if(g_t[k].why != WHY_NONE)
     {
      CloseVolume(k, tk, d, vol, WhyTag(g_t[k].why));
      return;
     }

   //--- TP1 của chỉ báo: chốt một phần
   if(!g_t[k].done1 && d * (cp - g_t[k].t1) >= 0.0)
     {
      double part = FloorLots(g_t[k].lots0 * InpTP1ClosePct / 100.0);
      double vmin = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
      bool can = (InpTP1ClosePct > 0.0 && part >= vmin && vol - part >= vmin - 1e-9);
      if(!can)
        {
         g_t[k].done1 = true;
         if(InpTP1ClosePct > 0.0)
            Log(TFN[k] + " chạm TP1, lot quá nhỏ để chia: giữ tiếp, mức khóa bám giá", C_GREEN);
         SaveTrade(k);
        }
      else
         if(CloseVolume(k, tk, d, part, "TP1"))
           {
            g_t[k].done1 = true;
            SaveTrade(k);
            g_statsDirty = true;
            Notify(StringFormat("%s TP1 %s: chốt %s lot tại %s", TFN[k], DirName(d), DoubleToString(part, VolDigits()), Px(cp)), C_GREEN);
            Csv(k, "TP1", d, part, cp, g_t[k].sl, g_t[k].t1, g_t[k].t2, 0.0, "chốt một phần");
            Snd("news.wav");
           }
      return;
     }
   SyncRealStops(k, cp);
  }

//+------------------------------------------------------------------+
//| Vào lệnh                                                         |
//+------------------------------------------------------------------+
//--- xử lý xong một tín hiệu: ghi lý do vào nhật ký trên bảng
void SigDone(const int k, const string msg, const color c = C_DIM)
  {
   g_pendOn[k] = false;
   g_wait[k] = "";
   g_sigDone[k] = g_pend[k].bar;
   GvSet(Sk(k, "sd"), (double)(long)g_pend[k].bar);
   if(msg != "")
      Log(StringFormat("%s %s %d: %s", TFN[k], DirName(g_pend[k].dir), g_pend[k].score, msg), c);
  }

double CalcLots(const int dir, const double price, const double dist, string &why)
  {
   double vmin = SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
   double base = MathMin(AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY));
   double per = LossPerLot(dir, price, dist) + g_comm;
   if(InpRiskPct <= 0.0)
     {
      double f = FloorLots(InpFixedLot);
      if(f < vmin)
         f = vmin;
      return f;
     }
   if(per <= 0.0 || base <= 0.0)
     {
      why = "không tính được giá trị lot";
      return 0.0;
     }
   double lots = FloorLots(base * InpRiskPct / 100.0 / per);
   if(lots >= vmin)
      return lots;
   double pct = 100.0 * vmin * per / base;
   if(!InpAllowMinLot)
     {
      why = StringFormat("BỎ, vốn không đủ lot tối thiểu (1 SL = %.1f%% vốn)", pct);
      return 0.0;
     }
   if(InpMaxMinLotRiskPct > 0.0 && pct > InpMaxMinLotRiskPct)
     {
      why = StringFormat("BỎ, VỐN NHỎ: 1 SL = %.1f%% vốn > %.1f%%", pct, InpMaxMinLotRiskPct);
      return 0.0;
     }
   return vmin;
  }

//--- tổng tiền có thể mất của các lệnh đang mở (lệnh đã khóa lãi tính bằng 0)
double OpenRisk()
  {
   double r = 0.0;
   for(int k = 0; k < NTF; k++)
      if(g_t[k].on && !g_t[k].locked)
         r += LossPerLot(g_t[k].dir, g_t[k].entry, g_t[k].dir * (g_t[k].entry - g_t[k].sl)) * g_t[k].lots0;
   return r;
  }

//--- nến mới vừa đóng ở khung k: có mũi tên thì đưa vào hàng chờ
void CheckSignal(const int k)
  {
   int n = g_s[k].nsg;
   if(n == 0 || g_s[k].sg[n - 1].bar != g_s[k].last || g_s[k].last <= g_sigDone[k])
      return;
   g_pend[k] = g_s[k].sg[n - 1];
   g_pendOn[k] = true;
   g_wait[k] = "";
   g_pendTo[k] = (datetime)((long)g_s[k].cur + MathMin((long)InpMaxEntryDelayMin * 60, (long)g_s[k].sec * 2 / 5));
  }

void TryEntry(const int k)
  {
   if(!g_pendOn[k])
      return;
   int dir = g_pend[k].dir;
   if(TimeCurrent() > g_pendTo[k])
     {
      SigDone(k, "bỏ, hết giờ vào lệnh" + (g_wait[k] == "" ? "" : " (" + g_wait[k] + ")"), C_ORANGE);
      return;
     }
   if(!g_tf[k])
     {
      SigDone(k, "bỏ, khung này đang TẮT");
      return;
     }
   if(g_paused)
     {
      SigDone(k, "bỏ, bot đang TẠM DỪNG", C_ORANGE);
      return;
     }
   if((dir > 0 && !g_buy) || (dir < 0 && !g_sell))
     {
      SigDone(k, "bỏ, chiều " + DirName(dir) + " đang TẮT");
      return;
     }
   if(!TrendOk(k, g_pend[k].e, g_pend[k].close, dir))
     {
      SigDone(k, "bỏ, xu hướng không rõ / ngược chiều");
      return;
     }
   if(g_dayStop)
     {
      SigDone(k, "bỏ, đã chạm lỗ tối đa trong ngày", C_ORANGE);
      return;
     }
   if(g_statsDirty)
     {
      g_statsMs = 0;
      UpdateStats();
     }
   if(InpMaxLossTradesDay > 0 && g_todayLoss >= InpMaxLossTradesDay)
     {
      SigDone(k, StringFormat("bỏ, đã thua %d lệnh hôm nay", g_todayLoss), C_ORANGE);
      return;
     }
   if(IsFridayStop())
     {
      SigDone(k, "bỏ, tối thứ Sáu");
      return;
     }
   if(g_t[k].on)
     {
      if(g_t[k].dir == dir)
        {
         SigDone(k, "đã có lệnh cùng chiều ở khung này");
         return;
        }
      if(!InpCloseOnOpposite)
        {
         SigDone(k, "bỏ, đang giữ lệnh ngược chiều");
         return;
        }
      if(g_t[k].why == WHY_NONE)
        {
         g_t[k].why = WHY_FLIP;
         SaveTrade(k);
        }
      g_wait[k] = "đóng lệnh cũ để đảo chiều";
      return;                          // tick sau sẽ mở khi lệnh cũ đã đóng
     }
   //--- không ôm hai chiều: khung lớn được ưu tiên
   for(int w = k + 1; w < NTF; w++)
      if(g_t[w].on && g_t[w].dir != dir)
        {
         SigDone(k, "bỏ, ngược lệnh " + TFN[w] + " đang giữ");
         return;
        }
   for(int w = 0; w < k; w++)
      if(g_t[w].on && g_t[w].dir != dir)
        {
         if(!InpCloseOnOpposite)
           {
            SigDone(k, "bỏ, ngược lệnh " + TFN[w] + " đang giữ");
            return;
           }
         if(g_t[w].why == WHY_NONE)
           {
            g_t[w].why = WHY_FLIP;
            SaveTrade(w);
           }
         g_wait[k] = "đóng lệnh " + TFN[w] + " ngược chiều";
         return;
        }
   if(NettingBusy())
     {
      SigDone(k, "bỏ, tài khoản Netting đang có lệnh khác cùng symbol", C_ORANGE);
      return;
     }
   int cnt = OpenCount();
   if(cnt >= (g_netting ? 1 : MathMax(1, InpMaxTrades)))
     {
      SigDone(k, StringFormat("bỏ, đang mở đủ %d lệnh", cnt));
      return;
     }

   double close = g_pend[k].close, atr = g_pend[k].atr;
   double sl = NormPrice(ClampSL(g_pend[k])), t1 = NormPrice(g_pend[k].t1), t2 = NormPrice(g_pend[k].t2);
   double price = (dir > 0 ? g_tk.ask : g_tk.bid);
   //--- điều kiện tạm thời: chờ trong thời gian cho phép
   if(Spread() > InpMaxSpread * g_unit)
     {
      g_wait[k] = StringFormat("spread %.2f giá quá rộng", Spread() / g_unit);
      return;
     }
   string why = "";
   if(NewsBlocked(why))
     {
      g_wait[k] = why;
      return;
     }
   if(InpMaxRunATR > 0.0 && dir * (price - close) > InpMaxRunATR * atr + Spread())
     {
      g_wait[k] = "giá đã chạy xa, chờ lùi về";
      return;
     }
   double dist = dir * (price - sl);
   if(dist < MathMax(3.0 * Spread(), StopsDist() + g_tick) || dir * (t2 - price) < InpLockStart * g_unit)
     {
      SigDone(k, "bỏ, giá đã sát SL hoặc sát TP");
      return;
     }
   double lots = CalcLots(dir, price, dist, why);
   if(lots <= 0.0)
     {
      SigDone(k, why, C_ORANGE);
      return;
     }
   double risk = LossPerLot(dir, price, dist) * lots, eq = AccountInfoDouble(ACCOUNT_EQUITY);
   if(InpMaxTotalRiskPct > 0.0 && cnt > 0 && OpenRisk() + risk > eq * InpMaxTotalRiskPct / 100.0)
     {
      SigDone(k, StringFormat("bỏ, tổng rủi ro sẽ vượt %.1f%% vốn", InpMaxTotalRiskPct), C_ORANGE);
      return;
     }
   if(NowMs() < g_nextOpenMs)
      return;
   double rsl = (InpEmergencySL ? NormPrice(price - dir * dist * InpEmergencyMult) : 0.0);
   double rtp = (InpRealTP && InpTP2CloseAll ? t2 : 0.0);
   long   posId = 0;
   double fill = 0.0;
   if(!OpenMarket(k, dir, lots, rsl, rtp, posId, fill, why))
     {
      if(g_wait[k] != why)
         Log(TFN[k] + " mở lệnh chưa được: " + why, C_RED);
      g_wait[k] = why;
      return;
     }
   ZeroMemory(g_t[k]);
   g_t[k].on = true;
   g_t[k].ticket = (ulong)posId;
   g_t[k].posId = posId;
   g_t[k].dir = dir;
   g_t[k].entry = fill;
   g_t[k].sig = g_pend[k].bar;
   g_t[k].sl = sl;
   g_t[k].t1 = t1;
   g_t[k].t2 = t2;
   g_t[k].atr = atr;
   g_t[k].lots0 = lots;
   g_t[k].openMs = NowMs();
   g_t[k].done1 = (dir * (t1 - fill) < InpLockStart * g_unit);  // TP1 quá gần: để mức khóa lo
   SaveTrade(k);
   SigDone(k, "");
   Notify(StringFormat("%s MỞ %s %s lot tại %s, SL ảo %s, TP %s / %s", TFN[k], DirName(dir), DoubleToString(lots, VolDigits()),
                       Px(fill), Px(sl), Px(t1), Px(t2)), (dir > 0 ? C_GREEN : C_RED));
   Csv(k, "OPEN", dir, lots, fill, sl, t1, t2, 0.0, StringFormat("diem %d, ATR %.2f, SL cuu ho %s, rui ro %.2f", g_pend[k].score, atr, Px(rsl), risk));
   Snd("ok.wav");
   g_statsDirty = true;
  }

//+------------------------------------------------------------------+
//| Ngày mới, giới hạn lỗ, thống kê hôm nay                          |
//+------------------------------------------------------------------+
int DayKeyNow()
  {
   MqlDateTime s;
   TimeToStruct(TimeCurrent(), s);
   return s.year * 1000 + s.day_of_year;
  }

datetime DayStartServer() { return (datetime)((long)TimeCurrent() - (long)TimeCurrent() % 86400); }

void CheckNewDay()
  {
   int k = DayKeyNow();
   if(k == g_dayKey)
      return;
   g_dayKey = k;
   if((int)GvGet("dk", -1) == k)
     {
      g_dayEq = GvGet("de", AccountInfoDouble(ACCOUNT_EQUITY));
      g_dayStop = (GvGet("ds", 0) > 0.5);
     }
   else
     {
      g_dayEq = AccountInfoDouble(ACCOUNT_EQUITY);
      g_dayStop = false;
      GvSet("dk", k);
      GvSet("de", g_dayEq);
      GvSet("ds", 0.0);
     }
   CalcCommission();
   g_statsDirty = true;
  }

void CheckDailyLoss()
  {
   if(InpMaxDailyLossPct <= 0.0 || g_dayStop || g_dayEq <= 0.0)
      return;
   double eq = AccountInfoDouble(ACCOUNT_EQUITY);
   if(eq > g_dayEq * (1.0 - InpMaxDailyLossPct / 100.0))
      return;
   g_dayStop = true;
   GvSet("ds", 1.0);
   Notify(StringFormat("Lỗ trong ngày chạm %.1f%%: đóng hết lệnh, nghỉ đến mai", InpMaxDailyLossPct), C_RED);
  }

void UpdateStats()
  {
   if(!g_statsDirty || NowMs() - g_statsMs < 1000)
      return;
   g_statsMs = NowMs();
   g_statsDirty = false;
   g_todayPL = 0.0;
   g_todayWin = 0;
   g_todayLoss = 0;
   datetime from = DayStartServer();
   if(!HistorySelect(from, (datetime)((long)TimeCurrent() + 86400)))
      return;
   long   ids[];
   double pl[];
   int n = HistoryDealsTotal();
   for(int i = 0; i < n; i++)
     {
      ulong d = HistoryDealGetTicket(i);
      if(d == 0 || HistoryDealGetString(d, DEAL_SYMBOL) != g_sym || SlotOf((ulong)HistoryDealGetInteger(d, DEAL_MAGIC)) < 0)
         continue;
      double net = HistoryDealGetDouble(d, DEAL_PROFIT) + HistoryDealGetDouble(d, DEAL_SWAP) +
                   HistoryDealGetDouble(d, DEAL_COMMISSION) + HistoryDealGetDouble(d, DEAL_FEE);
      g_todayPL += net;
      long id = HistoryDealGetInteger(d, DEAL_POSITION_ID);
      int q = -1;
      for(int j = ArraySize(ids) - 1; j >= 0; j--)
         if(ids[j] == id)
           {
            q = j;
            break;
           }
      if(q < 0)
        {
         q = ArraySize(ids);
         ArrayResize(ids, q + 1);
         ArrayResize(pl, q + 1);
         ids[q] = id;
         pl[q] = 0.0;
        }
      pl[q] += net;
     }
   for(int j = 0; j < ArraySize(ids); j++)
     {
      bool live = false;
      for(int k = 0; k < NTF; k++)
         if(g_t[k].on && ids[j] == g_t[k].posId)
            live = true;
      if(live)
         continue;
      if(pl[j] >= 0.0)
         g_todayWin++;
      else
         g_todayLoss++;
     }
  }

//+------------------------------------------------------------------+
//| Tự kiểm tra: vì sao bot chưa thể vào lệnh?                       |
//+------------------------------------------------------------------+
bool MarketOpen()
  {
   datetime now = TimeTradeServer();
   MqlDateTime s;
   TimeToStruct(now, s);
   long sec = (long)now % 86400;
   datetime a, b;
   bool any = false;
   for(uint i = 0; i < 10 && SymbolInfoSessionTrade(g_sym, (ENUM_DAY_OF_WEEK)s.day_of_week, i, a, b); i++)
     {
      any = true;
      if(sec >= (long)a && sec < (long)b)
         return true;
     }
   return (!any && s.day_of_week >= 1 && s.day_of_week <= 5 && (long)TimeTradeServer() - (long)TimeCurrent() < 600);
  }

void SelfCheck()
  {
   if(g_stateMs != 0 && NowMs() - g_stateMs < 1000)
      return;
   g_stateMs = NowMs();
   g_stateOk = false;
   g_stateC = C_RED;
   if(!g_tester)
     {
      if(TerminalInfoInteger(TERMINAL_CONNECTED) == 0)
        {
         g_state = "MẤT KẾT NỐI SÀN";
         return;
        }
      if(TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) == 0)
        {
         g_state = "CHƯA BẬT NÚT ALGO TRADING";
         return;
        }
      if(MQLInfoInteger(MQL_TRADE_ALLOWED) == 0)
        {
         g_state = "BẬT 'ALLOW ALGO TRADING' CHO BOT (F7)";
         return;
        }
      if(AccountInfoInteger(ACCOUNT_TRADE_ALLOWED) == 0)
        {
         g_state = "TÀI KHOẢN CHỈ XEM (MẬT KHẨU ĐỌC)";
         return;
        }
      if(AccountInfoInteger(ACCOUNT_TRADE_EXPERT) == 0)
        {
         g_state = "SÀN CẤM EA TRÊN TÀI KHOẢN NÀY";
         return;
        }
      long tm = SymbolInfoInteger(g_sym, SYMBOL_TRADE_MODE);
      if(tm == SYMBOL_TRADE_MODE_DISABLED || tm == SYMBOL_TRADE_MODE_CLOSEONLY)
        {
         g_state = g_sym + " KHÔNG CHO MỞ LỆNH";
         return;
        }
      if(!MarketOpen())
        {
         g_state = "THỊ TRƯỜNG ĐÓNG CỬA";
         g_stateC = C_ORANGE;
         return;
        }
     }
   if(g_dayStop || (InpMaxLossTradesDay > 0 && g_todayLoss >= InpMaxLossTradesDay))
     {
      g_state = "ĐỦ LỖ HÔM NAY, NGHỈ ĐẾN MAI";
      return;
     }
   g_stateC = C_ORANGE;
   if(g_paused)
     {
      g_state = "ĐANG TẠM DỪNG";
      return;
     }
   if(!g_buy && !g_sell)
     {
      g_state = "ĐANG TẮT CẢ BUY VÀ SELL";
      return;
     }
   int on = 0, rd = 0;
   for(int k = 0; k < NTF; k++)
      if(g_tf[k])
        {
         on++;
         if(g_s[k].ok)
            rd++;
        }
   if(on == 0)
     {
      g_state = "ĐANG TẮT CẢ 4 KHUNG";
      return;
     }
   if(!g_offOk)
     {
      g_state = "CHỜ GIÁ ĐẦU TIÊN";
      return;
     }
   if(rd < on)
     {
      g_state = StringFormat("ĐANG TẢI DỮ LIỆU (%d/%d KHUNG)", rd, on);
      return;
     }
   g_stateOk = true;
   g_stateC = C_GREEN;
   g_state = "SẴN SÀNG, CHỜ TÍN HIỆU";
  }

//--- vốn có đủ cho lot tối thiểu của khung k không (ước lượng SL = InpMaxSLATR x ATR)
bool SmallCapital(const int k, double &need)
  {
   need = 0.0;
   if(InpRiskPct <= 0.0 || !g_s[k].ok || g_tk.bid <= 0.0 || AccountInfoDouble(ACCOUNT_BALANCE) <= 0.0)
      return false;
   double dist = (InpMaxSLATR > 0.0 ? InpMaxSLATR : 1.5) * g_s[k].atr;
   double per = (LossPerLot(1, g_tk.ask, dist) + g_comm) * SymbolInfoDouble(g_sym, SYMBOL_VOLUME_MIN);
   double pct = (InpAllowMinLot && InpMaxMinLotRiskPct > 0.0 ? InpMaxMinLotRiskPct : (InpAllowMinLot ? 100.0 : InpRiskPct));
   need = per * 100.0 / pct;
   return (MathMin(AccountInfoDouble(ACCOUNT_BALANCE), AccountInfoDouble(ACCOUNT_EQUITY)) < need);
  }

//+------------------------------------------------------------------+
//| Hiển thị                                                         |
//+------------------------------------------------------------------+
//--- Chỉ dùng lệnh vẽ KHÔNG CHỜ (không ObjectFind / ChartGet trong lúc chạy): giao diện MT5 bận
//--- cũng không được làm chậm việc canh SL ảo và mức khóa.
bool ObjDirty(const string n, const string key, bool &isNew)
  {
   int k = ArraySize(g_objN);
   isNew = false;
   for(int i = 0; i < k; i++)
      if(g_objN[i] == n)
        {
         if(g_objK[i] == key)
            return false;
         g_objK[i] = key;
         g_drawn = true;
         return true;
        }
   ArrayResize(g_objN, k + 1, 64);
   ArrayResize(g_objK, k + 1, 64);
   g_objN[k] = n;
   g_objK[k] = key;
   isNew = true;
   g_drawn = true;
   return true;
  }

void ResetDraw()
  {
   ArrayResize(g_objN, 0, 64);
   ArrayResize(g_objK, 0, 64);
   ObjectsDeleteAll(0, PFX + "L_");
   g_suiteRev = -1;
  }

void Lbl(const string name, const int x, const int y, const string text, const color clr, const int size,
         const string font = "Segoe UI", const ENUM_ANCHOR_POINT anchor = ANCHOR_LEFT_UPPER)
  {
   string n = PFX + name;
   bool isNew = false;
   if(!ObjDirty(n, StringFormat("%d|%d|%d|%d|%s|%s", x, y, (int)clr, (int)anchor, font, text), isNew))
      return;
   if(isNew)
     {
      ObjectCreate(0, n, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
     }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, anchor);
   ObjectSetString(0, n, OBJPROP_TEXT, (text == "" ? " " : text));
   ObjectSetString(0, n, OBJPROP_FONT, font);
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, n, OBJPROP_COLOR, clr);
  }

void Box(const string name, const int x, const int y, const int w, const int h, const color bg, const color border)
  {
   string n = PFX + name;
   bool isNew = false;
   if(!ObjDirty(n, StringFormat("%d|%d|%d|%d|%d|%d", x, y, w, h, (int)bg, (int)border), isNew))
      return;
   if(isNew)
     {
      ObjectCreate(0, n, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, n, OBJPROP_BORDER_TYPE, BORDER_FLAT);
     }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, n, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, n, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, n, OBJPROP_COLOR, border);
  }

void Btn(const string name, const int x, const int y, const int w, const int h, const string text, const color bg, const color fg)
  {
   string n = PFX + name;
   bool isNew = false;
   if(!ObjDirty(n, StringFormat("%d|%d|%d|%d|%d|%d|%s", x, y, w, h, (int)bg, (int)fg, text), isNew))
      return;
   if(isNew)
     {
      ObjectCreate(0, n, OBJ_BUTTON, 0, 0, 0);
      ObjectSetInteger(0, n, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetString(0, n, OBJPROP_FONT, "Segoe UI Semibold");
      ObjectSetInteger(0, n, OBJPROP_FONTSIZE, 8);
      ObjectSetInteger(0, n, OBJPROP_BORDER_COLOR, C_LINE);
     }
   ObjectSetInteger(0, n, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, n, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, n, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, n, OBJPROP_YSIZE, h);
   ObjectSetString(0, n, OBJPROP_TEXT, text);
   ObjectSetInteger(0, n, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, n, OBJPROP_COLOR, fg);
   ObjectSetInteger(0, n, OBJPROP_STATE, false);
  }

void HLine(const string name, const double p, const color c, const ENUM_LINE_STYLE st, const string text)
  {
   string n = PFX + "L_" + name;
   if(p <= 0.0)
     {
      for(int i = ArraySize(g_objN) - 1; i >= 0; i--)
         if(g_objN[i] == n)
           {
            ArrayRemove(g_objN, i, 1);
            ArrayRemove(g_objK, i, 1);
            ObjectDelete(0, n);
            g_drawn = true;
           }
      return;
     }
   bool isNew = false;
   if(!ObjDirty(n, Px(p), isNew))
      return;
   if(isNew)
     {
      ObjectCreate(0, n, OBJ_HLINE, 0, 0, p);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, n, OBJPROP_BACK, true);
     }
   ObjectSetDouble(0, n, OBJPROP_PRICE, p);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, st);
   ObjectSetString(0, n, OBJPROP_TEXT, text);
   ObjectSetString(0, n, OBJPROP_TOOLTIP, text + " " + Px(p));
  }

void HideFrom(const string group, const int from, const int to)
  {
   for(int i = from; i < to; i++)
      Lbl(group + IntegerToString(i), 0, 0, "", C_DIM, 8);
  }

string Cut(const string s, const int n) { return (StringLen(s) <= n ? s : StringSubstr(s, 0, n - 2) + ".."); }
string Hm(const datetime t) { return TimeToString(t, TIME_MINUTES); }

string SigWhen(const datetime t)
  {
   MqlDateTime a, b;
   TimeToStruct(t, a);
   TimeToStruct(TimeCurrent(), b);
   return (a.day_of_year == b.day_of_year && a.year == b.year ? Hm(t) : StringFormat("%02d/%02d", a.day, a.mon));
  }

//--- bảng điều khiển của bot (bên phải)
void DrawPanel()
  {
   int x = MathMax(4, g_width - PW - 12), y = 26, L = x + 10, Rr = x + PW - 10;
   int nOpen = OpenCount();
   int H = 30 + 22 + 4 * 22 + 8 + 76 + 6 + (nOpen > 0 ? nOpen * 34 + 6 : 24) + 6 + 66 + 92;
   Box("bg", x, y, PW, H, C_BG, C_LINE);
   Box("hd", x, y, PW, 28, C_BG2, C_LINE);
   Lbl("t1", L, y + 6, EA_NAME, C_GOLD, 10, "Segoe UI Semibold");
   Lbl("t2", Rr, y + 7, g_sym + "  v" + EA_VERSION, C_DIM, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
   int yy = y + 34;
   Lbl("h0", L, yy, "KHUNG", C_DIM, 8);
   Lbl("h1", x + 62, yy, "XU HƯỚNG", C_DIM, 8);
   Lbl("h2", x + 158, yy, "MŨI TÊN CUỐI", C_DIM, 8);
   Lbl("h3", Rr, yy, "LỆNH", C_DIM, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
   yy += 16;
   for(int k = 0; k < NTF; k++)
     {
      string q = IntegerToString(k);
      Btn("bT" + q, x + 8, yy, 44, 19, TFN[k], (g_tf[k] ? C_GREEN : C_BG2), (g_tf[k] ? C_BG : C_DIM));
      string tr = "đang tải", sg = "chưa có", st = "chờ";
      color  tc = C_DIM, sc = C_DIM, oc = C_DIM;
      if(g_s[k].ok)
        {
         bool up = TrendOk(k, g_s[k].e, g_s[k].close, 1), dn = TrendOk(k, g_s[k].e, g_s[k].close, -1);
         int su = g_s[k].Stack(1);
         tr = (up && dn ? "KHÔNG LỌC" : (up ? "TĂNG" : (dn ? "GIẢM" : "KHÔNG RÕ"))) + StringFormat(" %d/4", MathMax(su, 4 - su));
         tc = (up && dn ? C_TXT : (up ? C_GREEN : (dn ? C_RED : C_ORANGE)));
         if(g_s[k].nsg > 0)
           {
            int i = g_s[k].nsg - 1;
            sg = StringFormat("%s %d  %s", DirName(g_s[k].sg[i].dir), g_s[k].sg[i].score, SigWhen(g_s[k].sg[i].bar));
            sc = (g_s[k].sg[i].dir > 0 ? C_GREEN : C_RED);
           }
        }
      double need = 0.0;
      if(g_t[k].on)
        {
         double pr = g_t[k].dir * ((g_t[k].dir > 0 ? g_tk.bid : g_tk.ask) - g_t[k].entry);
         st = Gia(pr) + " giá";
         oc = (pr >= 0.0 ? C_GREEN : C_RED);
        }
      else
         if(!g_tf[k])
            st = "TẮT";
         else
            if(g_pendOn[k])
              {
               st = "chờ khớp";
               oc = C_GOLD;
              }
            else
               if(SmallCapital(k, need))
                 {
                  st = "VỐN NHỎ";
                  oc = C_ORANGE;
                 }
      Lbl("a" + q, x + 62, yy + 3, tr, tc, 8, "Segoe UI Semibold");
      Lbl("b" + q, x + 158, yy + 3, sg, sc, 8, "Segoe UI Semibold");
      Lbl("c" + q, Rr, yy + 3, st, oc, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
      yy += 22;
     }
   yy += 4;
   //--- nhật ký: vì sao vào / không vào lệnh
   Box("p1", x + 8, yy, PW - 16, 76, C_BG2, C_LINE);
   for(int i = 0; i < 5; i++)
      Lbl("g" + IntegerToString(i), L + 2, yy + 3 + i * 14, Cut(g_log[i], 60), (i == 0 && g_logC[i] == C_DIM ? C_TXT : g_logC[i]), 8);
   yy += 82;
   //--- lệnh đang mở
   int hb = (nOpen > 0 ? nOpen * 34 + 6 : 24);
   Box("p2", x + 8, yy, PW - 16, hb, C_BG2, C_LINE);
   int row = 0;
   for(int k = NTF - 1; k >= 0; k--)
     {
      if(!g_t[k].on)
         continue;
      double cp = (g_t[k].dir > 0 ? g_tk.bid : g_tk.ask), pr = g_t[k].dir * (cp - g_t[k].entry);
      int oy = yy + 4 + row * 34;
      Lbl("o" + IntegerToString(row * 3), L + 2, oy, TFN[k] + " " + DirName(g_t[k].dir) + " " + DoubleToString(g_t[k].lots0, VolDigits()) + " @ " + Px(g_t[k].entry),
          (g_t[k].dir > 0 ? C_GREEN : C_RED), 8, "Segoe UI Semibold");
      Lbl("o" + IntegerToString(row * 3 + 1), Rr - 2, oy, (g_t[k].locked ? "KHÓA " + Gia(g_t[k].lockLv) + "   " : "") + Gia(pr) + " giá",
          (g_t[k].locked ? C_GOLD : (pr >= 0.0 ? C_GREEN : C_RED)), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
      Lbl("o" + IntegerToString(row * 3 + 2), L + 2, oy + 16, "SL ảo " + Px(g_t[k].sl) + "   TP1 " + Px(g_t[k].t1) + (g_t[k].done1 ? " (xong)" : "") + "   TP2 " + Px(g_t[k].t2), C_DIM, 8);
      row++;
     }
   if(row == 0)
     {
      Lbl("o0", L + 2, yy + 4, "Chưa có lệnh mở", C_DIM, 8);
      HideFrom("o", 1, NTF * 3);
     }
   else
      HideFrom("o", row * 3, NTF * 3);
   yy += hb + 6;

   SelfCheck();
   Lbl("d5", L, yy, "Trạng thái", C_DIM, 8);
   Lbl("d6", Rr, yy, g_state, g_stateC, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 16;
   Lbl("d1", L, yy, "Hôm nay", C_DIM, 8);
   Lbl("d2", Rr, yy, Money(g_todayPL) + "   thắng " + IntegerToString(g_todayWin) + " / thua " + IntegerToString(g_todayLoss),
       (g_todayPL >= 0.0 ? C_GREEN : C_RED), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 16;
   Lbl("d3", L, yy, "Spread", C_DIM, 8);
   Lbl("d4", Rr, yy, DoubleToString(Spread() / g_unit, 2) + " / " + DoubleToString(InpMaxSpread, 2) + " giá",
       (Spread() <= InpMaxSpread * g_unit ? C_TXT : C_ORANGE), 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
   yy += 16;
   Lbl("d7", L, yy, "Giờ UTC / server", C_DIM, 8);
   Lbl("d8", Rr, yy, (g_off == 0 && !g_offOk ? "..." : Hm((datetime)((long)TimeCurrent() - g_off)) + " / GMT" + StringFormat("%+d", g_off / 3600)), C_TXT, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
   yy += 20;

   int bw = (PW - 24) / 2;
   Btn("bBuy", x + 8, yy, bw, 24, (g_buy ? "BUY: BẬT" : "BUY: TẮT"), (g_buy ? C_GREEN : C_BG2), (g_buy ? C_BG : C_DIM));
   Btn("bSell", x + 16 + bw, yy, bw, 24, (g_sell ? "SELL: BẬT" : "SELL: TẮT"), (g_sell ? C_RED : C_BG2), (g_sell ? C_BG : C_DIM));
   yy += 28;
   Btn("bTrend", x + 8, yy, bw, 24, "LỌC HƯỚNG: " + TrendName(g_trend), (g_trend == TREND_OFF ? C_ORANGE : C_BG2), (g_trend == TREND_OFF ? C_BG : C_TXT));
   Btn("bInfo", x + 16 + bw, yy, bw, 24, (g_info ? "ẨN BẢNG CHỈ BÁO" : "HIỆN BẢNG CHỈ BÁO"), C_BG2, C_TXT);
   yy += 28;
   Btn("bPause", x + 8, yy, bw, 24, (g_paused ? "CHẠY TIẾP" : "TẠM DỪNG"), (g_paused ? C_ORANGE : C_BG2), (g_paused ? C_BG : C_TXT));
   bool cf = (g_handMs > GetTickCount64());
   Btn("bClose", x + 16 + bw, yy, bw, 24, (cf ? "BẤM LẦN NỮA ĐỂ ĐÓNG" : "ĐÓNG HẾT LỆNH"), (cf ? C_RED : C_BG2), C_TXT);
  }

//--- đẩy nến sang trái để bảng không che nến mới nhất; trả lại như cũ khi gỡ bot
void ShiftChart(const bool on)
  {
   if(!g_draw || !InpPanel)
      return;
   if(!on)
     {
      if(g_shiftOld >= 0)
        {
         ChartSetDouble(0, CHART_SHIFT_SIZE, g_shiftSize);
         ChartSetInteger(0, CHART_SHIFT, g_shiftOld != 0);
        }
      g_shiftOld = -1;
      return;
     }
   if(g_shiftOld < 0)
     {
      g_shiftOld = (int)ChartGetInteger(0, CHART_SHIFT);
      g_shiftSize = ChartGetDouble(0, CHART_SHIFT_SIZE);
     }
   if(g_width < PW + 200)
      return;
   ChartSetInteger(0, CHART_SHIFT, true);
   ChartSetDouble(0, CHART_SHIFT_SIZE, MathMin(50.0, MathMax(10.0, 100.0 * (PW + 24) / g_width)));
  }

//--- khung đang hiện chỉ báo: khung của chart, không thuộc 4 khung thì dùng H1
int ViewTf()
  {
   for(int k = 0; k < NTF; k++)
      if(TFS[k] == _Period)
         return k;
   return NTF - 1;
  }

string Pct(const int a, const int b) { return (b > 0 ? IntegerToString((int)MathRound(100.0 * a / b)) + "%" : "-"); }
string Pip(const double v)           { return DoubleToString(v / (g_unit * 0.1), 0) + "p"; }

//--- bảng số liệu của chỉ báo (bên trái)
void DrawInfo()
  {
   int k = ViewTf();
   if(!g_s[k].ok || !g_s[k].hasDay)
      return;
   int x = 8, y = 26, L = x + 8, Rr = x + IW - 8;
   Box("I_bg", x, y, IW, 468, C_BG, C_LINE);
   Box("I_hd", x, y, IW, 24, C_BG2, C_GREEN);
   Lbl("I_t", L, y + 5, "MARKET MAKER FULL SUITE", C_TXT, 8, "Segoe UI Semibold");
   Lbl("I_t2", Rr, y + 5, TFN[k], C_GREEN, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   int yy = y + 30;
   int rise = g_s[k].Level(-1), fall = g_s[k].Level(1), su = g_s[k].Stack(1);
   Lbl("I_a1", L, yy, "Cấp ngày", C_DIM, 8);
   Lbl("I_a2", Rr, yy, (rise > 0 ? "TĂNG (RISE) L" + IntegerToString(rise) : (fall > 0 ? "GIẢM (FALL) L" + IntegerToString(fall) : "ĐI NGANG L0")),
       (rise > 0 ? C_GREEN : (fall > 0 ? C_RED : C_DIM)), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 15;
   Lbl("I_a3", L, yy, "EMA STACK", C_DIM, 8);
   Lbl("I_a4", Rr, yy, StringFormat("%d/4 %s", MathMax(su, 4 - su), (su > 2 ? "TĂNG" : (su < 2 ? "GIẢM" : "LẪN LỘN"))), (su > 2 ? C_GREEN : (su < 2 ? C_RED : C_ORANGE)), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 15;
   double dh = MathMax(g_s[k].d.hi, g_tk.bid), dl = (g_tk.bid > 0.0 ? MathMin(g_s[k].d.lo, g_tk.bid) : g_s[k].d.lo);
   double cl = (g_tk.bid > 0.0 ? g_tk.bid : g_s[k].close), ar = g_s[k].d.ah - g_s[k].d.al, av = (g_s[k].acnt > 0 ? g_s[k].asum / g_s[k].acnt : 0.0);
   bool as = g_s[k].d.asia;
   Lbl("I_a5", L, yy, "Biên độ phiên Á", C_DIM, 8);
   Lbl("I_a6", Rr, yy, (as ? Pip(ar) + (av > 0.0 ? "  (" + IntegerToString((int)MathRound(100.0 * ar / av)) + "% TB)" : "") : "chưa có"), C_VIOLET, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 15;
   Lbl("I_a7", L, yy, "Đỉnh ngày (UTC)", C_DIM, 8);
   Lbl("I_a8", Rr, yy, Px(dh) + "  " + Hm((datetime)((long)g_s[k].d.hiT - g_off)), C_GREEN, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 15;
   Lbl("I_a9", L, yy, "Đáy ngày (UTC)", C_DIM, 8);
   Lbl("I_b0", Rr, yy, Px(dl) + "  " + Hm((datetime)((long)g_s[k].d.loT - g_off)), C_RED, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   yy += 20;

   Box("I_p1", x + 4, yy, IW - 8, 66, C_BG2, C_LINE);
   Lbl("I_c0", L, yy + 3, "Hôm nay", C_VIOLET, 8, "Segoe UI Semibold");
   Lbl("I_c1", L, yy + 17, "Đỉnh / đáy phiên Á", C_DIM, 8);
   Lbl("I_c2", Rr, yy + 17, (as ? Px(g_s[k].d.ah) + " / " + Px(g_s[k].d.al) : "-"), C_TXT, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   bool sh = (as && dh > g_s[k].d.ah), sl = (as && dl < g_s[k].d.al);
   Lbl("I_c3", L, yy + 32, "Quét thanh khoản", C_DIM, 8);
   Lbl("I_c4", Rr, yy + 32, (sh && sl ? "Đã quét 2 đầu" : (sh ? "Đã quét đỉnh" : (sl ? "Đã quét đáy" : "Chưa quét"))), (sh || sl ? C_GOLD : C_DIM), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   const string en[3] = {"EMA50", "EMA200", "EMA800"};
   for(int q = 0; q < 3; q++)
      Lbl("I_e" + IntegerToString(q), L + q * 74, yy + 48, (cl > g_s[k].e[q + 2] ? "▲ " : "▼ ") + en[q], (cl > g_s[k].e[q + 2] ? C_GREEN : C_RED), 8, "Segoe UI Semibold");
   yy += 71;

   //--- đỉnh/đáy ngày hình thành ở phiên nào (bỏ ngày đầu bị cắt và ngày hôm nay)
   int nd = ArraySize(g_s[k].days), hh[4] = {0, 0, 0, 0}, ll[4] = {0, 0, 0, 0}, wh[7] = {0, 0, 0, 0, 0, 0, 0}, wl[7] = {0, 0, 0, 0, 0, 0, 0}, nw = 0;
   long wk = -1;
   double wHi = 0.0, wLo = 0.0;
   int wHd = 0, wLd = 0;
   for(int i = 1; i < nd; i++)
     {
      hh[Ses(g_s[k].days[i].hiH)]++;
      ll[Ses(g_s[k].days[i].loH)]++;
      long w = (g_s[k].days[i].key + 3) / 7;
      int  dw = (int)((g_s[k].days[i].key + 4) % 7);
      if(w != wk)
        {
         if(wk >= 0)
           {
            wh[wHd]++;
            wl[wLd]++;
            nw++;
           }
         wk = w;
         wHi = g_s[k].days[i].hi;
         wLo = g_s[k].days[i].lo;
         wHd = dw;
         wLd = dw;
        }
      if(g_s[k].days[i].hi > wHi)
        {
         wHi = g_s[k].days[i].hi;
         wHd = dw;
        }
      if(g_s[k].days[i].lo < wLo)
        {
         wLo = g_s[k].days[i].lo;
         wLd = dw;
        }
     }
   Box("I_p2", x + 4, yy, IW - 8, 80, C_BG2, C_LINE);
   Lbl("I_f0", L, yy + 3, StringFormat("Đỉnh/đáy ngày theo phiên (%d ngày)", MathMax(0, nd - 1)), C'96,165,250', 8, "Segoe UI Semibold");
   Lbl("I_f1", L + 128, yy + 3 + 12, "Đỉnh", C_DIM, 8);
   Lbl("I_f2", Rr, yy + 3 + 12, "Đáy", C_DIM, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
   const string sn[4] = {"Phiên Á", "London", "New York", "Cuối ngày"};
   for(int q = 0; q < 4; q++)
     {
      string z = IntegerToString(q);
      Lbl("I_g" + z, L, yy + 26 + q * 13, sn[q], C_TXT, 8);
      Lbl("I_h" + z, L + 128, yy + 26 + q * 13, Pct(hh[q], nd - 1), (hh[q] == MathMax(MathMax(hh[0], hh[1]), MathMax(hh[2], hh[3])) ? C_GOLD : C_TXT), 8, "Segoe UI Semibold");
      Lbl("I_i" + z, Rr, yy + 26 + q * 13, Pct(ll[q], nd - 1), (ll[q] == MathMax(MathMax(ll[0], ll[1]), MathMax(ll[2], ll[3])) ? C_GOLD : C_TXT), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
     }
   yy += 85;
   Box("I_p3", x + 4, yy, IW - 8, 56, C_BG2, C_LINE);
   Lbl("I_j0", L, yy + 3, StringFormat("Đỉnh/đáy tuần theo thứ (%d tuần)", nw), C_GOLD, 8, "Segoe UI Semibold");
   Lbl("I_j1", L, yy + 28, "Đỉnh", C_GREEN, 8);
   Lbl("I_j2", L, yy + 41, "Đáy", C_RED, 8);
   for(int q = 1; q <= 5; q++)
     {
      string z = IntegerToString(q);
      int px = L + 4 + q * 36;
      Lbl("I_k" + z, px, yy + 15, "T" + IntegerToString(q + 1), C_DIM, 8);
      Lbl("I_l" + z, px, yy + 28, Pct(wh[q], nw), C_TXT, 8, "Segoe UI Semibold");
      Lbl("I_m" + z, px, yy + 41, Pct(wl[q], nw), C_TXT, 8, "Segoe UI Semibold");
     }
   yy += 61;

   //--- 4 tín hiệu gần nhất
   int ns = g_s[k].nsg;
   Box("I_p4", x + 4, yy, IW - 8, 72, C_BG2, C_LINE);
   int nb = 0;
   for(int i = 0; i < ns; i++)
      if(g_s[k].sg[i].dir > 0)
         nb++;
   Lbl("I_n0", L, yy + 3, StringFormat("Tín hiệu gần đây (BUY %d / SELL %d)", nb, ns - nb), C_GOLD, 8, "Segoe UI Semibold");
   for(int q = 0; q < 4; q++)
     {
      string z = IntegerToString(q);
      int i = ns - 1 - q;
      bool has = (i >= 0);
      Lbl("I_o" + z, L, yy + 17 + q * 13, (has ? (g_s[k].sg[i].dir > 0 ? "● BUY PFL " : "● SELL PFH ") + IntegerToString(g_s[k].sg[i].score) : ""),
          (has && g_s[k].sg[i].dir > 0 ? C_GREEN : C_RED), 8, "Segoe UI Semibold");
      Lbl("I_q" + z, L + 92, yy + 17 + q * 13, (has ? Px(g_s[k].sg[i].close) : ""), C_TXT, 8);
      Lbl("I_r" + z, Rr, yy + 17 + q * 13, (has ? IntegerToString(g_s[k].Count() - g_s[k].sg[i].idx) + " nến trước" : ""), C_DIM, 8, "Segoe UI", ANCHOR_RIGHT_UPPER);
     }
   yy += 77;

   //--- thành tích của tín hiệu theo đúng SL/TP chỉ báo (chưa tính spread)
   int nn = 0, win = 0;
   double sw = 0.0, sls = 0.0;
   for(int i = 0; i < ns; i++)
      if(g_s[k].sg[i].res != RES_OPEN)
        {
         nn++;
         if(g_s[k].sg[i].pts > 0.0)
           {
            win++;
            sw += g_s[k].sg[i].pts;
           }
         else
            sls -= g_s[k].sg[i].pts;
        }
   Box("I_p5", x + 4, yy, IW - 8, 58, C_BG2, C_LINE);
   Lbl("I_s0", L, yy + 3, "Thống kê mũi tên (chưa trừ spread)", C_GREEN, 8, "Segoe UI Semibold");
   Lbl("I_s1", L, yy + 17, "Tỷ lệ thắng", C_DIM, 8);
   Lbl("I_s2", Rr, yy + 17, Pct(win, nn) + StringFormat("   %d/%d", win, nn), C_TXT, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   Lbl("I_s3", L, yy + 30, "Tổng / hệ số lợi nhuận", C_DIM, 8);
   Lbl("I_s4", Rr, yy + 30, (sw >= sls ? "+" : "-") + Pip(MathAbs(sw - sls)) + "   " + (sls > 0.0 ? DoubleToString(sw / sls, 2) : "-"), (sw >= sls ? C_GREEN : C_RED), 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
   Lbl("I_s5", L, yy + 43, "Lãi TB / lỗ TB", C_DIM, 8);
   Lbl("I_s6", Rr, yy + 43, (win > 0 ? "+" + Pip(sw / win) : "-") + " / " + (nn > win ? "-" + Pip(sls / (nn - win)) : "-"), C_TXT, 8, "Segoe UI Semibold", ANCHOR_RIGHT_UPPER);
  }

int Ses(const int h) { return (h < InpAsiaEndH ? 0 : (h < InpNyStartH ? 1 : (h < InpNyEndH ? 2 : 3))); }

void HideInfo()
  {
   for(int i = ArraySize(g_objN) - 1; i >= 0; i--)
      if(StringFind(g_objN[i], PFX + "I_") == 0)
        {
         ObjectDelete(0, g_objN[i]);
         ArrayRemove(g_objN, i, 1);
         ArrayRemove(g_objK, i, 1);
         g_drawn = true;
        }
  }

//--- vẽ mũi tên, nhãn điểm, hộp phiên Á, đường ASIA H/L, SL/TP của tín hiệu đang chạy
void Seg(const string n, const ENUM_OBJECT type, const datetime t1, const double p1, const datetime t2, const double p2, const color c, const int style, const int w, const bool fill)
  {
   ObjectCreate(0, n, type, 0, t1, p1, t2, p2);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, style);
   ObjectSetInteger(0, n, OBJPROP_WIDTH, w);
   ObjectSetInteger(0, n, OBJPROP_FILL, fill);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
   if(type == OBJ_TREND)
      ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
  }

void Txt(const string n, const datetime t, const double p, const string s, const color c, const int size, const ENUM_ANCHOR_POINT an)
  {
   ObjectCreate(0, n, OBJ_TEXT, 0, t, p);
   ObjectSetString(0, n, OBJPROP_TEXT, s);
   ObjectSetString(0, n, OBJPROP_FONT, "Segoe UI Semibold");
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, size);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, an);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
  }

void DrawSuite()
  {
   if(!InpShowIndicator || g_orig)
      return;
   int k = -1;
   for(int q = 0; q < NTF; q++)
      if(TFS[q] == _Period)
         k = q;
   if(k < 0 || !g_s[k].ok || (g_suiteRev == g_s[k].rev && g_suiteTf == k))
      return;
   g_suiteRev = g_s[k].rev;
   g_suiteTf = k;
   ObjectsDeleteAll(0, PFX + "S_");
   long aEnd = InpAsiaEndH * 3600;
   int nd = ArraySize(g_s[k].days);
   for(int i = MathMax(0, nd - InpAsiaBoxes); i < nd; i++)
      if(g_s[k].days[i].asia)
        {
         datetime t0 = (datetime)(g_s[k].days[i].key * 86400 + g_off);
         Seg(PFX + "S_A" + IntegerToString(g_s[k].days[i].key), OBJ_RECTANGLE, t0, g_s[k].days[i].ah, (datetime)((long)t0 + aEnd), g_s[k].days[i].al, C_ASIA, STYLE_SOLID, 1, true);
        }
   if(g_s[k].hasDay && g_s[k].d.asia)
     {
      datetime t0 = (datetime)(g_s[k].d.key * 86400 + g_off), t1 = (datetime)((long)t0 + aEnd), t2 = (datetime)((long)t0 + 86400);
      Seg(PFX + "S_NOW", OBJ_RECTANGLE, t0, g_s[k].d.ah, t1, g_s[k].d.al, C_ASIAN, STYLE_SOLID, 1, true);
      Seg(PFX + "S_AH", OBJ_TREND, t1, g_s[k].d.ah, t2, g_s[k].d.ah, C_VIOLET, STYLE_DASH, 1, false);
      Seg(PFX + "S_AL", OBJ_TREND, t1, g_s[k].d.al, t2, g_s[k].d.al, C_VIOLET, STYLE_DASH, 1, false);
      Txt(PFX + "S_AHT", t2, g_s[k].d.ah, " ASIA H " + Px(g_s[k].d.ah), C_VIOLET, 8, ANCHOR_LEFT);
      Txt(PFX + "S_ALT", t2, g_s[k].d.al, " ASIA L " + Px(g_s[k].d.al), C_VIOLET, 8, ANCHOR_LEFT);
     }
   int ns = g_s[k].nsg;
   for(int i = MathMax(0, ns - 200); i < ns; i++)
     {
      int dir = g_s[k].sg[i].dir;
      color c = (dir > 0 ? C_GREEN : C_RED);
      string id = IntegerToString((long)g_s[k].sg[i].bar);
      string n = PFX + "S_R" + id;
      double p = g_s[k].sg[i].ext - dir * 0.5 * g_s[k].sg[i].atr;
      ObjectCreate(0, n, OBJ_ARROW, 0, g_s[k].sg[i].bar, p);
      ObjectSetInteger(0, n, OBJPROP_ARROWCODE, (dir > 0 ? 233 : 234));
      ObjectSetInteger(0, n, OBJPROP_ANCHOR, (dir > 0 ? ANCHOR_TOP : ANCHOR_BOTTOM));
      ObjectSetInteger(0, n, OBJPROP_COLOR, c);
      ObjectSetInteger(0, n, OBJPROP_WIDTH, 3);
      ObjectSetInteger(0, n, OBJPROP_BACK, true);
      ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, n, OBJPROP_HIDDEN, true);
      ObjectSetString(0, n, OBJPROP_TOOLTIP, StringFormat("%s %d điểm | SL %s | TP1 %s | TP2 %s", DirName(dir), g_s[k].sg[i].score,
                      Px(g_s[k].sg[i].sl), Px(g_s[k].sg[i].t1), Px(g_s[k].sg[i].t2)));
      Txt(PFX + "S_X" + id, g_s[k].sg[i].bar, g_s[k].sg[i].ext - dir * g_s[k].sg[i].atr, (dir > 0 ? "PFL " : "PFH ") + IntegerToString(g_s[k].sg[i].score), c, 9, (dir > 0 ? ANCHOR_UPPER : ANCHOR_LOWER));
     }
   if(g_s[k].active >= 0)
     {
      int i = g_s[k].active;
      datetime t0 = g_s[k].sg[i].bar, t2 = (datetime)((long)g_s[k].cur + 10 * g_s[k].sec);
      Seg(PFX + "S_L0", OBJ_TREND, t0, g_s[k].sg[i].sl, t2, g_s[k].sg[i].sl, C_RED, STYLE_DOT, 1, false);
      Seg(PFX + "S_L1", OBJ_TREND, t0, g_s[k].sg[i].t1, t2, g_s[k].sg[i].t1, C_GREEN, STYLE_DOT, 1, false);
      Seg(PFX + "S_L2", OBJ_TREND, t0, g_s[k].sg[i].t2, t2, g_s[k].sg[i].t2, C_GREEN, STYLE_DOT, 1, false);
      Txt(PFX + "S_L0T", t2, g_s[k].sg[i].sl, " SL " + Px(g_s[k].sg[i].sl), C_RED, 8, ANCHOR_LEFT);
      Txt(PFX + "S_L1T", t2, g_s[k].sg[i].t1, " TP1 " + Px(g_s[k].sg[i].t1), C_GREEN, 8, ANCHOR_LEFT);
      Txt(PFX + "S_L2T", t2, g_s[k].sg[i].t2, " TP2 " + Px(g_s[k].sg[i].t2), C_GREEN, 8, ANCHOR_LEFT);
     }
   g_drawn = true;
  }

//--- đường SL ảo / khóa lãi của từng lệnh bot đang giữ
void DrawLines()
  {
   for(int k = 0; k < NTF; k++)
     {
      bool on = g_t[k].on;
      HLine(TFN[k] + "SL", (on ? g_t[k].sl : 0.0), C_RED, STYLE_DASH, TFN[k] + " SL ẢO");
      HLine(TFN[k] + "LK", (on && g_t[k].locked ? NormPrice(g_t[k].entry + g_t[k].dir * g_t[k].lockLv) : 0.0), C_GOLD, STYLE_SOLID, TFN[k] + " KHÓA LÃI");
      HLine(TFN[k] + "T1", (on && !g_t[k].done1 ? g_t[k].t1 : 0.0), C_GREEN, STYLE_DOT, TFN[k] + " TP1");
      HLine(TFN[k] + "T2", (on ? g_t[k].t2 : 0.0), C_GREEN, STYLE_DASH, TFN[k] + " TP2");
     }
  }

void Refresh(const bool force)
  {
   if(!g_draw)
      return;
   ulong now = GetTickCount64();
   if(!force && now - g_visMs < 300)
      return;
   g_visMs = now;
   g_drawn = false;
   DrawSuite();
   if(InpShowIndicator && g_info && !g_orig && (!InpPanel || g_width >= IW + PW + 40))   // chart hẹp: nhường chỗ cho bảng bot
      DrawInfo();
   else
      HideInfo();
   if(InpPanel)
     {
      DrawPanel();
      DrawLines();
     }
   if(g_drawn)
      ChartRedraw(0);
  }

//+------------------------------------------------------------------+
//| Nút bật/tắt: nhớ lại sau khi khởi động; đổi tham số thì theo tham số |
//+------------------------------------------------------------------+
double InputSnap()
  {
   return (InpAllowBuy ? 1 : 0) + (InpAllowSell ? 2 : 0) + (InpM5 ? 4 : 0) + (InpM15 ? 8 : 0) + (InpM30 ? 16 : 0) + (InpH1 ? 32 : 0) + 64 * (int)InpTrendMode;
  }

void LoadToggles()
  {
   g_buy = InpAllowBuy;
   g_sell = InpAllowSell;
   g_tf[0] = InpM5;
   g_tf[1] = InpM15;
   g_tf[2] = InpM30;
   g_tf[3] = InpH1;
   g_trend = (int)InpTrendMode;
   g_paused = false;
   if(!g_tester && GvGet("in2", -1) == InputSnap())
     {
      g_buy = (GvGet("bB", g_buy ? 1 : 0) > 0.5);
      g_sell = (GvGet("bS", g_sell ? 1 : 0) > 0.5);
      g_paused = (GvGet("bP", 0) > 0.5);
      g_info = (GvGet("bI", 1) > 0.5);
      g_trend = (int)GvGet("bR", g_trend);
      for(int k = 0; k < NTF; k++)
         g_tf[k] = (GvGet("bT" + TFN[k], g_tf[k] ? 1 : 0) > 0.5);
     }
   GvSet("in2", InputSnap());
   SaveToggles();
  }

void SaveToggles()
  {
   GvSet("bB", (g_buy ? 1.0 : 0.0));
   GvSet("bS", (g_sell ? 1.0 : 0.0));
   GvSet("bP", (g_paused ? 1.0 : 0.0));
   GvSet("bI", (g_info ? 1.0 : 0.0));
   GvSet("bR", (double)g_trend);
   for(int k = 0; k < NTF; k++)
      GvSet("bT" + TFN[k], (g_tf[k] ? 1.0 : 0.0));
  }

//+------------------------------------------------------------------+
//| Nạp và cập nhật bộ chỉ báo                                       |
//+------------------------------------------------------------------+
void LoadSuites()
  {
   for(int k = 0; k < NTF; k++)
      if(g_s[k].Load())
         CheckSignal(k);                    // vừa bật bot mà nến cuối có mũi tên: vẫn xét
  }

//--- sàn đổi giờ mùa hè/mùa đông: xác nhận 2 nến liên tiếp rồi tính lại từ đầu
void CheckOffset()
  {
   if(!g_offOk)
     {
      int o = WantOffset();
      bool same = (o == g_off && g_s[3].ok);
      g_off = o;
      g_offOk = true;
      if(!same)
         LoadSuites();
      else
         for(int k = 0; k < NTF; k++)
            if(g_s[k].ok)
               CheckSignal(k);
      return;
     }
   datetime b0 = iTime(g_sym, (g_tester ? PERIOD_H1 : PERIOD_M5), 0);
   if(b0 == 0 || b0 == g_offBar)
      return;
   g_offBar = b0;
   int o = WantOffset();
   if(o == g_off)
     {
      g_offBad = 0;
      return;
     }
   g_offBad++;
   if(g_offBad >= 2)
     {
      Log(StringFormat("Giờ server đổi GMT%+d -> GMT%+d, tính lại chỉ báo", g_off / 3600, o / 3600), C_ORANGE);
      g_off = o;
      g_offBad = 0;
      LoadSuites();
     }
  }

void UpdateSuites()
  {
   for(int k = 0; k < NTF; k++)
      if(g_s[k].Update())
         CheckSignal(k);
  }

bool HasOriginal()
  {
   for(int i = ObjectsTotal(0) - 1; i >= 0; i--)
      if(StringFind(ObjectName(0, i), "FSMMM") == 0)
         return true;
   return false;
  }

void AddEmaLines()
  {
   g_orig = false;
   if(!g_draw || !InpShowIndicator)
      return;
   for(int i = 0; i < ChartIndicatorsTotal(0, 0); i++)
     {
      string nm = ChartIndicatorName(0, 0, i);
      StringToUpper(nm);
      StringReplace(nm, " ", "");
      if(StringFind(nm, "MARKETMAKER") >= 0 || StringFind(nm, "FULLSUITE") >= 0 || HasOriginal())
        {
         g_orig = true;                   // chart đã có sẵn chỉ báo gốc: không vẽ chồng lên
         return;
        }
      if(StringFind(nm, "MMBEMA") >= 0)
         return;
     }
   g_hEma = iCustom(g_sym, _Period, "::Indicators\\MMB_EMA.ex5");
   if(g_hEma == INVALID_HANDLE || !ChartIndicatorAdd(0, 0, g_hEma))
      Print("[MMB] Không vẽ được đường EMA (lỗi ", GetLastError(), "), bot vẫn chạy bình thường");
  }

//--- cảnh báo một lần sau khi có dữ liệu: các lý do khiến bot sẽ không vào lệnh
void StartReport()
  {
   if(g_stateMs == 0)
      SelfCheck();
   string s = "";
   for(int k = 0; k < NTF; k++)
     {
      double need = 0.0;
      if(g_tf[k] && SmallCapital(k, need))
         s += (s == "" ? "" : ", ") + StringFormat("%s cần %.0f", TFN[k], need);
     }
   if(s != "")
     {
      Log("VỐN NHỎ, sẽ bỏ lệnh khung có 1 SL quá lớn:", C_ORANGE);
      Log(s + " " + AccountInfoString(ACCOUNT_CURRENCY), C_ORANGE);
      if(!g_tester)
         Alert("MM BOT: vốn nhỏ so với lot tối thiểu, bot sẽ bỏ lệnh ở khung: " + s + " " + AccountInfoString(ACCOUNT_CURRENCY) +
               ". Dùng tài khoản CENT, nạp thêm, hoặc tự chấp nhận rủi ro bằng cách tăng 'bỏ lệnh nếu 1 SL > % vốn'.");
     }
   int o = 0;
   if(!g_tester && InpServerGMT == 99 && DetectOffset(o) && o != g_off)
      Log(StringFormat("Kiểm tra giờ máy tính: máy tính ra GMT%+d, lịch sử ra GMT%+d", g_off / 3600, o / 3600), C_ORANGE);
  }

//+------------------------------------------------------------------+
//| Sự kiện                                                          |
//+------------------------------------------------------------------+
bool g_reported = false;

int OnInit()
  {
   g_ready = false;
   g_sym = _Symbol;
   g_digits = (int)SymbolInfoInteger(g_sym, SYMBOL_DIGITS);
   g_point = SymbolInfoDouble(g_sym, SYMBOL_POINT);
   g_tick = SymbolInfoDouble(g_sym, SYMBOL_TRADE_TICK_SIZE);
   if(g_tick <= 0.0)
      g_tick = g_point;
   g_unit = DetectUnit();
   g_tester = (MQLInfoInteger(MQL_TESTER) != 0);
   g_draw = (!g_tester || MQLInfoInteger(MQL_VISUAL_MODE) != 0);
   g_netting = (AccountInfoInteger(ACCOUNT_MARGIN_MODE) != ACCOUNT_MARGIN_MODE_RETAIL_HEDGING);
   g_gvp = "MMB_" + IntegerToString((long)InpMagic) + "_" + g_sym + "_";

   if(InpLockStart <= 0.0 || InpLockTrail <= 0.0 || InpLockTrailATR < 0.0 || InpLockMin < 0.0 || InpLockMin >= InpLockStart)
     {
      Print("[MMB] Khóa lãi: mức bật > 0, khoảng bám > 0, mức giữ tối thiểu phải nhỏ hơn mức bật");
      return INIT_PARAMETERS_INCORRECT;
     }
   if(InpTP1ClosePct < 0.0 || InpTP1ClosePct > 100.0 || InpRiskPct < 0.0 || InpMaxSLATR < 0.0 || InpEmergencyMult < 1.0 ||
      InpSLBufferATR < 0.0 || InpMaxEntryDelayMin < 1 || InpAtrPeriod < 1 || InpTp1R <= 0.0 || InpTp2R <= 0.0 || InpMaxSpread <= 0.0 ||
      InpAsiaEndH < 1 || InpAsiaEndH > 23 || InpNyEndH > 24)
     {
      Print("[MMB] Tham số không hợp lệ: TP1 % 0-100, rủi ro >= 0, SL cứu hộ >= 1, TP x R > 0, spread tối đa > 0");
      return INIT_PARAMETERS_INCORRECT;
     }

   for(int k = 0; k < NTF; k++)
     {
      ZeroMemory(g_t[k]);
      ZeroMemory(g_pend[k]);
      g_pendOn[k] = false;
      g_pendTo[k] = 0;
      g_wait[k] = "";
      g_nextClose[k] = 0;
      g_nextMod[k] = 0;
      g_s[k].Reset(k);
     }
   for(int i = 0; i < ArraySize(g_log); i++)
     {
      g_log[i] = "";
      g_logC[i] = C_DIM;
     }
   ZeroMemory(g_tk);
   g_off = 0;
   g_offOk = false;
   g_offBad = 0;
   g_offBar = 0;
   g_dayKey = -1;
   g_stateMs = 0;
   g_suiteRev = -1;
   g_reported = false;
   g_nextOpenMs = 0;
   if(g_tester)
      GlobalVariablesDeleteAll(g_gvp);
   for(int k = 0; k < NTF; k++)
      g_sigDone[k] = (datetime)(long)GvGet(Sk(k, "sd"), 0);
   LoadToggles();
   if(!g_tester)
      EventSetTimer(1);
   PrintFormat("[MMB] %s v%s | %s | 1 giá = %s | %s | lọc xu hướng %s | BUY %s SELL %s", EA_NAME, EA_VERSION, g_sym,
               DoubleToString(g_unit, g_digits), (g_netting ? "NETTING" : "HEDGING"), TrendName(g_trend),
               (g_buy ? "bật" : "tắt"), (g_sell ? "bật" : "tắt"));
   ResetDraw();
   if(g_draw)
     {
      g_width = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
      ChartSetInteger(0, CHART_EVENT_OBJECT_DELETE, true);
      ShiftChart(true);
      AddEmaLines();
     }
   if(!g_tester && TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) == 0)
      Alert("MM BOT: chưa bật nút Algo Trading trên thanh công cụ, bot không thể vào lệnh.");
   g_ready = true;
   Refresh(true);
   return INIT_SUCCEEDED;
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   for(int k = 0; k < NTF; k++)
      if(g_t[k].on)
         SaveTrade(k);
   if(g_hEma != INVALID_HANDLE)
     {
      for(int i = ChartIndicatorsTotal(0, 0) - 1; i >= 0; i--)
        {
         string nm = ChartIndicatorName(0, 0, i);
         if(StringFind(nm, "MMB EMA") >= 0)
            ChartIndicatorDelete(0, 0, nm);
        }
      IndicatorRelease(g_hEma);
      g_hEma = INVALID_HANDLE;
     }
   ObjectsDeleteAll(0, PFX);
   ShiftChart(false);
   ChartRedraw(0);
  }

void OnTick()
  {
   if(!g_ready || !SymbolInfoTick(g_sym, g_tk) || g_tk.bid <= 0.0 || g_tk.ask <= 0.0)
      return;
   //--- canh lệnh trước, tính chỉ báo và vẽ sau
   CheckNewDay();
   CheckDailyLoss();
   for(int k = 0; k < NTF; k++)
      ManageTrade(k);
   CheckOffset();
   UpdateSuites();
   UpdateStats();
   for(int k = NTF - 1; k >= 0; k--)      // khung lớn vào trước
      TryEntry(k);
   if(!g_reported && g_s[0].ok && g_s[1].ok && g_s[2].ok && g_s[3].ok)
     {
      g_reported = true;
      StartReport();
     }
   Refresh(false);
  }

void OnTimer()
  {
   if(!g_ready || g_tester)
      return;
   //--- đang chờ đóng lệnh (nút bấm / sàn từ chối lần trước): thử lại mà không cần chờ tick
   for(int k = 0; k < NTF; k++)
      if(g_t[k].on && g_t[k].why != WHY_NONE && SymbolInfoTick(g_sym, g_tk) && g_tk.bid > 0.0 && g_tk.ask > 0.0)
         ManageTrade(k);
   //--- gắn bot lúc thị trường đóng cửa: vẫn tính và vẽ chỉ báo để xem
   if(!g_offOk)
     {
      bool need = false;
      for(int k = 0; k < NTF; k++)
         if(!g_s[k].ok && NowMs() >= g_s[k].retryMs)
            need = true;
      if(need)
        {
         g_off = (InpServerGMT >= -12 && InpServerGMT <= 14 ? InpServerGMT * 3600
                  : (int)(MathRound((double)((long)TimeTradeServer() - (long)TimeGMT()) / 3600.0) * 3600.0));
         SymbolInfoTick(g_sym, g_tk);
         for(int k = 0; k < NTF; k++)
            if(!g_s[k].ok)
               g_s[k].Load();
        }
     }
   Refresh(false);
  }

void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
  {
   if(trans.type == TRADE_TRANSACTION_DEAL_ADD && trans.symbol == g_sym)
      g_statsDirty = true;
  }

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(id == CHARTEVENT_CHART_CHANGE)
     {
      int w = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS);
      if(w != g_width)
        {
         g_width = w;
         ShiftChart(true);
         Refresh(true);
        }
      return;
     }
   if(id == CHARTEVENT_OBJECT_DELETE)
     {
      //--- ai đó xóa object của bảng: vẽ lại từ đầu
      if(StringFind(sparam, PFX) == 0 && StringFind(sparam, PFX + "L_") != 0 && StringFind(sparam, PFX + "S_") != 0 && StringFind(sparam, PFX + "I_") != 0)
         ResetDraw();
      return;
     }
   if(id != CHARTEVENT_OBJECT_CLICK || StringFind(sparam, PFX) != 0)
      return;
   string n = StringSubstr(sparam, StringLen(PFX));
   if(n == "bBuy")
      g_buy = !g_buy;
   else
      if(n == "bSell")
         g_sell = !g_sell;
      else
         if(n == "bPause")
            g_paused = !g_paused;
         else
            if(n == "bInfo")
               g_info = !g_info;
            else
               if(n == "bTrend")
                  g_trend = (g_trend == TREND_AUTO ? TREND_STACK : (g_trend == TREND_STACK ? TREND_OFF : TREND_AUTO));
               else
                  if(StringLen(n) == 3 && StringSubstr(n, 0, 2) == "bT")
                    {
                     int k = (int)StringToInteger(StringSubstr(n, 2));
                     if(k < 0 || k >= NTF)
                        return;
                     g_tf[k] = !g_tf[k];
                    }
                  else
                     if(n == "bClose")
                       {
                        if(g_handMs > GetTickCount64())
                          {
                           g_handMs = 0;
                           for(int k = 0; k < NTF; k++)
                              if(g_t[k].on && g_t[k].why == WHY_NONE)
                                {
                                 g_t[k].why = WHY_HAND;
                                 SaveTrade(k);
                                }
                          }
                        else
                           g_handMs = GetTickCount64() + 4000;
                       }
                     else
                        return;
   SaveToggles();
   g_stateMs = 0;
   ResetDraw();
   Refresh(true);
  }
//+------------------------------------------------------------------+
