# SWING STATS BOT (v1.11) – bot MT5 đã tích hợp sẵn chỉ báo Swing Statistics

File chạy: [`SwingStatsBot.ex5`](../MQL5/Experts/SwingStatsBot.ex5) · Mã nguồn: [`SwingStatsBot.mq5`](../MQL5/Experts/SwingStatsBot.mq5)

Bot tự tính toàn bộ chỉ báo Swing Statistics Full Suite ngay bên trong, trên cả **M15, M30 và H1**. Chỉ cần **một file `.ex5`**: không cần file chỉ báo, không cần bật "Allow DLL imports".

> **Đọc trước khi chạy tiền thật**
> - Mặc định bot chạy đúng luật bạn yêu cầu: **số xanh ở đỉnh → SELL, số đỏ ở đáy → BUY, khóa lãi từ +1,5 giá**. Trên tick thật, luật này thắng 67–83% số lệnh nhưng **vẫn lỗ nặng**: 10.000 USD còn 5.087 USD (2023–2024) và 3.752 USD (2025–2026). Chỉ 1 trong 44 tháng có lãi.
> - Kiểu có lãi tốt nhất khi thử là **VÀO: CHẶT + LÃI: BÁM SÓNG** (+34% mỗi giai đoạn). Bấm 2 nút trên bảng để chuyển, xem mục 5.
> - SL chỉ là ảo, sàn không nhìn thấy. Nếu MT5 tắt hoặc mất mạng thì **lệnh không có SL nào bảo vệ**. Nên dùng VPS.
> - Hãy chạy demo trước.

![Bot trên chart](SwingStatsBot.png)

*Ảnh chụp trong MT5 khi phát lại tick thật tháng 12/2026, tài khoản giả lập.*

---

## 1. Cài đặt

1. MT5 → **File → Open Data Folder** → chép `SwingStatsBot.ex5` vào `MQL5\Experts` (chép đè bản cũ).
2. Trong Navigator bấm chuột phải **Expert Advisors → Refresh**.
3. **Gỡ bot cũ khỏi chart**, rồi kéo bot mới vào **một** chart vàng, khung nào cũng được. Tick **Allow Algo Trading** → OK.
4. Trong tab **Inputs** bấm **Reset** để lấy tham số mới.
5. Bật nút **Algo Trading** trên thanh công cụ (màu xanh).

Dòng **Trạng thái** trên bảng ghi **SẴN SÀNG, CHỜ SỐ MỚI** màu xanh là xong.

- Lệnh v1.00 đang giữ được bot mới nhận lại, và SL thật của bản cũ được gỡ khỏi sàn. SL bạn tự đặt tay thì bot không đụng tới.
- Chỉ gắn **một chart cho mỗi symbol**: một bot đã chạy đủ 3 khung.
- Đổi khung chart chỉ đổi hình vẽ của chỉ báo, không ảnh hưởng việc vào lệnh.
- **Chỉ dùng cho vàng.**

---

## 2. Vốn cần có

SL ảo đặt tại đỉnh/đáy của con số nên khá xa. Với vàng cuối năm 2026, một lần SL của lot 0,01 mất khoảng **21 USD (M15), 29 USD (M30), 43 USD (H1)**. Bot bỏ lệnh nếu một lần SL vượt **2% vốn**.

| Tài khoản | Vốn | Kết quả |
|---|---|---|
| USD | từ 5.000 USD | Chạy đủ 3 khung |
| USD | 1.000 – 2.000 USD | Bỏ bớt lệnh, rủi ro mỗi lệnh lớn hơn. Khi thử 1.000 USD, vốn từng sụt 30–40% |
| USD | dưới 500 USD | Gần như không vào lệnh. Hãy dùng CENT |
| CENT (lot nhỏ hơn 100 lần) | từ 50 USD = 5.000 cent | Tương đương tài khoản USD 5.000 |

Một số sàn vẫn dùng lot lớn cho tài khoản CENT; bot tự tính theo thông số của sàn. Nếu cột **LỆNH** ghi **VỐN NHỎ** thì khung đó đang thiếu vốn.

---

## 3. Bot vào lệnh thế nào

| Chỉ báo hiện | Bot làm |
|---|---|
| Số màu **xanh** ở **đỉnh** (ví dụ 383p) | **SELL** |
| Số màu **đỏ** ở **đáy** (ví dụ 154p) | **BUY** |

Mỗi khung M15, M30, H1 đi theo số của riêng khung đó, mỗi khung tối đa 1 lệnh. Trung bình **11–15 lệnh mỗi ngày**. Hai khung có thể giữ hai chiều khác nhau. Tài khoản Netting chỉ giữ được 1 lệnh.

**Vì sao bot không bán đúng tại đỉnh?** Con số chỉ hiện sau khi giá đã quay đầu đủ **2 × ATR** và nến đã đóng. Trước lúc đó số có màu vàng và còn thay đổi. Khi số xanh hiện ra, giá đã rời đỉnh trung bình **17 giá (M15), 24 giá (M30), 35 giá (H1)** (đo trong 2025–2026). Nhìn lại chart thì con số nằm ngay đỉnh, nhưng lúc giá ở đỉnh thì chưa có số. Chữ **SELL / BUY** trên chart đánh dấu đúng cây nến mà con số hiện ra.

Bot bỏ lệnh khi: spread > 0,8 giá hoặc > 10% khoảng SL, đã quá 5 phút đầu nến mới, giá đã chạy xa quá 0,3 ATR, hoặc chạm giới hạn lỗ trong ngày. Lý do luôn được ghi trên bảng.

**Nút VÀO trên bảng** có 3 kiểu: **MỌI ĐỈNH ĐÁY** (mặc định) → **CHẶT** (cả 3 khung cùng chiều và sóng hồi ngắn, khoảng 2–3 lệnh mỗi ngày) → **3 KHUNG** (chỉ cần 3 khung cùng chiều).

---

## 4. Bot thoát lệnh thế nào

Với vàng, 1 giá = 1$.

| Việc | Chi tiết |
|---|---|
| **SL ảo** | Đúng tại đỉnh/đáy của con số. **Không gửi SL hay TP lên sàn.** Bạn thấy đường đỏ **SL ẢO** kèm giá trên chart và trên bảng |
| **Khóa lãi từ +1,5 giá** | Lãi chạm +1,5 giá: khóa ngay khoảng +1,0 giá, rồi kéo mức chốt theo giá, cách đỉnh lãi **0,5 giá**. Đường chuyển sang màu vàng **KHÓA LÃI** |
| **Có số ngược lại ở khung đó** | Đóng lệnh, vào chiều mới |
| **Tối thứ Sáu 20:00 GMT** | Đóng hết |
| **Bảo vệ vốn** | Rủi ro 0,25% vốn mỗi lệnh. Lỗ 5% trong ngày hoặc thua 4 lệnh trong ngày thì nghỉ đến mai |

**Nút LÃI trên bảng:** **KHÓA +1.5 GIÁ** (mặc định) → **BÁM SÓNG** (chạm P90 thì chốt 50% và dời SL ảo về hòa vốn, phần còn lại giữ tới sóng ngược) → **BÁM RỘNG** (như BÁM SÓNG, thêm kéo SL ảo cách đỉnh lãi 5 ATR).

### Không thấy SL ảo di chuyển?

1. **Cột S/L của MT5 luôn trống.** Đó là chủ ý: sàn không được biết SL. SL ảo chỉ hiện bằng đường kẻ trên chart và trên bảng của bot.
2. **Nút LÃI đang ở kiểu nào?**

| Nút LÃI | SL ảo di chuyển thế nào | Từ lúc khóa đến lúc đóng (tick thật 2025–2026) |
|---|---|---|
| **KHÓA +1.5 GIÁ** | Đứng yên đến khi lãi chạm +1,5 giá, rồi bám cách đỉnh lãi 0,5 giá | Thường chỉ **2–16 giây**, vì giá lùi 0,5 giá là chốt |
| **BÁM RỘNG** | Bám cách đỉnh lãi 5 ATR, dời từ từ | Thường **4–16 giờ** |
| **BÁM SÓNG** | **Đứng yên** đến TP1 (P90), rồi về hòa vốn và đứng yên tới sóng ngược | Thường 5–23 giờ |

3. **Lãi tính sau spread.** Giá chạy 1,5 giá chưa đủ; phải thấy số lãi trên bảng chạm +1,5.

Từ v1.11, bot để lại dấu vết để bạn xem lại:

- Mỗi lần SL ảo dời đáng kể đều ghi trong nhật ký: `M15 BUY SL ảo bám giá, dời tới 3662.93 (+1.7 giá)`.
- Bảng ghi `đang bám giá, đã dời 4 lần`. Khi chưa khóa thì ghi đỉnh lãi đã đạt.
- 10 lệnh vừa đóng để lại vết trên chart: nét chấm từ điểm vào đến điểm ra, **đoạn vàng** là quãng SL ảo đã dời để khóa lãi, và số giá ăn được. Rê chuột lên số để xem chi tiết.

Muốn SL ảo bám xa hơn thì tăng `InpTightGia`, nhưng kết quả không khá hơn (vốn 10.000 USD, kiểu vào MỌI ĐỈNH ĐÁY):

| `InpTightGia` | Từ khóa đến đóng (trung vị, 2025–2026) | Vốn cuối 2023–2024 | Vốn cuối 2025–2026 |
|---|---|---|---|
| **0,5** (mặc định) | 6 giây | 5.087 | 3.752 |
| 1,5 | 42 giây | 4.888 | 3.246 |
| 3,0 | 84 giây | 4.664 | 3.429 |

Muốn vừa thấy SL ảo bám giá, vừa có lãi khi thử: chọn **VÀO: CHẶT + LÃI: BÁM RỘNG** (mục 5).

Muốn có thêm lớp bảo vệ khi mất mạng: bật `InpEmergencySL`. Bot đặt một SL thật xa gấp 1,5 lần SL ảo, nhưng khi đó sàn sẽ nhìn thấy.

---

## 5. Kết quả kiểm tra trên tick thật

XAUUSD Dukascopy, 260 triệu tick, spread thật, chạy bằng chính mã của bot trên sàn giả lập. Vốn đầu mỗi giai đoạn 10.000 USD, rủi ro 0,25%, không có SL thật. Mỗi ô là vốn cuối giai đoạn (USD).

| Nút VÀO | Nút LÃI | 03/2023 – 12/2024 | 03/2025 – 12/2026 |
|---|---|---|---|
| **MỌI ĐỈNH ĐÁY** (mặc định) | **KHÓA +1.5 GIÁ** (mặc định) | **5.087** (−49%)<br>5.288 lệnh, thắng 67%, sụt 49% | **3.752** (−62%)<br>7.249 lệnh, thắng 83%, sụt 63% |
| CHẶT | KHÓA +1.5 GIÁ | 8.718 (−13%)<br>1.661 lệnh, thắng 76%, sụt 14% | 8.883 (−11%)<br>1.814 lệnh, thắng 88%, sụt 12% |
| **CHẶT** | **BÁM SÓNG** | **13.429 (+34%)**<br>1.255 lệnh, thắng 35%, sụt 14% | **13.360 (+34%)**<br>1.247 lệnh, thắng 33%, sụt 16% |
| CHẶT | BÁM RỘNG | 11.855 (+19%)<br>1.289 lệnh, sụt 15% | 12.658 (+27%)<br>1.284 lệnh, sụt 17% |

**Vì sao khóa lãi sớm mà vẫn lỗ?** Trung bình mỗi lệnh thắng được **1,6 giá**, còn mỗi lệnh thua mất **4,2 giá** (2023–2024) và **12,4 giá** (2025–2026). Trước khi trừ spread, luật này chỉ hòa vốn; spread đo được trung bình 0,36 giá (2023–2024) và 0,61 giá (2025–2026) mỗi lệnh biến nó thành lỗ.

**Đã thử để cứu luật này, chưa cách nào có lãi ổn định:** 224 cách đặt SL và khoảng bám trên mỗi khung; chờ giá hồi 30–70% rồi mới vào; vào sớm ngay khi đỉnh/đáy đang hình thành; sàn chi phí thấp 0,2 giá; vào tại mức P50, P75, P90 (riêng BUY M30 tại P50 có lãi, nhưng lệch mức vào một chút là mất, còn SELL thì mức nào cũng lỗ). Thử thêm khoảng 167.000 cách ghép bộ lọc: số cách có lãi ở cả hai giai đoạn không nhiều hơn mức may rủi.

**Lưu ý về CHẶT + BÁM SÓNG:** thắng chỉ khoảng 35% số lệnh, từng thua 19 lệnh liên tiếp, và chỉ khoảng một nửa số tháng có lãi. Luật được chọn trên chính dữ liệu này nên kết quả thật có thể kém hơn; thử trên nến 2012–2022 chỉ gần hòa vốn.

Các số trên **chưa trừ phí qua đêm và hoa hồng**. Trượt giá sẽ làm kết quả xấu thêm.

**Chỉ báo trong bot so với chỉ báo gốc:** 650 lần so, 6.616 đoạn sóng, 0 lần lệch.

**Các tình huống đã chạy, 0 lỗi quản lý lệnh; ở chế độ mặc định sàn không lần nào thấy SL/TP:** USD, CENT, ECN có phí (Hedging và Netting), sàn từ chối 2/3 số lần gửi lệnh, vốn 1.000 USD, tắt/mở lại bot giữa chừng, nâng cấp từ lệnh của v1.00. Lệnh tay của bạn không bị đụng tới.

**Chưa kiểm tra được:** tài khoản sàn thật và Strategy Tester (cần đăng nhập tài khoản sàn).

---

## 6. Bot chưa vào lệnh? Xem bảng bên phải

Mỗi con số mới đều được ghi trong khung nhật ký: bot vào lệnh nào, hoặc bỏ vì lý do gì. Ví dụ `17:15 M15 đáy 237p: bỏ, đã thua 4 lệnh hôm nay`.

| Dòng Trạng thái | Việc cần làm |
|---|---|
| SẴN SÀNG, CHỜ SỐ MỚI | Không cần làm gì, chưa có số mới |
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
| `InpFilter` | MỌI ĐỈNH ĐÁY | Cách vào lệnh (nút VÀO trên bảng) |
| `InpLockMode` | KHÓA +1.5 GIÁ | Kiểu giữ lãi (nút LÃI trên bảng) |
| `InpLockStart`, `InpTightGia` | 1,5; 0,5 | Bắt đầu khóa khi lãi bao nhiêu giá; mức chốt cách đỉnh lãi bao nhiêu giá |
| `InpMaxSLGia` | 0 | Ép SL ảo không rộng hơn N giá (0 = đúng tại đỉnh/đáy) |
| `InpEmergencySL`, `InpLockRealSL`, `InpRealTP` | false | Bật thì bot đặt SL/TP thật và **sàn sẽ nhìn thấy** |
| `InpTP1Level`, `InpTP1ClosePct` | P90; 50 | Mục tiêu TP1 và phần chốt (chỉ dùng khi LÃI là BÁM SÓNG hoặc BÁM RỘNG) |
| `InpTP2Level` | Không dùng | Chọn P50/P75/P90 nếu muốn chốt hết tại mục tiêu của chỉ báo |
| `InpRiskPct`, `InpFixedLot` | 0,25; 0,01 | Rủi ro % vốn mỗi lệnh. Đặt 0 để dùng lot cố định |
| `InpMaxMinLotRiskPct` | 2 | Bỏ lệnh nếu 1 SL với lot tối thiểu vượt % vốn này |
| `InpMaxSpread`, `InpMaxSpreadSL` | 0,8; 10 | Spread tối đa (giá; % khoảng SL) |
| `InpZigAtr`, `InpSwings`, `InpAtrPeriod`, `InpMaxBarsCalc` | 2; 300; 14; 3000 | Tham số chỉ báo, giống bản gốc |
| `InpMaxLossTradesDay`, `InpMaxDailyLossPct` | 4; 5 | Giới hạn lỗ trong ngày |
