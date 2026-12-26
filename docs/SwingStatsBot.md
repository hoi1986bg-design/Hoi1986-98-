# SWING STATS BOT (v1.00) – bot MT5 đã tích hợp sẵn chỉ báo Swing Statistics

File chạy: [`SwingStatsBot.ex5`](../MQL5/Experts/SwingStatsBot.ex5) · Mã nguồn: [`SwingStatsBot.mq5`](../MQL5/Experts/SwingStatsBot.mq5)

Bot tự tính toàn bộ chỉ báo Swing Statistics Full Suite ngay bên trong, trên cả **M15, M30 và H1**. Chỉ cần **một file `.ex5`**: không cần file chỉ báo, không cần bật "Allow DLL imports".

> **Đọc trước khi chạy tiền thật**
> - Bot **thua nhiều lệnh hơn thắng** (thắng khoảng 35%). Tiền lãi đến từ số ít lệnh bám được sóng dài.
> - Trên tick thật bot có lãi nhưng **lãi mỏng**, từng có lúc sụt khoảng 15% vốn (mục 5). Kết quả cũ không bảo đảm tương lai.
> - Hãy chạy demo vài tuần trước.

![Bot trên chart](SwingStatsBot.png)

*Ảnh chụp trong MT5 khi phát lại tick thật ngày 16/12/2026, tài khoản giả lập.*

---

## 1. Cài đặt

1. **Gỡ bot cũ (MMIndicatorBot) khỏi chart trước.** Lệnh bot cũ đang giữ sẽ không được bot mới quản lý: đóng lệnh đó, hoặc để bot cũ chạy đến khi đóng xong.
2. MT5 → **File → Open Data Folder** → chép `SwingStatsBot.ex5` vào `MQL5\Experts`.
3. Trong Navigator bấm chuột phải **Expert Advisors → Refresh**.
4. Mở **một** chart vàng, khung nào cũng được, kéo bot vào. Tick **Allow Algo Trading** → OK.
5. Bật nút **Algo Trading** trên thanh công cụ (màu xanh).

Dòng **Trạng thái** trên bảng ghi **SẴN SÀNG, CHỜ SÓNG MỚI** màu xanh là xong.

- Chỉ gắn **một chart cho mỗi symbol**: một bot đã chạy đủ 3 khung.
- Đổi khung chart chỉ đổi hình vẽ của chỉ báo, không ảnh hưởng việc vào lệnh.
- Bot canh SL ảo nên MT5 phải chạy liên tục. Nên dùng VPS.
- **Chỉ dùng cho vàng.** Thử cùng luật trên 11 cặp tiền: trung bình hòa vốn, EURUSD và AUDUSD lỗ.

---

## 2. Vốn cần có

SL đặt tại chân sóng nên khá xa. Với vàng cuối năm 2026, một lần SL của lot 0,01 mất khoảng **21 USD (M15), 29 USD (M30), 43 USD (H1)**. Bot bỏ lệnh nếu một lần SL vượt **2% vốn**.

| Tài khoản | Vốn | Kết quả |
|---|---|---|
| USD | từ 5.000 USD | Nên dùng. Chạy đủ 3 khung |
| USD | 1.000 – 2.000 USD | Bỏ bớt lệnh, rủi ro mỗi lệnh lớn hơn. Khi thử 1.000 USD, vốn từng sụt 30–40% |
| USD | dưới 500 USD | Gần như không vào lệnh. Hãy dùng CENT |
| CENT (lot nhỏ hơn 100 lần) | từ 50 USD = 5.000 cent | Tương đương tài khoản USD 5.000 |

Một số sàn vẫn dùng lot lớn cho tài khoản CENT; bot tự tính theo thông số của sàn. Nếu cột **LỆNH** ghi **VỐN NHỎ** thì khung đó đang thiếu vốn.

---

## 3. Bot vào lệnh thế nào

Chỉ báo Swing Statistics **không có mũi tên mua bán**. Nó vẽ các con sóng bằng ZigZag và thống kê cỡ sóng. Vì vậy bot lấy tín hiệu từ chính lúc chỉ báo **xác nhận sóng mới**:

- Giá quay đầu đủ **2 × ATR(14)** khi nến đóng cửa → chỉ báo đổi sang sóng mới → bot xét vào lệnh.
- **Sóng TĂNG mới → BUY. Sóng GIẢM mới → SELL.**

Bot chỉ vào khi đủ cả ba điều kiện (lọc **CHẶT**, mặc định):

| Điều kiện | Lấy từ chỉ báo |
|---|---|
| Có sóng mới vừa xác nhận ở M15, M30 hoặc H1 | Đoạn ZigZag mới |
| Sóng hiện tại của **cả M15, M30 và H1 cùng chiều** | Ô SÓNG HIỆN TẠI của 3 khung |
| Sóng hồi vừa xong **không dài hơn số nến trung vị** | Ô SỐ NẾN TV |

Thêm: spread ≤ 0,8 giá và ≤ 10% khoảng SL, còn trong 5 phút đầu nến mới, giá chưa chạy xa quá 0,3 ATR. Mỗi khung tối đa 1 lệnh, không ôm hai chiều cùng lúc. Tài khoản Netting chỉ giữ 1 lệnh.

Trung bình khoảng **2–3 lệnh mỗi ngày**. Có ngày không có lệnh nào.

**Nút LỌC trên bảng:** CHẶT (mặc định) → 3 KHUNG (bỏ điều kiện sóng hồi) → MỌI SÓNG. Chế độ **MỌI SÓNG lỗ nặng khi thử**, không nên dùng.

---

## 4. Bot thoát lệnh thế nào

Với vàng, 1 giá = 1$.

| Việc | Chi tiết |
|---|---|
| **SL ảo** | Đúng chân sóng (đỉnh/đáy ZigZag vừa xác nhận). Sàn không thấy mức này |
| **SL cứu hộ** | SL thật trên sàn, xa gấp 1,5 lần SL ảo, phòng khi mất mạng |
| **TP1 = P90 của chỉ báo** | Chốt 50% lot, dời SL ảo về hòa vốn. Lot 0,01 không chia được thì chỉ dời SL |
| **Phần còn lại** | Giữ đến khi có sóng ngược chiều hợp lệ |
| **Tối thứ Sáu 20:00 GMT** | Đóng hết |
| **Bảo vệ vốn** | Rủi ro 0,25% vốn mỗi lệnh. Lỗ 5% trong ngày hoặc thua 4 lệnh trong ngày thì nghỉ đến mai |

**Nút GIỮ LÃI trên bảng** có 3 kiểu:

| Kiểu | Cách làm | Kết quả thử trên tick thật (2023–2024 / 2025–2026) |
|---|---|---|
| **BÁM SÓNG** (mặc định) | Như bảng trên | **+34% / +37%**, thắng 35%, sụt 14–15% |
| **BÁM RỘNG** | Từ +2,5 giá, kéo SL ảo cách đỉnh lãi 5 ATR | +19% / +29%, thắng 35%, sụt 15% |
| **KHÓA SỚM** | Từ +2,5 giá khóa lãi ngay, bám cách đỉnh 1,5 ATR | **−7% / −7%**, thắng 68% / 77%, sụt 12% |

KHÓA SỚM là kiểu bạn yêu cầu trước đây. Nó **thắng nhiều lệnh hơn** nhưng cắt mất các sóng dài, nên không được chọn làm mặc định.

---

## 5. Kết quả kiểm tra

**Chỉ báo trong bot so với chỉ báo gốc:** đặt hai bên cạnh nhau trên cùng một chart, cho giá chạy từng bước (kéo dài sóng, hồi, đảo chiều, nến mới) rồi so vị trí và giá từng đoạn sóng, sóng hiện tại, P50/P75/P90. **650 lần so, 6.616 đoạn sóng, 0 lần lệch** (vàng M15, M30, H1 và USDJPY M15, H1, với 3 bộ tham số khác nhau). Các số trên bảng thống kê cũng trùng từng số.

**Chạy mã bot trên tick thật:** XAUUSD Dukascopy, 260 triệu tick, spread thật, rủi ro 0,25%, vốn đầu mỗi giai đoạn 10.000 USD.

| Giai đoạn | Số lệnh | Tỷ lệ thắng | Hệ số lợi nhuận | Vốn cuối | Sụt giảm lớn nhất |
|---|---|---|---|---|---|
| 03/2023 – 12/2024 | 1.254 | 35% | 1,21 | 13.428 | 13,7% |
| 03/2025 – 12/2026 | 1.246 | 34% | 1,19 | 13.748 | 14,6% |

| Theo năm | Lãi (USD) | | Theo khung | Lãi (R) 2023–24 | Lãi (R) 2025–26 |
|---|---|---|---|---|---|
| 2023 (10 tháng) | +1.375 | | M15 | +70 | +85 |
| 2024 | +2.053 | | M30 | +34 | +22 |
| 2025 (10 tháng) | +2.360 | | H1 | +29 | +40 |
| 2026 | +1.388 | | | | |

Vốn 100.000 USD (lot chia được tại TP1) cho kết quả gần giống: +34% và +30%, sụt 15–17%.

1R là số tiền rủi ro ban đầu của một lệnh. Hệ số lợi nhuận trên 1 là có lãi.

- **Chỉ khoảng một nửa số tháng có lãi** (12/22 tháng ở mỗi giai đoạn). Từng có **19 lệnh thua liên tiếp**.
- **Chưa trừ phí qua đêm (swap)**: ước tính mất khoảng 10–20% số lãi trên. Phí hoa hồng 7 USD/lot của tài khoản ECN lấy thêm khoảng 4–10%.
- **Trượt giá**: trượt 0,2 giá mỗi lệnh và trễ 0,3 giây làm lãi giảm khoảng 15–40%. Nên chọn sàn spread thấp.
- Thử thêm bằng nến M15 các năm 2012–2022: chỉ gần hòa vốn (có năm lãi, có năm lỗ).
- Luật được chọn sau khi thử nhiều phương án trên chính các dữ liệu này, nên kết quả thật có thể kém hơn.

**Các tình huống đã chạy, 0 lỗi quản lý lệnh:** USD, CENT, ECN/Netting có phí, sàn từ chối 2/3 số lần gửi lệnh, sàn không cho đặt SL khi mở, lot tối thiểu 0,1, vốn 200 và 1.000 USD, tắt/mở lại bot giữa chừng, từng nút trên bảng. Lệnh tay của bạn không bị đụng tới.

**Chưa kiểm tra được:** chưa đặt lệnh trên tài khoản sàn thật và chưa chạy bằng Strategy Tester (cần đăng nhập tài khoản sàn). Phần khớp lệnh ở trên dùng sàn giả lập.

---

## 6. Bot chưa vào lệnh? Xem bảng bên phải

Mỗi sóng mới bị bỏ đều ghi lý do trong khung nhật ký, ví dụ `16:45 M15 sóng TĂNG: bỏ, sóng H1 đang GIẢM`.

| Dòng Trạng thái | Việc cần làm |
|---|---|
| SẴN SÀNG, CHỜ SÓNG MỚI | Không cần làm gì, chưa có sóng hợp lệ |
| CHƯA BẬT NÚT ALGO TRADING | Bấm nút Algo Trading trên thanh công cụ |
| BẬT 'ALLOW ALGO TRADING' CHO BOT (F7) | Bấm F7 trên chart, tab Common, tick ô đó |
| THỊ TRƯỜNG ĐÓNG CỬA | Cuối tuần hoặc ngày lễ, chờ mở cửa |
| TÀI KHOẢN CHỈ XEM / SÀN CẤM EA | Đăng nhập bằng mật khẩu giao dịch, hoặc hỏi sàn |
| ĐANG TẢI DỮ LIỆU | Chờ tối đa khoảng một phút |
| ĐỦ LỖ HÔM NAY | Bot nghỉ đến ngày mai |

---

## 7. Tham số hay dùng

| Tham số | Mặc định | Ý nghĩa |
|---|---|---|
| `InpM15`, `InpM30`, `InpH1` | true | Bật/tắt từng khung (có nút trên bảng) |
| `InpAllowBuy`, `InpAllowSell` | true | Cho phép BUY / SELL (có nút trên bảng) |
| `InpFilter` | CHẶT | Bộ lọc sóng (có nút trên bảng) |
| `InpLockMode` | BÁM SÓNG | Kiểu giữ lãi (có nút trên bảng) |
| `InpTP1Level`, `InpTP1ClosePct` | P90; 50 | Mục tiêu TP1 và phần chốt. Đặt 0% = không chốt bớt, chỉ dời SL về hòa vốn: khi mô phỏng cách này lãi hơn |
| `InpTP2Level` | Không dùng | Chọn P50/P75/P90 nếu muốn chốt hết tại mục tiêu của chỉ báo |
| `InpRiskPct`, `InpFixedLot` | 0,25; 0,01 | Rủi ro % vốn mỗi lệnh. Đặt 0 để dùng lot cố định |
| `InpMaxMinLotRiskPct` | 2 | Bỏ lệnh nếu 1 SL với lot tối thiểu vượt % vốn này |
| `InpMaxSpread`, `InpMaxSpreadSL` | 0,8; 10 | Spread tối đa (giá; % khoảng SL) |
| `InpZigAtr`, `InpSwings`, `InpAtrPeriod`, `InpMaxBarsCalc` | 2; 300; 14; 3000 | Tham số chỉ báo, giống bản gốc |
| `InpMaxLossTradesDay`, `InpMaxDailyLossPct` | 4; 5 | Giới hạn lỗ trong ngày |
