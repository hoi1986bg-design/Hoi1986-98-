# XAU SHOT BASKET – EA vàng MT5 (MQL5), giao dịch theo "rổ lệnh"

Mã nguồn: [`MQL5/Experts/XauShotBasket.mq5`](../MQL5/Experts/XauShotBasket.mq5)
Preset nạp sẵn: [`MQL5/Presets/`](../MQL5/Presets/) gồm Video/ECN, Standard USD, Cent và Prop Firm.

EA này được **dựng lại** từ hai nguồn:
- **video** quay tab *Inputs* (bảng thông số) của một EA vàng bán trên MQL5 Market;
- **4 ảnh chụp**: chart kèm panel, và lịch sử lệnh các ngày 18/11 và 23/10.

Tên, logo và giao diện của sản phẩm gốc **không** được sao chép. Các tên SNIPER / SHOT / SWING chỉ là tên chiến lược chung.

> **Nói rõ ngay từ đầu:**
> - **Phần quản lý rổ lệnh** (chia TP, hòa vốn, trailing, cách tính lot) được dựng lại **khớp từng con số** trong lịch sử lệnh ở ảnh. Xem mục 2.3.
> - **Phần điểm vào lệnh** của EA gốc là mã đóng, không ai nhìn được. EA này **tái dựng hợp lý** dựa trên các nhãn hiển thị trên panel (xu hướng M15/H1/H4, phiên Á, NY open, DXY, SMT, ADR, "chờ giá bật lại tại mốc"…), thời điểm vào lệnh trong lịch sử và các tham số trong video. Vì vậy **không thể cam kết trùng 100% điểm vào** với bot gốc.

---

## 1. Bảng thông số trong video, dịch sang tiếng Việt

Video quay EA phiên bản 1.20 trên XAUUSD H1. Cột bên phải là tên tham số tương ứng trong EA này. **Giá trị mặc định của EA = giá trị trong video.**

### 1.1 Rủi ro
| Thông số trong video | Giá trị | Tham số EA |
|---|---|---|
| Rủi ro mỗi tín hiệu, % tài khoản (tính chung cho tất cả lệnh của rổ) | 2.0 | `InpRiskPercent` |
| Lot cố định mỗi lệnh khi Rủi ro = 0 (gợi ý 0.01 cho mỗi 500 USD) | 0.01 | `InpFixedLot` |
| Số lệnh mỗi tín hiệu SNIPER & SHOT | 5 | `InpTradesShot` |
| Số lệnh mỗi tín hiệu SHOT SWING | 5 | `InpTradesSwing` |

### 1.2 Bảo vệ tài khoản
| Thông số | Giá trị | Tham số EA |
|---|---|---|
| Lỗ tối đa trong ngày, % equity | 5.0 | `InpMaxDailyLossPct` |
| Lỗ tổng tối đa, % số dư ban đầu (0 = tắt) | 0.0 | `InpMaxTotalLossPct` |
| Mục tiêu lãi ngày % (0 = tắt) | 0.0 | `InpDailyTargetPct` |
| CHẾ ĐỘ PROP FIRM (rủi ro 1%, lỗ ngày 4%, lỗ tổng 8%, bật lọc tin) | false | `InpPropFirmMode` |

### 1.3 Chi phí sàn
| Thông số | Giá trị | Tham số EA |
|---|---|---|
| Rủi ro không đủ cho lot nhỏ nhất thì vẫn mở 1 lệnh lot tối thiểu của sàn | true | `InpAllowMinLot` |
| Phí hoa hồng 2 chiều / 1 lot (−1 = tự tính từ lịch sử) | −1.0 | `InpCommissionPerLot` |
| Spread tối đa (pip vàng). Video ghi chú "tài khoản Standard: 6 đến …" | 5.0 | `InpMaxSpreadPips` |

### 1.4 Phiên vàng (giờ GMT)
| Thông số | Giá trị | Tham số EA |
|---|---|---|
| Giờ GMT bắt đầu | 7 | `InpSessionStartGMT` |
| Giờ GMT kết thúc | 19 | `InpSessionEndGMT` |
| Không vào lệnh mới buổi chiều New York (12–18 GMT) | false | `InpBlockNYAfternoon` |

### 1.5 Hiển thị
| Thông số | Giá trị | Tham số EA |
|---|---|---|
| Âm thanh | true | `InpSounds` |
| Thanh đen ở đáy chart | true | `InpBottomBar` |
| Mốc cao/thấp ngày trước, tuần trước | true | `InpShowPrevLevels` |
| Chữ chìm (watermark) | true | `InpWatermark` |
| Đường mở phiên Á / London / New York | true | `InpSessionLines` |
| Thông báo bật lên (pop-up) | true | `InpPopups` |
| Mục tiêu tuần % | 3.0 | `InpWeeklyTargetPct` |
| Mũi tên vào lệnh + số tiền mỗi lần đóng | true | `InpTradeArrows` |
| Đường Entry, TP1, TP2, TP3, SL | true | `InpTradeLines` |
| Bối cảnh tổ chức: đồng dollar, phiên Á, NY open, giá Fix | true | `InpContextBar` |
| Màu panel: Vàng / Xanh ngọc + vàng | Vàng | `InpTheme` |
| Áp màu chart của EA | true | `InpApplyChartStyle` |

### 1.6 Chỉ dùng trong Strategy Tester (khi chạy live thì panel điều khiển)
| Thông số | Giá trị | Tham số EA |
|---|---|---|
| Bật SNIPER / SHOT / SWING | true / true / true | `InpSniperOn` / `InpShotOn` / `InpSwingOn`. **Từ bản cập nhật chống SL: SNIPER mặc định TẮT** (xem mục 5.1) |
| Chỉ giao dịch trong khung giờ phiên | true | `InpSessionsOnly` |

> Trong ảnh chụp panel live, người dùng đã **tắt SNIPER**. Muốn chạy giống ảnh thì bấm nút **BAT/TAT** của SNIPER trên panel. Trạng thái các nút được lưu lại, khởi động lại MT5 vẫn giữ nguyên.

### 1.7 Bộ lọc
| Thông số | Giá trị | Tham số EA |
|---|---|---|
| Bật bộ lọc PRO | true | `InpProFilters` |
| Phanh ADR cho SHOT & SNIPER | false | `InpADRBrake` |
| Ghi file CSV vào MQL5\Files | true | `InpWriteCSV` |

### 1.8 Tùy chọn logic
| Thông số | Giá trị | Tham số EA |
|---|---|---|
| SNIPER: sau rổ thua, không mở rổ mới cùng chiều | true | `InpSniperNoSameSideAfterLoss` |
| SNIPER: thời gian nghỉ (số nến M5) | 6 | `InpSniperCooldownBars` |
| SHOT: đóng rổ nếu chưa chạm TP1 / chưa hòa vốn sau X phút | true | `InpShotTimeStop` |
| SHOT: số phút tối đa rổ chưa được bảo vệ | 60 | `InpShotMaxMinutes` |
| SHOT: chặn khung giờ GMT | 12 → 18 | `InpShotBlockFromGMT` / `InpShotBlockToGMT` |
| SHOT: sau rổ thua, không vào cùng chiều gần mức giá đó | true | `InpShotLevelBlock` |
| … thời gian chặn (giờ) / bán kính (pip) | 6 / 30 | `InpShotLevelBlockHours` / `InpShotLevelRadiusPips` |
| SHOT: hòa vốn sau TP1 có cộng phí + spread | true | `InpBECoverCosts` |
| Cả 3 chiến lược: bỏ qua nếu spread + phí > 20% khoảng TP1 | true | `InpCostFilter` / `InpCostMaxPct` |
| SHOT: bỏ qua nếu giá đã chạy quá xa điểm kích hoạt | false | `InpShotNoChase` |
| SHOT: ngưỡng chống xung lực (× ATR M5) | 1.0 | `InpAntiImpulseATR` |
| SNIPER (BTC): không mở rổ trong khung giờ chặn | true, 12–16 GMT | `InpSniperBTCBlock` / `From` / `To` |

### 1.9 SHOT SWING (chỉ vàng)
| Thông số | Giá trị | Tham số EA |
|---|---|---|
| Rủi ro mỗi rổ % | 1.0 | `InpSwingRiskPct` |
| Tổng rủi ro mở tối đa của tất cả rổ SWING % | 3.0 | `InpSwingMaxOpenRiskPct` |
| Luôn mở đủ số lệnh yêu cầu | false | `InpSwingFullTrades` |
| Lot mỗi lệnh | 0.01 | `InpSwingLotEach` |
| Quản lý đầy đủ: hòa vốn + trailing (false = chỉ TP/SL cố định) | true | `InpSwingManage` |
| Đóng theo thời gian sau N ngày nếu chưa từng đạt +0.5R | 5 | `InpSwingCloseDays` |
| Tối thứ Sáu đóng rổ chưa được bảo vệ | true | `InpSwingFridayClose` |

EA còn có thêm các nhóm **8. QUAN LY RO** (hệ số TP, hòa vốn, trailing), **9. SNIPER**, **10. SHOT** và **11. SWING**. Các nhóm này để chỉnh chi tiết; giá trị mặc định đã đặt khớp với lịch sử lệnh trong ảnh. Danh sách đầy đủ ở mục 8.

---

## 2. Phân tích ảnh chụp

### 2.1 Panel trên chart
- Chọn tài sản **Gold / Bitcoin**; nhãn **LIVE**, **CONDITIONS OK**, spread hiện tại.
- Lãi hôm nay **+233.73**, equity **5042.34**, lãi/lỗ tháng, tỷ lệ thắng **51%**, sụt giảm (DD) tối đa.
- Thanh **biến động (ATR)**, thanh **phiên** (Á / London / New York / Đóng cửa), điểm **"NEURAL AI 38"**, chuỗi chấm **10 lệnh gần nhất**.
- **TREND M15 ▼ H1 ▼ H4 ▼**.
- 3 khối chiến lược:
  - SNIPER M5: **tắt**;
  - SHOT·SCALPING M5: **+233.73**, trạng thái "Ngoài giờ: SHOT chỉ vào lệnh trong khung GIỜ";
  - SHOT·SWING M5: **+94.29**, trạng thái "Đang chờ giá bật lại tại một mốc…".
- Nút điều khiển: tạm dừng, **GIỜ 04:00–16:00** (giờ máy người dùng UTC−3, tức 07–19 GMT), **ĐÓNG HẾT**, **PROP FIRM**, **RỦI RO NGÀY 0.0% / 5%**.

### 2.2 Thanh bối cảnh phía trên chart
| Ảnh gốc | Ý nghĩa | Trong EA này |
|---|---|---|
| `$ ◆ neutral −0.00%` | Chỉ số đồng USD (DXY) trong ngày đang trung tính | DXY thật, hoặc **DXY tự tính** từ 6 cặp EURUSD, USDJPY, GBPUSD, USDCAD, USDSEK, USDCHF |
| "Rompió el mínimo de Asia y se sostiene" | Giá phá đáy phiên Á và giữ được | Trạng thái phiên Á (6 trạng thái) |
| `NY OPEN ▼ 592 p` | Giá đang thấp hơn giá mở cửa New York 592 pip | Khoảng cách tới NY open, tính theo pip |
| `SMT ▲ divergence` | Phân kỳ vàng/bạc (SMT) | So sánh đáy/đỉnh XAUUSD với XAGUSD trên M15 |
| `ADR 162% - EMPTY` | Biên độ hôm nay đã bằng 162% biên độ trung bình ngày, gần như hết chỗ chạy | ADR 10 ngày, nhãn CÒN NHIỀU / CÒN ÍT / HẾT BIÊN |
| `FIX LONDON PM` | Giờ chốt giá vàng London buổi chiều | Đường dọc Fix AM / Fix PM |

Sàn trong ảnh là Exness (mã `xauusdz`), máy chủ chạy giờ **GMT+0**.

### 2.3 Lịch sử lệnh ngày 18/11: tìm ra công thức quản lý rổ

Với vàng, **1 lot = 100 oz**, nên lãi = lot × quãng giá × 100. Tôi tính lại từng lệnh trong ảnh như sau:

| Rổ (giờ) | Loại | Khoảng SL (R) | Khoảng TP theo từng lệnh | Lãi tính lại | Lãi trong ảnh |
|---|---|---|---|---|---|
| 14:16 | SHOT SELL, 5 × 0.03 | 5.963 | TP1 **3.600** | 0.03×3.6×100 = **10.80** | 10.80 ✔ |
| 14:16 | | | 2 lệnh bị dời SL về entry **−0.45** | 0.03×0.45×100 = **1.35** | 1.35 ✔ |
| 15:14 | SHOT SELL | 6.144 | TP1 3.600 / TP3 19.200 | 10.80 / 1.35 | ✔ |
| 16:15 | SHOT SELL | 5.983 | TP2 **6.000** | **18.00** | 18.00 ✔ |
| 16:15 | | | Lệnh chạy bị trailing đóng ở **−7.234** | **21.70** | 21.70 ✔ |
| 17:31 | SHOT SELL | 6.000 | TP3 **19.200** chạm | **57.60** | 57.60 ✔ |
| 18:05 | SHOT SELL | **5.709** | 3.426 / 5.709 / 18.269 | 10.28 / 1.35 | ✔ |
| 14:50 | SWING, 4 × 0.01 | 10.993 | 6.195 / 10.877 / 34.623 | 6.20 / 10.88 / 10.10 | 6.19 / 10.88 / 10.11 ✔ |

**Kết luận** (đúng với mọi rổ SHOT):

- Đặt **R = khoảng cách SL**. Mọi lệnh trong rổ dùng **chung một SL**.
- Rổ 5 lệnh chia TP như sau: **2 lệnh TP1 = 0.6R**, **2 lệnh TP2 = 1.0R**, **1 lệnh TP3 = 3.2R**.
  - Với R = 6.0: TP là 3.6 / 6.0 / 19.2.
  - Với R = 5.709: TP là 3.426 / 5.709 / 18.269. Khớp tuyệt đối.
- Khi giá **chạm TP1**: SL các lệnh còn lại dời về **entry + (spread + phí)**. Trong ảnh là **0.45$**, vừa đủ bù chi phí, không bao giờ lỗ.
- Khi giá **chạm TP2**: lệnh chạy (TP3) được **trailing**, cách giá khoảng **0.5R**.
- SL của SHOT bị **giới hạn tối đa 60 pip (6.0$)**. Hầu hết rổ trong ảnh có R ≈ 6.0. Rổ 18:05 có R = 5.709, tức SL lấy theo cấu trúc giá và nhỏ hơn mức trần.
- **Khối lượng**: equity 5042 × 2% = 100.84$ cho cả rổ. SL 6$ ứng với 600$/lot, nên tổng 0.168 lot, chia 5 lệnh được 0.0336, làm tròn xuống **0.03 lot/lệnh**. Đúng như ảnh.
- **SWING**: lot cố định **0.01/lệnh**. Số lệnh = 1% rủi ro ÷ rủi ro của 1 lệnh. SL 10.99$ thì 50.42 ÷ 10.99 = 4.58, nên mở **4 lệnh** (rổ 14:50 có 4 lệnh). SL nhỏ hơn thì mở đủ 5 (rổ 16:20).
  - Tỉ lệ TP của rổ SWING này đo được là 0.56R / 0.99R / 3.15R: rất gần 0.6 / 1.0 / 3.2 nhưng **không tuyệt đối**. Có thể bot gốc đo R của SWING từ giá tín hiệu thay vì giá khớp. EA dùng cùng hệ số 0.6 / 1.0 / 3.2 cho cả 3 chiến lược.
- **Thời điểm vào lệnh**:
  - SHOT vào **giữa nến** (14:16:39, 15:14:10, 16:15:45, 17:31:34), tức kích hoạt theo tick khi giá phá mức.
  - SWING vào **đúng lúc mở nến M5** (13:55:01, 14:50:00, 16:20:00), tức xét tín hiệu khi nến M5 vừa đóng.
  - Hai rổ của **cùng một chiến lược không chồng lên nhau**.
- Lịch sử ngày **23/10** cho thấy cùng cấu trúc, với mức khóa hòa vốn 0.30 / 0.10 (phiên bản cũ hơn) và lot 0.01–0.02.

---

## 3. Cách bot VÀO LỆNH

Cả 3 chiến lược đều chạy trên **M5**. Có thể gắn EA vào chart khung nào cũng được, vì EA tự lấy dữ liệu M5 / M15 / H1 / H4.

### 3.0 Cổng kiểm tra chung (cả 3 chiến lược)
Trước khi mở rổ, tất cả điều kiện sau phải đạt:
1. Chưa dừng ngày, chưa dừng hẳn, không đang tạm dừng; Algo Trading bật; còn kết nối máy chủ.
2. Sàn cho phép giao dịch mã này và đúng chiều (sàn có thể chỉ cho Long hoặc Short).
3. **Trong khung giờ 07–19 GMT** (nếu `InpSessionsOnly`). SHOT có thêm khung chặn 12–18 GMT nếu bật `InpBlockNYAfternoon`.
4. **Spread ≤ 5 pip** (0.5$ với vàng).
5. Không có tin mạnh USD trong ±30 phút (nếu bật lọc tin; chế độ Prop Firm tự bật).
6. **Phanh ADR**: SHOT/SNIPER không vào cùng chiều với ngày khi ADR ≥ 100%. Mặc định tắt.
7. Không có rổ **ngược chiều chưa được bảo vệ** (chưa chạm TP1) đang mở.
8. **Bộ lọc chi phí**: (spread + phí) ≤ 20% khoảng TP1.
9. Đủ ký quỹ. Với SWING: tổng rủi ro mở của các rổ SWING ≤ 3%.
10. **Chưa thua quá 3 rổ trong ngày**, và chiến lược đó chưa thua quá 2 rổ trong ngày (mục 5.1).
11. **Không có biến động giật**: ATR M5 hiện tại ≤ 2 lần ATR trung bình.
12. **Tổng rủi ro mở** của tất cả rổ (cả 3 chiến lược) ≤ 4%. Rổ đã hòa vốn không tính rủi ro. Nếu chưa có rổ nào đang rủi ro thì rổ mới luôn được mở.

### 3.1 Điểm hợp lưu 0–100 (thay cho "NEURAL AI")
Điểm được tính cho từng chiều:

| Yếu tố | Điểm |
|---|---|
| H4 cùng chiều | +15 |
| H1 cùng chiều | +20 |
| M15 cùng chiều | +15 |
| Trạng thái phiên Á ủng hộ (phá và giữ, hoặc quét rồi quay lại) | +15 |
| Giá ở đúng phía so với NY open | +10 |
| DXY ngược chiều vàng | +10 (trung tính hoặc không có dữ liệu: +5) |
| SMT phân kỳ cùng chiều | +5 |
| ADR < 100% (còn biên để chạy) | +10 |

Xu hướng của mỗi khung xác định bằng **EMA21 và EMA50**: EMA nhanh nằm trên EMA chậm và nến đóng trên EMA chậm là xu hướng tăng. Trường hợp ngược lại là giảm, còn lại là đi ngang.

### 3.2 SHOT – scalping theo xu hướng (vào giữa nến)
Mỗi khi **nến M5 đóng**, EA kiểm tra (ví dụ cho lệnh SELL; BUY làm ngược lại):
1. **H1 giảm và M15 cũng giảm** (`InpShotNeedM15 = true`; bản cũ chỉ cần M15 không tăng). Với bộ lọc PRO: H4 không tăng và **điểm hợp lưu ≥ 55**.
2. Trên M5: **EMA20 < EMA50**, và nến vừa đóng không hồi quá EMA50 + 0.2 ATR.
3. **Chống xung lực**: nến tăng có thân > 1.0 × ATR M5 thì bỏ qua.
4. Có **nhịp hồi thật**: đỉnh nến vừa đóng chạm gần EMA20 (≥ EMA20 − 0.3 ATR), và **nến vừa đóng là nến tăng**, hoặc nến trước đó tăng còn nến vừa đóng chỉ là nến nhỏ (thân < 0.5 ATR). Bản cũ chấp nhận cả trường hợp nến vừa đóng là nến giảm lớn, tức là vào lệnh đuổi theo giá.
5. Khi đủ điều kiện, EA **"lên đạn"**: điểm kích hoạt = **đáy nến hồi**. Điểm này còn hiệu lực **3 nến M5** và bị hủy nếu giá vượt đỉnh nhịp hồi.

Sau đó EA theo dõi **từng tick**. Giá **phá xuống dưới điểm kích hoạt** thì **mở rổ SELL 5 lệnh ngay lập tức**, giống các lệnh vào giữa nến trong lịch sử.
- **SL cấu trúc** = đỉnh cao nhất 3 nến + 0.1 ATR + spread.
- **SL tối thiểu** = lớn hơn của 30 pip (3$) và **0.8 × ATR M5**, để SL không nằm trong vùng nhiễu. Nếu SL tối thiểu này đã lớn hơn 6$ (thị trường quá giật) thì **bỏ tín hiệu**.
- **SL tối đa** = 60 pip (6$). SL cấu trúc vượt 6$ **không quá 30%** (≤ 7.8$) thì ép về 6$; vượt nhiều hơn thì **bỏ tín hiệu** (bản cũ luôn ép về 6$, khiến SL nằm giữa nhịp hồi và dễ bị quét).
- Không mở nếu vùng giá đó vừa có rổ thua cùng chiều trong 6 giờ (bán kính 30 pip).

### 3.3 SWING – chờ giá bật lại tại mốc (vào lúc mở nến)
Các mốc được theo dõi:
- đỉnh/đáy ngày trước (PDH/PDL) và tuần trước (PWH/PWL);
- đỉnh/đáy phiên Á;
- giá mở cửa New York và giá mở cửa ngày;
- số tròn 50$ (BTC dùng 1000$).

Khi nến M5 đóng, điều kiện SELL (BUY ngược lại) là:
1. H1 hoặc H4 giảm, và H4 không tăng. Với bộ lọc PRO: điểm ≥ 50.
2. Giá đi lên **từ dưới mốc**, nến vừa đóng **chạm mốc** (sai số 0.3 ATR) rồi **đóng lại dưới mốc**: nến giảm, hoặc nến có râu trên ≥ 40%.
3. Mốc chưa được dùng trong 6 giờ qua.

Khi đủ điều kiện thì **vào lệnh ngay lúc mở nến mới**.
- **SL** = đỉnh râu + 0.25 ATR + spread, tối thiểu 50 pip. **SL lớn hơn 150 pip thì bỏ tín hiệu**.
- Lot 0.01/lệnh; số lệnh tính theo 1% rủi ro, tối đa 5.

### 3.4 SNIPER – quét thanh khoản
1. Trong 6 nến M5 gần nhất có một nến **quét qua đỉnh/đáy phiên Á hoặc PDH/PDL**: râu vượt mốc nhưng thân đóng lại bên trong.
2. Nến vừa đóng là **nến xác nhận mạnh**: thân ≥ 0.8 ATR, đóng ngược hướng quét và phá qua nến quét.
3. Bộ lọc PRO: H4 không ngược chiều, hoặc SMT xác nhận.
4. **SL** = cực trị của cú quét + 0.15 ATR + spread, trong khoảng 0.8–4 ATR (quá 4 ATR thì bỏ).
5. Sau mỗi rổ nghỉ **6 nến M5**. Mỗi mốc chỉ vào 1 lần trong ngày. Sau rổ thua: không vào cùng chiều đến hết ngày. Với BTC: chặn 12–16 GMT.

---

## 4. Cách bot CHỐT LỜI (quản lý rổ)

```
Mở rổ: 5 lệnh, cùng SL, lot = (rủi ro % × vốn) ÷ (SL × giá trị 1 lot) ÷ 5
   ├─ Lệnh 1, 2: TP = 0.6R  (TP1)
   ├─ Lệnh 3, 4: TP = 1.0R  (TP2)
   └─ Lệnh 5  : TP = 3.2R  (TP3, lệnh chạy)

Mỗi tick:
   ├─ Giá đạt +0.6R  → SL các lệnh còn lại = giá vào ± (spread + phí)   [hòa vốn có lãi nhỏ]
   ├─ Giá đạt +1.0R  → lệnh chạy trailing cách giá 0.5R (bước tối thiểu 1 pip)
   ├─ TP ẢO: lãi ≥ 2 giá (2$) → bật TP ảo cách đỉnh lãi 1 giá, kéo theo giá;
   │         giá lùi về TP ảo → đóng TẤT CẢ lệnh còn lại của rổ (mục 4.1)
   ├─ SHOT : sau 60 phút vẫn chưa chạm TP1 → đóng cả rổ
   ├─ SWING: sau 5 ngày chưa từng đạt +0.5R → đóng; tối thứ Sáu (20:00 GMT) đóng rổ chưa bảo vệ
   └─ Rổ hết lệnh → tổng kết lãi/lỗ; rổ thua thì chặn vùng giá (SHOT) hoặc chặn chiều (SNIPER)
```

Số lệnh nhỏ hơn 5 thì chia lại như sau:
- 4 lệnh: 2 / 1 / 1;
- 3 lệnh: 1 / 1 / 1;
- 2 lệnh: TP1 + TP3;
- 1 lệnh: TP2.

- **Tài khoản Hedging**: mỗi lệnh có TP riêng nằm sẵn trên máy chủ sàn, nên mất mạng thì TP/SL vẫn chạy.
- **Tài khoản Netting** (chỉ giữ được 1 vị thế mỗi mã): EA mở **1 lệnh gộp** với TP = 3.2R. Khi chạm 0.6R thì **chốt một phần** (phần của TP1), khi chạm 1.0R chốt phần TP2, phần còn lại hòa vốn rồi trailing như trên. Trên Netting chỉ chạy **1 rổ mỗi lúc**.

### 4.1 TP ảo bám giá (ẩn với sàn)

TP ảo là mức chốt lời **EA tự theo dõi**, không đặt lên máy chủ sàn. Vì vậy sàn không nhìn thấy, và TP ảo không bị spread giãn quét trước.

```
Lãi (tính theo giá trung bình của rổ, đã trừ spread) đạt ≥ 2 giá
   → BẬT TP ảo. Mức chốt = đỉnh lãi − 1 giá, nhưng không bao giờ thấp hơn hòa vốn + phí
   → đồng thời dời SL thật trên sàn về hòa vốn + phí (lưới an toàn khi mất mạng / tắt máy)
Giá tiếp tục chạy lên → TP ảo kéo lên theo (luôn cách đỉnh lãi 1 giá, chỉ tăng, không giảm)
Giá lùi về chạm TP ảo  → ĐÓNG TẤT CẢ lệnh còn lại của rổ
```

Ví dụ: SELL vàng vào ở 4 000.0.
- Giá xuống 3 998.0 (lãi 2 giá) → TP ảo bật ở 3 999.0 (khóa +1 giá).
- Giá xuống 3 995.5 (lãi 4.5) → TP ảo kéo về 3 996.5 (khóa +3.5).
- Giá hồi lên 3 996.5 → đóng cả rổ với khoảng +3.5 giá mỗi lệnh.

| Tham số | Mặc định | Ý nghĩa |
|---|---|---|
| `InpVTPOn` | true | Bật/tắt TP ảo |
| `InpVTPStartPrice` | 2.0 | Lãi bao nhiêu **giá** thì bật TP ảo. Vàng: 1 giá = 1$ = 10 pip. Mã khác (trừ BTC): 1 giá = 10 pip |
| `InpVTPTrailPrice` | 1.0 | TP ảo cách đỉnh lãi bao nhiêu giá |
| `InpVTPStartBTC` / `InpVTPTrailBTC` | 200 / 100 | Riêng BTC |
| `InpVTPMoveRealSL` | true | Khi TP ảo bật thì dời SL thật về hòa vốn + phí |
| `InpVTPLetRun` | false | `true` = gỡ TP thật trên sàn khi TP ảo bật, để TP ảo tự gồng lãi thay cho TP1/TP2/TP3 cố định |

Lưu ý khi chỉnh:
- Với SHOT (SL 3–6$), mức 2 giá nằm **trước** TP1 (0.6R = 1.8–3.6$). Như vậy rổ nào đã lãi 2$ rồi quay đầu sẽ được chốt khoảng +1$, thay vì quay về dính SL. Đổi lại, rổ thường bị chốt sớm hơn TP2/TP3 vì vàng M5 hồi 1$ rất thường xuyên.
- Muốn **gồng xa hơn**: tăng `InpVTPTrailPrice` lên 1.5–2.0, hoặc bật `InpVTPLetRun`.
- Muốn **giữ đúng chiến lược gốc** (chỉ TP1/TP2/TP3): đặt `InpVTPOn = false`.
- Trạng thái TP ảo được lưu bằng Global Variables, nên khởi động lại MT5 vẫn giữ. Khi MT5 tắt, chỉ còn SL thật (đã dời về hòa vốn) bảo vệ lệnh.

---

## 5. Bảo vệ tài khoản

- **Lỗ ngày 5% equity**: đóng hết lệnh của EA, nghỉ đến ngày mới (theo giờ máy chủ). Trạng thái được lưu, khởi động lại MT5 vẫn nghỉ.
- **Lỗ tổng** (tắt mặc định): tính theo số dư ban đầu. EA tự ghi nhận số dư lần chạy đầu, hoặc lấy từ `InpInitialBalance`. Chạm ngưỡng thì đóng hết và **dừng hẳn**.
- **Mục tiêu lãi ngày** (tắt mặc định): chạm thì đóng hết, nghỉ đến mai.
- **Prop Firm** (nút trên panel hoặc `InpPropFirmMode`): rủi ro tối đa 1% (SWING 0.5%), lỗ ngày 4%, lỗ tổng 8%, tự bật lọc tin.
- Nút **ĐÓNG HẾT** phải bấm 2 lần trong 4 giây để xác nhận.

### 5.1 Chống dính SL liên tục (bản cập nhật)

Kiểm tra lại logic cũ, đây là các nguyên nhân chính làm bot dính SL nhiều:

| # | Nguyên nhân | Đã sửa |
|---|---|---|
| 1 | SHOT: SL cấu trúc thường > 6$ nhưng bị **ép cứng về 6$**, nên SL nằm giữa nhịp hồi và bị quét. SL tối thiểu 3$ lại nhỏ hơn 1 ATR M5 (~5$), nằm trong vùng nhiễu | SL ≥ max(3$, 0.8 ATR). SL cấu trúc vượt 6$ quá 30% thì **bỏ lệnh** thay vì ép (`InpShotSLMinATR`, `InpShotMaxClampPct`) |
| 2 | SHOT: điều kiện nhịp hồi lỏng. Nến vừa đóng là nến giảm mạnh vẫn được coi là "hồi", nên vào lệnh đuổi giá | Nến vừa đóng phải là nến hồi, hoặc chỉ là nến nhỏ |
| 3 | SHOT: M15 chỉ cần "không ngược chiều" H1, nên M15 đi ngang vẫn vào | M15 phải **cùng chiều** H1 (`InpShotNeedM15`) |
| 4 | SNIPER bật mặc định. Đây là chiến lược ít bằng chứng nhất, vì panel live trong ảnh cũng **đang TẮT** SNIPER | `InpSniperOn = false` |
| 5 | Nhiều chiến lược cùng vào một chiều, rủi ro dồn lên 5–7% | Trần **tổng rủi ro mở 4%** (`InpMaxTotalOpenRiskPct`) |
| 6 | Ngày xấu (thị trường đi ngang hoặc đảo chiều liên tục) bot vẫn vào lệnh đến khi chạm lỗ ngày 5% | Thua **3 rổ/ngày** thì nghỉ, mỗi chiến lược thua **2 rổ/ngày** thì chiến lược đó nghỉ (`InpMaxLossBasketsDay`, `InpMaxLossPerStratDay`). Bộ đếm được lưu, khởi động lại vẫn giữ |
| 7 | Vào lệnh lúc giá giật mạnh (tin, mở phiên), spread và trượt giá lớn | Bỏ qua khi ATR M5 > **2 lần** trung bình (`InpMaxATRRatio`) |
| 8 | Lệnh đã lãi +2$ vẫn có thể quay về dính SL đủ, vì hòa vốn chỉ bật ở +0.6R (3.6$ với SL 6$) | **TP ảo** (mục 4.1): lãi 2 giá thì khóa lãi và dời SL thật về hòa vốn |

> Các thay đổi này **giảm số lệnh** (bỏ bớt tín hiệu xấu) để đổi lấy tỉ lệ thắng cao hơn. Chưa có backtest xác nhận, vì trong môi trường làm việc không có MT5 và dữ liệu vàng. Hãy chạy Strategy Tester so sánh bản cũ (đặt các tham số mới về `0`/`false`) với bản mới trên cùng giai đoạn.

---

## 6. Cài đặt và biên dịch ra file `.ex5`

1. MT5 → **File → Open Data Folder**:
   - chép `XauShotBasket.ex5` (bản đã biên dịch sẵn) hoặc `XauShotBasket.mq5` vào `MQL5\Experts\`;
   - chép các file `.set` vào `MQL5\Presets\`.
2. **Dùng bản biên dịch sẵn** [`MQL5/Experts/XauShotBasket.ex5`](../MQL5/Experts/XauShotBasket.ex5): biên dịch ngày 15/12/2026 bằng MetaEditor 64-bit chính hãng (tải từ MetaQuotes), kết quả **0 errors, 0 warnings**. Chép vào rồi bấm **Refresh** trong cửa sổ Navigator, hoặc khởi động lại MT5.
   **Hoặc tự biên dịch:** mở **MetaEditor** (F4), mở `XauShotBasket.mq5`, nhấn **F7 (Compile)**. File `XauShotBasket.ex5` sẽ xuất hiện cùng thư mục. Mỗi lần sửa file `.mq5` phải biên dịch lại.
3. Kéo EA vào chart **XAUUSD** (hậu tố nào cũng được: `m`, `z`, `.ecn`, `c`, `.pro`…). Khung thời gian nào cũng được.
4. Tab **Common**: tick **Allow Algo Trading**. Tab **Inputs**: bấm **Load** để nạp preset phù hợp tài khoản.
5. Bật nút **Algo Trading** trên thanh công cụ MT5.
6. Lọc tin dùng lịch kinh tế có sẵn trong MT5 (Tools → Options → Server: đảm bảo bật tin tức).

---

## 7. Chạy mọi sàn, mọi loại tài khoản

| Vấn đề | EA xử lý thế nào |
|---|---|
| Khóa tài khoản / sàn / ngày hết hạn | **Không có**. Chạy mọi sàn, mọi tài khoản |
| Hậu tố hoặc tiền tố symbol (`XAUUSDm`, `xauusdz`, `GOLD.pro`…) | Tự nhận ra vàng/BTC, tự tìm XAGUSD, DXY và các cặp FX cùng hậu tố |
| Giá 2 hoặc 3 số lẻ | 1 pip vàng luôn = **0.1$** (đúng như video: "30 pip = 3$") |
| **Tài khoản USD** | Tính lot bằng `OrderCalcProfit` theo đồng tiền tài khoản |
| **Tài khoản CENT** (USC) | Tự động: số dư và lãi lỗ đều tính bằng cent, nên % rủi ro vẫn đúng |
| Tài khoản EUR, GBP, JPY… | Tự quy đổi qua `OrderCalcProfit` |
| **Tài khoản ECN / Raw / Zero** (có phí) | Phí tự tính từ lịch sử 90 ngày (`−1`), hoặc điền tay. Phí được cộng vào mức hòa vốn và bộ lọc chi phí |
| Sàn ECN từ chối SL/TP khi mở lệnh | Tự thử lại không kèm SL/TP rồi đặt sau (hoặc bật `InpStopsAfterOpen`) |
| Kiểu khớp lệnh FOK / IOC / RETURN | Tự thử và ghi nhớ kiểu sàn chấp nhận |
| Stops Level / Freeze Level | Tự nới SL/TP, không sửa lệnh khi đang trong vùng đóng băng |
| Lot min/max/step | Làm tròn xuống theo bước lot; rủi ro không đủ thì mở lot tối thiểu (tùy chọn) |
| Hedging hoặc Netting | Đều chạy (xem mục 4) |
| Giờ máy chủ GMT+0, +2, +3… | Live: **tự tính** độ lệch GMT và DST của Mỹ và Anh. Tester: chỉnh `InpTesterGMTOffset` |
| Khởi động lại MT5 hoặc VPS | Rổ lệnh, giai đoạn hòa vốn, trạng thái nút và trạng thái dừng ngày đều lưu bằng Global Variables |
| Lỗi tạm thời của sàn | Tạm nghỉ 1–60 giây tùy loại lỗi, không gửi lệnh dồn dập |

**Gợi ý preset:**
- `1_Video_ECN`: đúng bảng trong video, spread tối đa 5 pip. Hợp với tài khoản Raw/Zero/ECN.
- `2_Standard_USD`: tài khoản Standard, không phí, spread tối đa 8 pip. Lưu ý: spread vàng > 0.72$ sẽ bị **bộ lọc chi phí** chặn SHOT. Đây là chủ đích của bot gốc vì spread lớn ăn mất lợi thế.
- `3_Cent`: tài khoản Cent, giống Standard.
- `4_PropFirm`: quỹ cấp vốn. Chặt hơn: tối đa 2 rổ thua/ngày, tổng rủi ro mở 2%.

Muốn chạy **nhiều chart / nhiều symbol** thì đặt **Magic khác nhau** cho mỗi chart.

---

## 8. Danh sách tham số bổ sung (ngoài bảng trong video)

| Tham số | Mặc định | Ý nghĩa |
|---|---|---|
| `InpInitialBalance` | 0 | Số dư ban đầu dùng cho lỗ tổng (0 = tự ghi nhận) |
| `InpMaxLossBasketsDay` | 3 | Thua N rổ trong ngày (cộng mọi chiến lược) thì ngừng vào lệnh mới đến mai. 0 = tắt |
| `InpMaxLossPerStratDay` | 2 | Mỗi chiến lược thua N rổ trong ngày thì chiến lược đó nghỉ đến mai. 0 = tắt |
| `InpMaxTotalOpenRiskPct` | 4.0 | Trần tổng rủi ro mở của tất cả rổ (% số dư). 0 = tắt |
| `InpMaxATRRatio` | 2.0 | Bỏ qua lệnh mới khi ATR M5 > x lần trung bình. 0 = tắt |
| `InpShotMaxClampPct` | 30 | SL cấu trúc vượt SL tối đa ≤ X% thì ép về tối đa, vượt hơn thì bỏ lệnh. 999 = luôn ép như bản cũ |
| `InpShotSLMinATR` | 0.8 | SL SHOT tối thiểu = x × ATR M5. 0 = tắt |
| `InpShotNeedM15` | true | SHOT: M15 phải cùng chiều H1 |
| `InpVTPOn` … `InpVTPLetRun` | xem mục 4.1 | TP ảo bám giá |
| `InpMaxSpreadPipsBTC` | 50 | Spread tối đa với BTC (1 pip = 1$) |
| `InpCostMaxPct` | 20 | Ngưỡng của bộ lọc chi phí (% khoảng TP1) |
| `InpAsiaStartGMT` / `InpAsiaEndGMT` | 0 / 7 | Khung phiên Á |
| `InpNYOpenHourNY` / `InpNYOpenMinuteNY` | 8 / 0 | Giờ mở cửa NY theo giờ New York (tự tính DST) |
| `InpTesterGMTOffset` / `InpTesterUSDST` | 2 / true | Giờ máy chủ khi backtest (Exness: 0 / false) |
| `InpResetPanelState` | false | Bỏ trạng thái nút đã lưu, dùng lại tham số |
| `InpProMinScore` / `InpSwingMinScore` | 55 / 50 | Điểm hợp lưu tối thiểu |
| `InpADRBrakePct` / `InpADRDays` | 100 / 10 | Ngưỡng phanh ADR / số ngày tính ADR |
| `InpUseIntermarket`, `InpDXYSymbol`, `InpSMTSymbol`, `InpDXYNeutralPct` | true, "", "", 0.05 | Dữ liệu liên thị trường |
| `InpNewsFilter`, `InpNewsBeforeMin`, `InpNewsAfterMin` | false, 30, 30 | Lọc tin USD mạnh (chỉ khi chạy live) |
| `InpTP1R` / `InpTP2R` / `InpTP3R` | 0.6 / 1.0 / 3.2 | Hệ số TP (khớp lịch sử lệnh) |
| `InpBEAfterTP1`, `InpBEMinLockPips` | true, 1 | Hòa vốn sau TP1, khóa lãi tối thiểu |
| `InpTrailAfterTP2`, `InpTrailR`, `InpTrailStepPips` | true, 0.5, 1 | Trailing lệnh chạy |
| `InpTrendFast` / `InpTrendSlow` | 21 / 50 | EMA xác định xu hướng M15/H1/H4 |
| `InpSniperSweepLookback`, `InpSniperDispATR`, `InpSniperSLMinATR`, `InpSniperSLMaxATR` | 6, 0.8, 0.8, 4.0 | Chi tiết SNIPER |
| `InpShotChasePips`, `InpShotSLMinPips`, `InpShotSLMaxPips`, `InpShotArmBars` | 5, 30, 60, 3 | Chi tiết SHOT |
| `InpFridayCloseHourGMT`, `InpSwingSLMinPips`, `InpSwingSLMaxPips`, `InpSwingTouchATR`, `InpLevelCooldownHours` | 20, 50, 150, 0.3, 6 | Chi tiết SWING |
| `InpMagic` | 20261118 | Magic number |
| `InpSlippagePips` | 3 | Trượt giá tối đa |
| `InpStopsAfterOpen` | false | Đặt SL/TP sau khi khớp (một số sàn ECN) |
| `InpGoldOnly` | true | SHOT/SWING chỉ chạy trên vàng |

---

## 9. Backtest đúng cách

1. Strategy Tester:
   - Modelling: **"Every tick based on real ticks"**;
   - Symbol: XAUUSD của sàn bạn dùng;
   - khung chart nào cũng được.
2. Đặt `InpTesterGMTOffset` đúng giờ máy chủ của sàn:
   - đa số sàn dùng GMT+2/+3 theo DST Mỹ → `2` + `true`;
   - Exness dùng GMT+0 → `0` + `false`.
3. Điền **`InpCommissionPerLot`** bằng phí thật của sàn. Tester không có lịch sử để tự tính phí.
4. Dữ liệu DXY và SMT cần lịch sử của XAGUSD và các cặp FX. Tester sẽ tự tải; nếu thiếu, EA vẫn chạy với điểm trung tính.
5. Lọc tin chỉ hoạt động khi chạy live (tester không có lịch kinh tế).
6. File CSV mỗi lệnh nằm ở `MQL5\Files\XauShotBasket_<login>_<symbol>.csv`.

---

## 10. ⚠️ Cảnh báo rủi ro

1. **Phần vào lệnh là tái dựng**, không phải mã gốc. Kết quả sẽ khác bot gốc. Bắt buộc backtest và chạy **demo ít nhất 2–4 tuần** trước khi dùng tiền thật.
2. Ảnh chụp chỉ cho thấy **một ngày lãi**. Lịch sử 23/10 và tháng hiện tại (−28.06) cho thấy bot gốc cũng có ngày lỗ.
3. Rủi ro 2% mỗi rổ, cộng thêm các rổ SWING (tới 3%) và nhiều chiến lược chạy song song. Bản cập nhật giới hạn **tổng rủi ro mở ở 4%** (`InpMaxTotalOpenRiskPct`). Hãy giảm `InpRiskPercent` nếu chưa quen.
4. Spread và phí quyết định lợi thế của chiến lược. Tài khoản spread cao sẽ bị bộ lọc chặn phần lớn tín hiệu SHOT.
5. **Không có EA nào đảm bảo lợi nhuận.** Chỉ dùng số vốn bạn chấp nhận mất.
