# MM BOT 4 KHUNG (v2.00) – bot MT5 đã tích hợp sẵn chỉ báo MarketMaker Full Suite

File chạy: [`MMIndicatorBot.ex5`](../MQL5/Experts/MMIndicatorBot.ex5) · Mã nguồn: [`MMIndicatorBot.mq5`](../MQL5/Experts/MMIndicatorBot.mq5), [`MMB_EMA.mq5`](../MQL5/Indicators/MMB_EMA.mq5)

Bot tự tính mũi tên, điểm, SL và TP của chỉ báo ngay bên trong, trên cả **M5, M15, M30 và H1**. Chỉ cần **một file `.ex5`**: không cần file chỉ báo, không cần bật "Allow DLL imports".

> **Đọc trước khi chạy tiền thật**
> Trên 22 tháng tick thật, cấu hình mặc định **chỉ hòa vốn** (mục 5). Đây chưa phải bằng chứng bot có lãi. Hãy chạy demo trước.

![Bot trên chart H1](MMIndicatorBot.png)

*Ảnh chụp trong MT5 khi phát lại tick thật ngày 23/12/2026, tài khoản giả lập.*

---

## 1. Cài đặt

1. Nếu chart đang chạy bot bản cũ (1.00): gỡ ra trước.
2. MT5 → **File → Open Data Folder** → chép `MMIndicatorBot.ex5` vào `MQL5\Experts` (chép đè bản cũ).
3. Trong Navigator bấm chuột phải **Expert Advisors → Refresh**.
4. Mở **một** chart vàng, khung nào cũng được, kéo bot vào. Tick **Allow Algo Trading** → OK.
5. Bật nút **Algo Trading** trên thanh công cụ (màu xanh).

Dòng **Trạng thái** trên bảng ghi **SẴN SÀNG, CHỜ TÍN HIỆU** màu xanh là xong.

- Chỉ gắn **một chart cho mỗi symbol**: một bot đã chạy đủ 4 khung.
- Đổi khung chart sẽ đổi hình vẽ của chỉ báo, không ảnh hưởng việc vào lệnh.
- Bot canh SL ảo nên MT5 phải chạy liên tục. Nên dùng VPS.

---

## 2. Bot chưa vào lệnh? Xem bảng bên phải

| Dòng Trạng thái | Việc cần làm |
|---|---|
| SẴN SÀNG, CHỜ TÍN HIỆU | Không cần làm gì, chưa có mũi tên hợp lệ |
| CHƯA BẬT NÚT ALGO TRADING | Bấm nút Algo Trading trên thanh công cụ |
| BẬT 'ALLOW ALGO TRADING' CHO BOT (F7) | Bấm F7 trên chart, tab Common, tick ô đó |
| THỊ TRƯỜNG ĐÓNG CỬA | Cuối tuần hoặc ngày lễ, chờ mở cửa |
| TÀI KHOẢN CHỈ XEM / SÀN CẤM EA | Đăng nhập bằng mật khẩu giao dịch, hoặc hỏi sàn |
| ĐANG TẢI DỮ LIỆU | Chờ tối đa khoảng một phút |
| ĐỦ LỖ HÔM NAY | Bot nghỉ đến ngày mai |

Mỗi mũi tên bị bỏ đều ghi lý do trong khung nhật ký, ví dụ `16:15 M15 BUY 75: bỏ, xu hướng không rõ / ngược chiều`.

Cột **LỆNH** ghi **VỐN NHỎ** nghĩa là một lần SL với lot tối thiểu đã vượt 5% vốn, nên bot bỏ lệnh ở khung đó. Với lot tối thiểu 0,01 trên tài khoản USD và biến động vàng cuối năm 2026, vốn cần khoảng:

| M5 | M15 | M30 | H1 |
|---|---|---|---|
| 130 USD | 240 USD | 360 USD | 530 USD |

Vốn thấp hơn thì dùng tài khoản **CENT**. Muốn chấp nhận rủi ro lớn hơn: tăng `InpMaxMinLotRiskPct`.

---

## 3. Luật vào lệnh

Mỗi khung chạy riêng, tối đa **1 lệnh mỗi khung**. Bot xét ngay khi nến có mũi tên vừa đóng.

**Mũi tên (công thức của chỉ báo, giờ UTC):**
- Phiên Á 00:00–07:00 tạo đỉnh ASIA H và đáy ASIA L.
- **BUY (PFL)**: nến thủng ASIA L hơn 0,1 ATR rồi đóng cửa lại phía trên. **SELL (PFH)**: ngược lại tại ASIA H.
- Chỉ xét từ 07:00 đến 20:00, mỗi chiều tối đa 1 mũi tên một ngày trên mỗi khung.
- Điểm từ 50 đến 100, lấy từ **60 điểm**.

**Xu hướng rõ theo EMA của chỉ báo** (nút **LỌC HƯỚNG** trên bảng):

| Chế độ | Điều kiện |
|---|---|
| **TỰ ĐỘNG** (mặc định) | M15, M30, H1: EMA STACK thuận chiều ít nhất 3/4. M5: EMA200 thuận chiều so với EMA800 |
| **CHẶT** | Cả 4 khung: EMA STACK thuận chiều ít nhất 3/4 |
| **TẮT** | Vào mọi mũi tên. **Lỗ nặng khi thử trên tick thật**, không nên dùng |

EMA STACK là số cặp xếp đúng thứ tự trong dãy EMA 5 > 13 > 50 > 200 > 800.

**Các điều kiện khác:** khung và chiều đó đang BẬT, spread ≤ 0,8 giá, còn trong 5 phút đầu nến mới (M5: 2 phút), giá chưa chạy xa quá 0,3 ATR.

**Hai khung ngược chiều nhau:** khung lớn được ưu tiên, bot không ôm hai chiều cùng lúc. Tài khoản Netting chỉ giữ 1 lệnh.

---

## 4. Luật thoát lệnh

Với vàng, 1 giá = 1$.

| Việc | Chi tiết |
|---|---|
| **SL ảo** | Đáy/đỉnh ngày cộng 0,2 ATR như chỉ báo, nhưng không rộng quá 1,5 ATR. Sàn không thấy mức này |
| **SL cứu hộ** | SL thật trên sàn, xa gấp 1,5 lần SL ảo, phòng khi mất mạng. Tắt bằng `InpEmergencySL`, khi đó mất mạng là lệnh không còn gì bảo vệ |
| **Khóa lãi từ +2,5 giá** | Giữ ngay ít nhất 0,5 giá, rồi mức khóa bám sau đỉnh lãi một khoảng 1,5 ATR của khung (tối thiểu 1,5 giá), chỉ tiến không lùi |
| **TP1 của chỉ báo** | Chốt 50% lot. Lot quá nhỏ để chia thì giữ nguyên |
| **TP2 của chỉ báo** | Chốt hết |
| **Tín hiệu ngược chiều hợp lệ** | Đóng lệnh cũ |
| **Tối thứ Sáu 20:00 GMT** | Đóng hết |

TP lấy từ biên đối diện của phiên Á và mức 2R: cái gần là TP1, cái xa là TP2. Nếu giá đã vượt biên phiên Á thì TP1 = 1R, TP2 = 2R.

Khoảng bám phải rộng mới tới được TP2: khi bám sát 1,5 giá, trong 22 tháng thử nghiệm không lệnh nào chạm TP2. Muốn bám sát như cũ: `InpLockTrailATR = 0`.

**Bảo vệ vốn:** rủi ro 0,5% vốn mỗi lệnh, tổng rủi ro các lệnh mở ≤ 6%, lỗ 5% trong ngày hoặc thua 4 lệnh trong ngày thì nghỉ.

---

## 5. Kết quả kiểm tra

**Chỉ báo bên trong bot so với chỉ báo gốc:** 1.222/1.222 mũi tên trùng khớp (vàng và USDJPY, 4 khung), đúng thời điểm, chiều, điểm và vị trí.

**Chạy mã bot trên tick thật:** XAUUSD Dukascopy, 01/03/2025 – 23/12/2026, vốn 10.000 USD, rủi ro 0,5%, spread thật, không tính phí hoa hồng và trượt giá.

| Lọc hướng | Số lệnh | Tỷ lệ thắng | Hệ số lợi nhuận | Vốn cuối | Sụt giảm lớn nhất |
|---|---|---|---|---|---|
| **TỰ ĐỘNG** | 382 (khoảng 4 lệnh/tuần) | 71% | 1,00 | 9.951 | 11% |
| **CHẶT** | 184 (khoảng 2 lệnh/tuần) | 77% | 1,07 | 10.068 | 8% |

Theo khung ở chế độ TỰ ĐỘNG:

| Khung | Số lệnh | Hệ số lợi nhuận | Tổng (R) |
|---|---|---|---|
| M5 | 205 | 0,99 | −0,9 |
| M15 | 26 | 0,36 | −5,2 |
| M30 | 67 | 0,83 | −2,8 |
| H1 | 84 | 1,77 | +9,4 |

R là số tiền rủi ro ban đầu của một lệnh. Hệ số lợi nhuận trên 1 là có lãi.

- Bỏ lọc hướng hoàn toàn: gần 1.500 lệnh, hệ số lợi nhuận 0,71, lỗ nặng.
- **H1 là khung duy nhất lãi rõ.** Muốn an toàn hơn: tắt M15 và M30 bằng nút trên bảng, hoặc chọn CHẶT.
- Cấu hình được chọn sau khi thử nhiều phương án trên chính dữ liệu này, nên kết quả thật có thể kém hơn.
- Phí hoa hồng của tài khoản ECN sẽ làm kết quả kém hơn bảng trên.

**Các tình huống đã chạy, không có lệnh sai:** USD, CENT, ECN/Netting có phí, sàn từ chối khớp lệnh, lot tối thiểu 0,1, vốn 200 USD, tắt/mở lại giữa chừng, đổi giờ mùa hè, 4 múi giờ server. Lệnh tay của bạn không bị đụng tới.

**Chưa kiểm tra được:** chưa đặt lệnh trên tài khoản sàn thật và chưa chạy bằng Strategy Tester (cần đăng nhập tài khoản sàn). Phần khớp lệnh ở trên dùng sàn giả lập.

---

## 6. Tham số hay dùng

| Tham số | Mặc định | Ý nghĩa |
|---|---|---|
| `InpM5`, `InpM15`, `InpM30`, `InpH1` | true | Bật/tắt từng khung (có nút trên bảng) |
| `InpAllowBuy`, `InpAllowSell` | true | Cho phép BUY / SELL (có nút trên bảng) |
| `InpTrendMode`, `InpStackMin` | TỰ ĐỘNG, 3 | Lọc xu hướng |
| `InpMinScore` | 60 | Điểm mũi tên tối thiểu |
| `InpRiskPct`, `InpFixedLot` | 0,5; 0,01 | Rủi ro % vốn mỗi lệnh. Đặt 0 để dùng lot cố định |
| `InpMaxSpread` | 0,8 | Spread tối đa tính theo giá |
| `InpLockStart`, `InpLockMin` | 2,5; 0,5 | Mức bắt đầu khóa lãi và mức giữ tối thiểu |
| `InpLockTrail`, `InpLockTrailATR` | 1,5; 1,5 | Khoảng bám sau đỉnh lãi (giá; lần ATR) |
| `InpMaxSLATR` | 1,5 | Giới hạn SL ảo. 0 = đúng SL của chỉ báo |
| `InpMaxLossTradesDay`, `InpMaxDailyLossPct` | 4; 5 | Giới hạn lỗ trong ngày |
| `InpServerGMT` | 99 | Giờ server, 99 = tự nhận |
| `InpNewsFilter` | false | Tránh tin mạnh USD |

Trạng thái các nút được nhớ sau khi khởi động lại. Đổi tham số tương ứng trong cửa sổ F7 thì bot theo tham số mới.

---

## 7. Biên dịch lại từ mã nguồn

1. Chép `MMB_EMA.mq5` vào `MQL5\Indicators`, mở bằng MetaEditor, nhấn **F7**.
2. Chép `MMIndicatorBot.mq5` vào `MQL5\Experts`, nhấn **F7**. File `MMB_EMA.ex5` được nhúng vào trong bot.
