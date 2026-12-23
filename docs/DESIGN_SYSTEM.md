# MacPulse — Design system theo Penpot

**Nguồn chuẩn:** Penpot page `MacPulse · UI Review` (file đang mở). Các board hiện có:

| Board | Kích thước | Trạng thái trong code |
| --- | --- | --- |
| `Overview` | 1240 × 820 | Đã dựng metrics, danh sách Running applications, chart `System activity · Last 5 min` (CPU busy) và alert banner; fan speed thuộc P2. Board còn vẽ bảng `Top workloads` nhưng code đã bỏ section này khỏi mọi layout (xem mục Top workloads ở dưới) |
| `Workloads` | 1240 × 820 | Đã dựng màn Workloads dạng card nhóm + cây tiến trình; chart `Xcode CPU share · Last 5 min` chưa dựng (lùi sau M4) |
| `Alerts` | 1240 × 820 | Đã dựng ở M4: đợt mới nhất, chart quanh đợt, contributors, notification threshold, danh sách đợt gần đây |
| `Settings` | 1240 × 820 | Đã dựng ở M4 (sampling, history window, toggle ngưỡng, macOS notifications opt-in); không có hàng fan speed (P2); hàng Saved sessions (M4b, 2026-12-23) có nút lưu snapshot, danh sách phiên đã lưu và xem lại chỉ-đọc ngay trong Settings |
| `Prototype · Force Quit menu` | 680 × 704 | Đã dựng menu Force Quit… trên dòng app GUI + alert xác nhận/kết quả |
| `Overview · Small screen` | 380 × 560 | Đã dựng layout small |
| `Overview · Ultra-small` | 280 × 256 | Đã dựng layout ultra-small |
| `App Icon` | 560 × 640 (icon 512 trong board) | Icon app: squircle nền tối `#151B29`, đường pulse `#90B8FF` → đoạn mint `#78E0BA`, hàng cột nhịp mờ. Nguồn trong repo: `MacPulse/Resources/AppIcon.svg` (bản gradient) + `AppIcon-1024.png`. Board Penpot là bản dựng lại bằng shape đặc màu để hiển thị đúng trong Penpot. Đã gắn vào Xcode tại `MacPulse/Assets.xcassets/AppIcon.appiconset` (build setting `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon`) |

Các pill `Sample data` / badge `Demo badge` chỉ là dấu hiệu mockup, **không** đưa vào app thật.

## Bố cục và breakpoint

Code: `MacPulse/Features/Overview/OverviewLayout.swift`.

| Mode | Bề rộng cửa sổ | Board tham chiếu | Thành phần |
| --- | --- | --- | --- |
| `wide` | ≥ 920 px | Overview 1240 × 820 | Sidebar 210 px (`#151A25`), nội dung lề 28 px; sidebar có Overview/Workloads/Alerts/Settings |
| `compact` | 560–919 px | Compact 680 × 704 | Không sidebar; thanh điều hướng ngang + status pill; heading, 2 thẻ metric, bảng Running applications chiếm phần còn lại |
| `small` | 340–559 px | Small screen 380 × 560 | Không điều hướng; heading Overview + context; 2 thẻ metric; hàng Fan 0/Fan 1 cạnh nhau khi máy có quạt đọc được qua AppleSMC (P2, kênh lỗi hiện `Unavailable`, máy không quạt thì ẩn hàng) kèm thẻ Thermal (trạng thái nhiệt hệ thống Nominal/Fair/Serious/Critical, màu live/caution/warning/critical) và dòng `CPU <số>°C` khi đọc được cảm biến qua AppleSMC; card Running applications (icon, tên/PID, CPU, footprint, sắp xếp mặc định theo CPU với toggle CPU/Footprint ở header card, cuộn trong phần còn lại); banner pressure khi warning/critical; footer freshness + `Open full view →` |
| `ultraSmall` | < 340 px | Ultra-small 280 × 256 | Không điều hướng/chart/bảng nhiều dòng; 2 cột CPU busy / Memory pressure có divider; hai dòng gọn riêng dưới khối CPU/RAM khi máy có quạt đọc được hoặc đọc được trạng thái nhiệt/nhiệt CPU: dòng quạt (`Fan 0 … · Fan 1 …`) và dòng nhiệt (`Thermal … · CPU …°C`) — tách dòng riêng để đoạn CPU °C không bị cắt ở bề rộng 280pt như khi nhồi chung một dòng (sửa 2026-12-23 theo ảnh chạy thật); danh sách Running applications cuộn dọc gọn trong phần còn lại; banner pressure; footer freshness + `Open full view →` |

- Cửa sổ mặc định: **680 × 704**. Kích thước tối thiểu: **280 × 256**.
- `Open full view →` mở rộng cửa sổ về **680 × 704** (compact).
- Chỉ `wide`/`compact` có điều hướng giữa Overview, Workloads, Alerts và Settings; ở `small`/`ultraSmall` luôn hiển thị Overview rút gọn. Khi mở rộng lại, mục đang chọn trước đó được giữ nguyên.
- Window chrome trong board là khung mockup; app dùng title bar chuẩn của macOS.

## Màu sắc (dark-first)

Code: `MacPulse/Features/Overview/OverviewPalette.swift`.

| Token | Dark (Penpot) | Vai trò |
| --- | --- | --- |
| `canvas` | `#10141C` | Nền cửa sổ |
| `sidebar` | `#151A25` | Sidebar, thanh điều hướng |
| `card` | `#1A2130` | Card, bảng, alert |
| `cardMuted` | `#111722` | Hàng inset trong card (bảng, quy trình) |
| `border` | `#2C3749` | Viền card, divider |
| `accent` | `#90B8FF` | Nhấn chính, giá trị CPU, mục đang chọn |
| `accentSoft` | `#253B58` | Nền mục đang chọn, pill, icon tile |
| `warning` | `#F6CE88` | Memory pressure Warning, cảnh báo, stale |
| `live` | `#78E0BA` | Trạng thái tốt, fresh dot |
| `critical` | `#FF625B` | Memory pressure Critical |
| `caution` | `#FFC04A` | Chú ý nhẹ |
| `textPrimary` | `#F1F5FB` | Chữ chính |
| `textSecondary` | `#ADBACB` | Chữ phụ, cột số liệu, caption |
| `textTertiary` | `#7F8DA3` | Metadata mờ (suy ra, không có trong board) |

Light mode dùng bộ token suy ra cùng ngữ nghĩa trong `OverviewPalette`; design chỉ có board dark.

## Typography

- Font chuẩn: **Inter** (variable font `InterVariable.ttf`, bundled trong `MacPulse/Resources/`, license OFL trong `Inter-OFL.txt`). Đăng ký bằng CoreText trong `OverviewDesign.swift`; fallback sang system font nếu không đăng ký được.
- Dùng helper `Font.macPulse(size:weight:design:)` thay cho `.system`.
- Cỡ chính theo board: tiêu đề trang 24–25 bold; giá trị thẻ 29–30 bold (small 24, ultra CPU 30 / Memory 21); tiêu đề card 15–16 semibold; heading bảng 11 semibold; body bảng 13 regular/medium; caption 11–12 regular; footer small 11, ultra 10.

## Thành phần

- **Card:** nền `card`, viền `border` 1 px, bo góc 12 (card metric/alert và card danh sách ứng dụng); padding ngang 16, dọc 12.
- **Hàng bảng trong card:** nền `cardMuted`, bo góc 6, cao 38 px; cột số liệu căn theo design.
- **Mục điều hướng:** bo góc 8, cao 42 (sidebar) / 32 (compact), đang chọn dùng nền `accentSoft` + chữ `accent`; chưa chọn dùng `textSecondary`.
- **Pill trạng thái:** nền `card`, viền `border`, chấm màu theo trạng thái + nhãn + giờ cập nhật; hiển thị khi starting/warming/partial/live.
- **Top workloads:** đã bỏ khỏi mọi layout theo phản hồi chạy thật. Running applications chiếm phần còn lại ở mọi layout (wide/compact: danh sách đầy đủ; small: card danh sách; ultra-small: danh sách cuộn dọc gọn), sắp xếp mặc định theo CPU (toggle CPU/Footprint dùng chung trạng thái mọi layout, tie-break theo giá trị đã làm tròn như hiển thị) và có Force Quit như bản thường. Chi tiết nhóm xem ở tab Workloads.
- **CPU busy:** giá trị màu `accent`, caption `<idle>% idle · <cores> logical cores`.
- **Memory pressure:** giá trị `Normal`/`Warning`/`Critical` theo màu `live`/`warning`/`critical`; caption `<used> of <total> · <swap> swap` (RAM đã dùng từ `host_statistics64` theo công thức App + Wired + Compressor; design mockup ghi `28.4 of 32 GiB`). Small/ultra-small dùng caption tương ứng.
- **Small/Ultra-small:** thẻ metric và card bo góc 12/10; footer có dot freshness (`live`/`warning`) + `Updated …s ago`, nút `Open full view →` màu `accent`.
- **Force Quit:** menu ngữ cảnh dòng app GUI chỉ có `Force Quit…`. Alert xác nhận:
  - Title: `Force quit <App>?`
  - Message: `Unsaved changes in <App> may be lost.` + `This action applies to the selected <App> instance.`
  - Nút: `Cancel` / `Force Quit`
  - Alert kết quả: `OK`, nêu rõ đã thoát/chưa thoát/lý do từ chối.

## Ngôn ngữ và copy

- UI hiển thị tiếng Anh theo board Penpot (Overview, Workloads, Force Quit, trạng thái unavailable, thông điệp lỗi Force Quit).
- Số liệu dùng dấu thập phân `.` (`en_US_POSIX`), phần trăm làm tròn số nguyên (ví dụ `46%`, `142%`), footprint GiB 1 chữ số thập phân (ví dụ `6.2 GiB`), swap 0 hiển thị `0 MiB`.
- Không hiển thị `Sample data` trong app thật.

## Khác biệt đã biết giữa design và code

- Design wide gộp app và workload vào bảng `Top workloads` (Xcode, iOS Simulator, Chrome, MacPulse) kèm số process/status. Code hiện tại **không** có section Top workloads ở Overview ở bất kỳ layout nào: section này đã bị bỏ theo phản hồi chạy thật (chiếm chiều cao của danh sách ứng dụng), file `TopWorkloadsSection.swift`, enum `WorkloadRanking` và test tương ứng đã xoá. Overview hiển thị danh sách Running applications (xếp hạng theo CPU/footprint); chi tiết nhóm Xcode/Simulator/VS Code/Codex/Shared/Unattributed xem ở màn Workloads. Đây là khác biệt có chủ ý giữa board và code, không phải thiếu sót chưa dựng.
- Chart `System activity · Last 5 min` và alert banner `See Alerts` đã dựng ở M4, chỉ vẽ đường CPU busy (theo phản hồi người dùng, không vẽ đường RAM used trên chart dù số RAM used vẫn hiển thị ở thẻ Memory). Chart `Xcode CPU share · Last 5 min`, fan speed thuộc P2/lùi sau M4. Dưới chart ở wide/compact có thanh Session marks (đặt/chọn/xoá mốc, panel số liệu quanh mốc) dựng 2026-12-23 theo pattern card sẵn có, chưa có board Penpot riêng.
- Màn **Alerts** và **Settings** đã dựng ở M4. Saved sessions (M4b snapshot, 2026-12-23) quản lý trong Settings: lưu cửa sổ history + mốc hiện tại thành JSON cục bộ, mở xem chart/mốc chỉ-đọc, xoá; chưa ghi liên tục.
- Workloads code giữ coverage/confidence/reason và cây mở rộng theo yêu cầu M3; design board chỉ thể hiện bảng phẳng `Processes in Xcode` + `Shared processes`.
- Design dùng window chrome tự vẽ; app dùng title bar chuẩn macOS.
