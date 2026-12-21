# MacPulse — trạng thái và bằng chứng

## Bàn giao triển khai cho OpenCode

- Đã chuẩn bị [lộ trình triển khai](OPENCODE.md) và [prompt theo từng mốc](OPENCODE_PROMPTS.md). POC ban đầu đủ để bắt đầu M1 theo quyết định của người dùng. M1 đã triển khai xong với project `MacPulse.xcodeproj`, scheme `MacPulse` và mã nguồn trong `MacPulse/`. Người dùng sẽ tự kiểm chứng khi cần.
- Design chuẩn hiện tại là Penpot page `MacPulse · UI Review`: Overview/Workloads/Alerts/Settings 1240 × 820, compact 680 × 704, Force Quit menu/confirm, Small screen 380 × 560 và Ultra-small 280 × 256. Token, typography, bố cục và copy ở [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md). Các link Figma cũ (Overview rộng/compact/Force Quit) chỉ còn là tham chiếu lịch sử.

- Người dùng đồng ý kết thúc POC ban đầu. Đã khảo sát tính năng liên quan và thêm đề xuất xem chi tiết đợt tải cao vào kế hoạch. Việc triển khai app và những kiểm chứng sâu hơn nằm ở các mốc tương ứng.

## 2026-12-21 · Build Release theo yêu cầu người dùng

- Lệnh: `xcodebuild build -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' -configuration Release -derivedDataPath /private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-release` → `** BUILD SUCCEEDED **`. Sản phẩm: `…/macpulse-release/Build/Products/Release/MacPulse.app` (Mach-O arm64, 4,1 MB binary, bundle 5,0 MB, ký ad-hoc `Sign to Run Locally` + hardened runtime như cấu hình hiện có).
- Đây là build Release cục bộ theo yêu cầu trực tiếp của người dùng, mở rộng phạm vi M5 Debug-only trước đây cho riêng lượt này. Chưa notarize, chưa đóng DMG, chưa phân phối. Resource `AppIcon.svg`/`AppIcon-1024.png` được copy vào bundle dưới dạng resource thường; icon chính thức của app vẫn là icon mặc định cho tới khi gắn vào asset catalog.
- Chưa mở app và chưa đo hiệu năng trên bản Release này — ngân sách ở `PLANS.md` vẫn ở trạng thái “chưa đo”.

## 2026-12-21 · App icon + board Penpot

- **Icon trong repo:** `MacPulse/Resources/AppIcon.svg` (vector nguồn: squircle gradient `#232E42→#10141C`, pulse `#90B8FF` chuyển `#78E0BA`, hàng cột nhịp mờ) và `AppIcon-1024.png` (1024×1024 xuất bằng `sips`). Tạo ảnh bằng model AI không thực hiện được trong lượt này (số dư OpenCode trống) nên icon được vẽ bằng SVG trực tiếp.
- **Penpot:** Đã thêm board `App Icon` (560×640) tại (2860, 120) trên page `MacPulse · UI Review`, chứa icon dựng lại bằng shape đặc màu (Penpot không hiển thị gradient stroke của SVG nguồn). Đã export PNG board kiểm tra trực quan: pulse, đoạn mint và nhãn đúng hình. Board id: `f40c328d-d8ad-8044-8009-219a3a6c0676`.
- **Chưa làm:** Chưa gắn icon vào Xcode asset catalog (`Assets.xcassets`/`AppIcon.appiconset`) và chưa build kiểm chứng — cần lượt build riêng khi người dùng yêu cầu.

## 2026-12-21 · Đồng bộ tài liệu theo code latest (review `code-review`)

**Trạng thái:** Đã cập nhật tài liệu (chỉ Markdown, không sửa code trong lượt này) để khớp code ở working tree: Overview không còn section Top workloads ở mọi layout, Alerts/Settings đã dựng ở M4, M5 tối thiểu đã hoàn tất, M4b (saved sessions) chưa làm, hiệu năng chưa có số đo Release. Lượt review dùng skill `code-review` với fixed point `HEAD=df16c3b`, diff là working tree chưa commit (15 file, +416/−472). Chưa build/test lại trong lượt đồng bộ tài liệu này.

### Đã sửa

- `PLANS.md`: dòng trạng thái đầu file (M1–M4 + M5 tối thiểu đã có code; M4 là mốc tiếp theo → không còn đúng); §1 và checklist trải nghiệm ghi rõ không có Top workloads trên Overview, danh sách Running applications thay thế; hoà giải M5 Debug-only với ngân sách hiệu năng ở checklist Performance (chưa đo, cần duyệt riêng).
- `OPENCODE.md`: bỏ mô tả “gửi M1 để bắt đầu” và “Alerts/Settings thuộc M4 / chart thuộc M4” dạng tương lai; small/ultra-small và Overview wide/compact mô tả theo code hiện tại (Running applications, không Top workloads).
- `README.md`: bỏ “top workloads” khỏi Overview; thêm giới hạn đã biết về việc chưa đo ngân sách hiệu năng trên Release.
- `docs/DESIGN_SYSTEM.md`: bảng board/bố cục, mục Card và § Khác biệt đã biết viết lại nhất quán với `§ Top workloads` đã có (đã bỏ khỏi mọi layout; file/enum/test tương ứng đã xoá). Board Penpot vẫn vẽ Top workloads — đây là khác biệt có chủ ý, không phải chưa dựng.
- `OPENCODE_PROMPTS.md`: header ghi M1–M5 là lịch sử đã thực thi, các mô tả Top workloads trong prompt cũ đã bị thay thế.
- `PROGRESS.md`: entry này; gắn nhãn superseded cho các entry bị thay thế (xem dưới).

### Số test

Đếm tĩnh working tree hiện tại: **49 `@Test`** (AlertEngine 8, ForceQuitPolicy 5, ForceQuitService 7, FreshnessPolicy 3, ProcessCPUMath 6, SystemHistoryBuffer 4, SystemMemoryReader 3, WorkloadAggregator 4, WorkloadAttributor 5, WorkloadModels 4). Các số 48/51/52 test ở entry cũ là số tại thời điểm ghi (trước khi xoá 3 test `WorkloadRankingTests` và thêm `eventsAreCapped`); giữ nguyên như bằng chứng lịch sử, không sửa ngược.

### Chưa xử lý (ngoài phạm vi lượt này — chỉ tài liệu)

- Comment/preview còn nhắc Top workloads (`OverviewView.swift`, `WorkloadsPreviews.swift`, `M3PreviewFixtures.swift`) và accessibility label ở small/ultra-small chưa đọc CPU/footprint.
- Hiệu năng: chưa đo CPU/RSS trước–sau, chưa đối chiếu ngân sách `PLANS.md` (dưới 1% một core ở background idle, dưới 3% foreground, footprint dưới 100 MB trên bản Release).

### Bổ sung cùng ngày — sửa A2/A3 theo review

- **A2 (identity first-sight):** `WorkloadEngine.swift` — lượt đầu thấy identity (chưa có mốc `ri_proc_start_abstime` đã ghi nhận) nay kiểm tra BSD trực tiếp như cũ trước khi chấp nhận mẫu rusage và ghi mốc; các lượt sau vẫn so ticks đã ghi nhận để tránh thêm `proc_pidinfo`. Chặn PID reuse giữa `scan()` và đọc rusage ở lượt đầu.
- **A3 (stale flap):** `OverviewModel.swift` — thêm `workloadInterval` (nhịp quét thực: 10s tối thiểu ở Alerts/Settings) và `workloadStaleThreshold = 3 × workloadInterval`; `expireOverdueReadings` và `freshnessSleepDuration` dùng ngưỡng riêng này cho workloads thay vì ngưỡng nhịp chung 6s. Workloads không còn bị đánh dấu stale trong chu kỳ quét 10s ở Alerts/Settings.
- Kiểm tra: `swiftc -typecheck … -strict-concurrency=complete -D DEBUG` trên toàn bộ `MacPulse/**/*.swift` → sạch. Chưa build app, chưa chạy test, chưa chạy app trong lượt này (chỉ typecheck theo quy tắc chỉ build/run khi người dùng yêu cầu).

## 2026-12-21 · Đồng bộ UI + tài liệu theo Penpot design mới nhất

**Trạng thái:** Đã cập nhật code và tài liệu theo Penpot page `MacPulse · UI Review` (design chuẩn mới nhất, gồm màn siêu nhỏ 280 × 256). Typecheck source app và test source đều sạch. **Chưa build app, chưa chạy test, chưa mở app/Simulator, chưa kiểm tra preview bằng mắt** — người dùng tự test.

> **Lưu ý (superseded):** Các dòng trong mục “Chưa kiểm chứng / khác biệt cần lưu ý” của entry này nói Alerts/Settings chưa dựng và M2 chưa có RAM collector đã bị thay thế bởi entry M4 và entry RAM used phía dưới. Đọc trạng thái hiện tại ở entry “Đồng bộ tài liệu theo code latest” ở đầu file.

### Code đã cập nhật

- **Design tokens:** `OverviewPalette` dùng đúng hex Penpot (dark-first): canvas `#10141C`, sidebar/nav `#151A25`, card `#1A2130`, hàng inset `#111722`, border `#2C3749`, text `#F1F5FB`/`#ADBACB`, accent `#90B8FF`, accentSoft `#253B58`, live `#78E0BA`, warning `#F6CE88`, critical `#FF625B`, caution `#FFC04A`; light mode là bộ token suy ra cùng ngữ nghĩa. Bundle font Inter variable (`MacPulse/Resources/InterVariable.ttf`, license `Inter-OFL.txt`), đăng ký CoreText trong `OverviewDesign.swift`, helper `Font.macPulse(...)` thay toàn bộ `.font(.system(...))`; fallback system font nếu không đăng ký được.
- **Layout 4 kích thước:** `OverviewLayoutMode` có `wide` (≥920, board 1240 × 820), `compact` (560–919, board 680 × 704), `small` (340–559, board 380 × 560), `ultraSmall` (<340, board 280 × 256); mặc định 680 × 704, tối thiểu 280 × 256, sidebar 210 px. `OverviewView` dùng sidebar/thanh điều hướng cho wide/compact, chuyển sang `SmallOverviewView`/`UltraSmallOverviewView` cho small/ultra-small; `Open full view →` mở rộng cửa sổ về 680 × 704.
- **Overview:** heading `Overview` + subtitle tiếng Anh; thẻ `CPU busy` (giá trị accent, caption `<idle>% idle · <cores> logical cores`) và `Memory pressure` (`Normal`/`Warning`/`Critical`, caption `<RAM> RAM · <swap> swap`); `Top workloads` dạng bảng `Sorted by CPU` với cột `App / workload`/`Workload`, `CPU · one core`, `Footprint`, `Status` (wide); bảng ứng dụng GUI, trạng thái trống/warming/stale/unavailable, status pill và sidebar/footer chuyển sang tiếng Anh và token mới.
- **Small/Ultra-small:** dựng theo board — small giữ heading + context, 2 thẻ metric, top workloads 4 dòng, banner pressure khi warning/critical, footer freshness + `Open full view →`; ultra-small bỏ điều hướng/chart/bảng nhiều dòng, gộp CPU busy / Memory pressure hai cột có divider, 1 top workload card, banner pressure, footer freshness + `Open full view →`.
- **Workloads:** copy tiếng Anh (`Workloads`, `Inspect how much each application and its processes contribute.`), giữ card nhóm + cây tiến trình + coverage/confidence/reason theo M3, cập nhật màu card/row/viền theo design và footnote tiếng Anh.
- **Force Quit:** copy theo board: `Force quit <App>?`, `Unsaved changes in <App> may be lost.` + `This action applies to the selected <App> instance.`, nút `Cancel`/`Force Quit`, alert kết quả `OK`. Thông điệp policy/outcome/lỗi service và menu `Force Quit…` chuyển sang tiếng Anh.
- **Nhãn nội bộ:** `MetricUnavailableReason`, `MemoryPressure.rawValue`, `AttributionConfidence` label/detail, role/reason của `WorkloadAttributor`, source của `WorkloadAggregator`, preview fixtures và fallback tên app chuyển sang tiếng Anh; đã cập nhật expectation tương ứng trong test.
- **Preview:** thêm preview small 380 × 560 và ultra-small 280 × 256; đổi tên preview sang tiếng Anh/design.

### Tài liệu đã cập nhật

- Thêm `docs/DESIGN_SYSTEM.md`: nguồn Penpot, bảng board/kích thước, breakpoint 4 layout, token màu dark/light, typography Inter, thành phần UI, copy tiếng Anh, chuẩn Force Quit và các khác biệt đã biết giữa design và code.
- `OPENCODE.md`: thay link Figma cũ bằng Penpot page `MacPulse · UI Review`; mô tả UI theo token/bố cục mới (wide/compact/small/ultra-small, min 280 × 256, `Open full view →`); M4 ghi rõ màn Alerts và Settings.
- `PLANS.md`: cập nhật trạng thái (M1–M3 đã có code, M4 tiếp theo), thêm đoạn design/bố cục hiện hành, milestone M4 gồm Alerts/Settings theo Penpot, checklist trải nghiệm kiểm tra 4 layout + token/font.
- `OPENCODE_PROMPTS.md`: prompt M4 yêu cầu dựng Alerts/Settings theo board Penpot; prompt kiểm chứng yêu cầu kiểm tra 1240/680/380/280, palette/font Inter, copy tiếng Anh và `Open full view →`.
- `AGENTS.md`: ghi nhận Penpot `MacPulse · UI Review` + `docs/DESIGN_SYSTEM.md` là design chuẩn hiện tại; `Sample data`/`Demo badge` chỉ trong mockup; Alerts/Settings thuộc M4.
- `PROGRESS.md`: cập nhật mục bàn giao sang design chuẩn Penpot và thêm mục này.

### Kiểm tra đã chạy

- `swiftc -typecheck -sdk "$(xcrun --show-sdk-path --sdk macosx)" -target arm64-apple-macos26.0 -swift-version 6 -strict-concurrency=complete -D DEBUG $(find MacPulse -name '*.swift' | sort)` → exit 0, không output.
- Emit module testable tạm trong `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-test-typecheck/` rồi typecheck `MacPulseTests/*.swift` với `-I <tempdir> -F .../Developer/Library/Frameworks -plugin-path .../host/plugins/testing -D DEBUG` → exit 0, không output.
- Chưa chạy `xcodebuild build`, `xcodebuild test`, app, Simulator hoặc kiểm tra preview trực quan.

### Chưa kiểm chứng / khác biệt cần lưu ý

- Cần kiểm tra thực tế khi build: resource `InterVariable.ttf` được copy vào app bundle và CoreText đăng ký thành công; fallback system font nếu không.
- Cần kiểm tra trực quan 4 layout ở 1240 × 820, 680 × 704, 380 × 560, 280 × 256; resize, cửa sổ tối thiểu 280 × 256 và nút `Open full view →`.
- Design wide gộp app và workload vào một bảng `Top workloads` (Xcode, iOS Simulator, Chrome, MacPulse) kèm icon và menu `•••`; code vẫn giữ bảng Top workloads cho nhóm dev và bảng ứng dụng GUI riêng do chưa có grouping helper của app thường. Design cũng có chart `Last 5 min`, fan speed, alert banner (`See Alerts`) — thuộc M4/P2. Màn Alerts/Settings chưa dựng (M4).
- Design Workloads dùng bảng phẳng `Processes in Xcode` + `Shared processes` + chart CPU share; code giữ card nhóm/cây/coverage/confidence theo M3 (chart thuộc M4).
- Thẻ Memory pressure hiển thị `<RAM> RAM · <swap> swap` thay vì `28.4 of 32 GiB` trong mockup vì M2 chưa có collector RAM đã dùng; không điền số giả.
- Window chrome trong board là khung mockup; app dùng title bar chuẩn macOS. Pill `Sample data`/`Demo badge` không xuất hiện trong app thật.

## 2026-12-21 · Bổ sung số liệu RAM đã dùng cho mọi tab thống kê RAM

**Trạng thái:** Đã fix theo yêu cầu: mọi vị trí trước đây chỉ hiển thị tổng RAM hoặc ghi chú chưa có dữ liệu giờ hiển thị **RAM đã dùng** bằng số. Build Debug thành công, toàn bộ test pass.

- **Collector:** `SystemMemoryReader.usedBytes()` đọc `host_statistics64(HOST_VM_INFO64)` (`vm_statistics64_data_t`), tính theo công thức Activity Monitor: App Memory (`active + inactive + speculative − purgeable`, bão hoà ở 0) + Wired + Compressor. Nguồn ghi `Mach host_statistics64 · HOST_VM_INFO64`; lỗi quyền/đọc trả trạng thái unavailable riêng, không điền 0.
- **Hiển thị:** thẻ Memory pressure ở wide/compact ghi `<used> of <total> · <swap> swap` (ví dụ `28.4 of 32 GiB` trong mockup); small ghi tương tự; ultra-small ghi `<used> of <total>`. Chart `System activity` và chart quanh đợt ở Alerts vẽ thêm đường **RAM used** (xanh lá, % của RAM vật lý) cạnh CPU busy, đứt đoạn theo segment như CPU. History lưu thêm `memoryUsedBytes`.
- **Kiểm chứng:** probe trực tiếp `host_statistics64` trên máy này cho ~30,7 GiB, khớp `PhysMem: 31G used` của `top` tại thời điểm đo. Thêm `SystemMemoryReaderTests` (3 test công thức/bão hoà/page size 0). Typecheck app+test sạch; `xcodebuild build` Debug **BUILD SUCCEEDED**; `xcodebuild test` **TEST SUCCEEDED** (51 test).
- **Bỏ đường RAM used trên chart (phản hồi chạy thật):** đường RAM used ~94% nằm sát đỉnh trục 0–100% gây nhiễu và legend tự động `CPU busy 0 / RAM used 0` thừa ở góc dưới — đã bỏ hẳn đường RAM used khỏi `SystemActivityChart` (Overview + Alerts), ẩn `chartLegend`, bỏ ghi chú phần trăm; số RAM used vẫn hiển thị ở thẻ Memory pressure. Build Debug **BUILD SUCCEEDED**, test **TEST SUCCEEDED**.
- **Fix chart + Live trùng (phản hồi chạy thật):** hai đường CPU/RAM bị nối thành một series tạo đường chéo sai — đã tách series riêng cho từng đoạn/metric trong `SystemActivityChart` (kèm `chartForegroundStyleScale` và miền trục X cố định theo dữ liệu). Bỏ pill `Live` ở hàng tiêu đề Overview khi compact (đã có trên thanh điều hướng ngang); wide giữ nguyên. Build Debug **BUILD SUCCEEDED**, test **TEST SUCCEEDED**.
- **Penpot (RAM-only):** đã rà soát page `MacPulse · UI Review` qua MCP — mọi board liên quan (Overview 1240, compact 680, small 380, ultra-small 280, Alerts) đều đã hiển thị RAM used mẫu dạng `28.4 of 32 GiB` và legend chart `RAM used (green)`. Chỉ sửa một chỗ không nhất quán với app: caption board Small screen `28.4 of 32 GiB · 0 swap` → `28.4 of 32 GiB · 0 MiB swap`; đã export PNG kiểm tra không tràn card/board.

## 2026-12-21 · Bỏ Top workloads khỏi Overview wide/compact, ưu tiên Running applications

**Trạng thái:** Theo phản hồi chạy thật — section ứng dụng chỉ còn thấy ~2 dòng vì bị Top workloads + chart chèn ở trên. Đã bỏ `TopWorkloadsSection` khỏi `OverviewContentView` (wide/compact); Running applications giờ chiếm trọn chiều cao còn lại với đầy đủ trạng thái từng dòng (số liệu tươi/thiếu/stale, tooltip nguồn). Tab Workloads giữ nguyên chi tiết nhóm/cây tiến trình. Theo phản hồi tiếp theo, đã bỏ Top workload ở **mọi** layout: xoá card/danh sách top workload khỏi small và ultra-small, xoá hẳn `TopWorkloadsSection.swift`, enum `WorkloadRanking` và `WorkloadRankingTests`. Ở small/ultra-small, phần vừa bỏ được thay bằng danh sách **Running applications** quen thuộc (icon, tên/PID, CPU, footprint; sắp xếp mặc định theo CPU; vẫn có Force Quit qua context menu/accessibility như bản thường) — ultra-small cuộn dọc trong không gian còn lại. Build Debug **BUILD SUCCEEDED**, test **TEST SUCCEEDED**.

## 2026-12-21 · Ultra-small co giãn theo chiều cao cửa sổ

**Trạng thái:** Đã sửa theo phản hồi chạy thật: ultra-small hiện 1 top workload ở chiều cao thiết kế 256, kéo cửa sổ cao lên hiện thêm từng dòng (mỗi dòng 40pt + cách 6pt, tối đa 6 nhóm), nhãn đổi `Top workloads` khi hơn 1 dòng. Build Debug **BUILD SUCCEEDED**, test **TEST SUCCEEDED**.

> **Lưu ý (superseded):** Hành vi “top workload co giãn theo chiều cao” này đã bị thay thế hoàn toàn bởi entry “Bỏ Top workloads khỏi Overview…” phía trên (xoá top workload ở mọi layout, thay bằng Running applications). Không áp dụng cho code hiện tại.

## 2026-12-21 · Hiệu năng P1 — icon cache, giới hạn đợt, nhịp workload theo màn hình

**Trạng thái:** Đã triển khai các mục P1 khả thi. Build Debug **BUILD SUCCEEDED**, toàn bộ test **TEST SUCCEEDED** (52 test, thêm 1 test giới hạn đợt).

- **Icon:** catalog render icon 48px thay vì 96px; `AppIconView` dùng `DecodedIconCache` (tối đa 128 ảnh, khoá theo bundle ID/PID) nên không decode PNG mỗi lần render.
- **Giới hạn đợt:** `AlertEngine` giữ tối đa 100 đợt gần nhất, chỉ loại đợt đã đóng.
- **Fix lỗi thật phát hiện khi viết test:** mẫu hồi phục đóng đợt xong có thể kích hoạt ngay một đợt mới trong cùng nhịp vì trung bình cửa sổ chưa kịp hạ — đã đổi thứ tự trong `AlertEngine.evaluateCPU`: đánh giá kích hoạt trước, đóng đợt khi hồi phục sau. Test `eventsAreCapped` (105 chu kỳ) bao quát cả lỗi này.
- **Freshness monitor:** ngủ tới mốc hết hạn gần nhất (kẹp 0,25–5 giây) thay vì polling mỗi giây.
- **Nhịp workload theo màn hình:** ở Alerts/Settings, workload scan giãn xuống tối thiểu 10 giây (vẫn < gap CPU 15 giây); quay về Overview/Workloads khởi động lại vòng mẫu ngay qua `section.didSet`.
- **Identity re-check:** `WorkloadEngine` xác minh cùng instance bằng `ri_proc_start_abstime` đã ghi nhận từ rusage các lượt trước thay cho một lần `proc_pidinfo` mỗi tiến trình; nhánh lỗi rusage và trường hợp rusage thiếu start ticks vẫn dùng kiểm tra BSD.
- **Chưa làm:** gộp publish giữa các loop (sẽ làm chậm số liệu hệ thống khi quét tiến trình chậm — giữ tách loop như hiện tại); bản Release để đo thật (cần người dùng duyệt lệch quyết định M5 Debug-only).

## 2026-12-21 · Hiệu năng P0 — giảm syscall lặp và nhịp quét nền

**Trạng thái:** Đã triển khai gói P0 sau review hiệu năng. Build Debug **BUILD SUCCEEDED**, toàn bộ test **TEST SUCCEEDED** (51 test). Chưa đo số CPU/RSS trước–sau trên app đang chạy.

> **Lưu ý thứ tự/superseded:** Entry này viết trước entry “Hiệu năng P1” phía trên trong cùng ngày. Danh sách “Review còn lại (chưa làm)” ở cuối entry này (cache icon, icon 48px, cap ~100 đợt alert, freshness ngủ tới mốc, nhịp workload ở Alerts/Settings, identity re-check) đã được entry P1 phía trên xử lý, trừ mục “gộp publish giữa các loop” và đo Release vẫn chưa làm. Đây là nhật ký theo thời gian ngược (mới trước), không phải hai trạng thái cùng tồn tại.

- **Force Quit eligibility:** tính một lần mỗi lần publish trong `OverviewModel.refreshForceQuitEligibility` (lưu `forceQuitEligibleIDs`); `AppListSection` chỉ đọc set, không còn gọi `eligibility(for:)` (tạo `NSRunningApplication` + 2 syscall) trong body của từng dòng. `confirm` vẫn xác minh lại như cũ.
- **`ProcessTreeReader`:** tái sử dụng một buffer `pidpath` 4 KB cho toàn bộ lượt quét (trước đây cấp phát mỗi PID); bỏ qua `proc_pidpath` cho tiến trình của user khác và zombie (attribution không dùng tới).
- **Catalog dùng chung:** `refreshApps` và `refreshWorkloads` dùng chung `catalogEntries()` có cache theo nhịp (`< refreshInterval`), bớt một lần duyệt `NSWorkspace` mỗi nhịp.
- **Nhịp nền:** `scenePhase` qua `MacPulseApp` → `OverviewModel.setBackgrounded`: cửa sổ không active (thu nhỏ/background) thì giãn nhịp tối thiểu lên 10 giây (`effectiveInterval`, áp dụng cho cả wait tick và ngưỡng stale); trở lại foreground khởi động lại vòng mẫu ngay.
- **Review còn lại (chưa làm):**
  - P1: cache `NSImage` đã decode cho icon thay vì `NSImage(data:)` trong body (`AppListSection.swift`); giảm icon render 96px → 48px; cắt `alertEvents` còn ~100 đợt gần nhất; gộp publish snapshot/history/alerts mỗi nhịp; freshness monitor ngủ tới mốc hết hạn thay vì polling 1 giây.
  - P1 tuỳ chọn: giảm nhịp workload scan khi đang ở Alerts/Settings (contributor khi kích hoạt sẽ cũ hơn); thay identity re-check trong `WorkloadEngine` bằng `ri_proc_start_abstime` đã đọc.
  - P2: dùng bản Release cho máy thật (Debug nặng hơn đáng kể) — mâu thuẫn với quyết định M5 chỉ build Debug, cần người dùng duyệt lại nếu muốn.
  - Sàn bộ nhớ: app SwiftUI/AppKit thường khoảng 40–90 MB RSS; các cache hiện tại (icon PNG, history ≤300 điểm) không phải phần đáng kể.

## 2026-12-21 · M5 tối thiểu — Build Debug thành app + README

**Trạng thái:** Hoàn tất theo phạm vi đã chốt lại của người dùng: **chỉ build Debug thành app**, không build Release, không profile/notarize/DMG. Đã build thành công, toàn bộ unit test pass. Chưa mở app để kiểm tra trực quan 4 layout (người dùng tự kiểm tra khi cần).

### Đã làm

- Cập nhật prompt M5 trong `OPENCODE_PROMPTS.md` thành bản "Beta tối thiểu: build thành app" (cho phép build Debug bằng `xcodebuild`; cấm Release/profile/notarize/DMG/Developer ID/chốt license). Đồng bộ dòng M5 trong `PLANS.md` và `OPENCODE.md`.
- Thêm `README.md` tiếng Anh: tính năng M1–M4, yêu cầu macOS 26+/Apple Silicon-first, lệnh build Debug và test, privacy/permissions, giới hạn đã biết (chưa có RAM-used series, saved sessions là M4b, fan speed P2), credit Inter OFL, license ghi rõ "chưa chốt bởi maintainer" (không tự chọn).

### Bằng chứng

- `xcodebuild build -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' -configuration Debug -derivedDataPath <temp>` → `** BUILD SUCCEEDED **`; sản phẩm: `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-m5-yHDzjh/Build/Products/Debug/MacPulse.app` (bundle ID `local.macpulse.app`, ad-hoc ký cục bộ như cấu hình hiện có).
- `xcodebuild test ... -configuration Debug` (cùng DerivedData) → `** TEST SUCCEEDED **`, 48 test trong 10 suite đều pass, gồm replay test M4 mới.
- Kiểm tra tĩnh privacy: history/alert chỉ giữ số liệu tổng hợp và tên nhóm đã phân loại; không có argv/env/cwd/path thô/prompt/credential trong payload mới. Không thêm `PrivacyInfo.xcprivacy` vì chưa phân phối.

### Chưa làm / cần kiểm chứng

- Chưa mở app kiểm tra trực quan 4 layout, font Inter trong bundle, banner/chart/alert thật trên tải kéo dài. Chưa đo hiệu năng (theo yêu cầu không build Release/profile).
- Tên thương hiệu và license (MIT là đề xuất) chưa được người dùng duyệt; Developer ID/notarization/DMG chưa làm.
- Máy/OS đã thử: M1 Pro 32 GiB, macOS 27.3, Xcode 27.2. Chưa xác minh OS/máy khác.

## 2026-12-21 · M4 — History trong RAM, alert engine, màn Alerts/Settings

**Trạng thái:** Đã triển khai xong code M4 (trừ saved sessions trên đĩa, tách sang M4b theo mặc định đã đề xuất ở lượt trước và được áp dụng khi người dùng ra lệnh thực thi). Typecheck sạch, build Debug thành công, replay test pass. Chưa kiểm tra trực quan bằng mắt.

### Giả định đã áp dụng

- Saved sessions (GRDB/SQLite) tách thành **M4b**; M4 chỉ làm history trong RAM. Không thêm dependency.
- Không có màn History riêng: chart 60s/5m nằm ở Overview và Alerts theo Penpot.
- Không có alert theo từng app (giữ mặc định tắt như PLANS). Chỉ thu thập khi app đang mở; thông báo macOS mặc định Off, opt-in trong Settings.
- Dòng fan speed trong Settings board thuộc P2: chỉ có ghi chú data availability, không hiển thị hàng fan.

### Phạm vi đã làm

- **Domain/settings:** `AlertModels.swift` gồm `AlertKind` (CPU/memory), `AlertLevel` (dashboard/critical), `AlertEvent`/`AlertContributor`, `AlertSettings` (ngưỡng POC: CPU dashboard idle ≤20%/90s, CPU critical idle ≤10%/120s; RAM dashboard warning+ 60s, RAM critical 60s; rearm 30s, cooldown 300s, gap tối đa 15s), `MonitorSettings` (sampling interval, history window, toggles, macOS notifications) lưu cục bộ bằng UserDefaults JSON.
- **History:** `SystemHistoryBuffer` ring buffer theo `ContinuousClock`, cửa sổ 60s/300s, tối đa 300 điểm/series, chỉ lưu system series + tối đa 6 workload points đã phân loại; gap/sleep/mất mẫu tạo `segment` mới để chart đứt đoạn; giá trị thiếu giữ `nil`, không điền 0. Mặc định không ghi đĩa.
- **Alert engine:** `AlertEngine` thuần, replay được bằng fixture: trung bình idle có trọng số thời gian trên cửa sổ liên tục (gap/mẫu thiếu làm hỏng cửa sổ), theo dõi warning/critical liên tục cho RAM, đóng đợt khi hồi phục liên tục 30 giây (CPU idle >25% hoặc pressure normal), cooldown 5 phút cùng loại/mức, contributor ghi tại thời điểm kích hoạt (top 3 theo CPU cho CPU alert, theo footprint cho RAM alert, kèm thay đổi footprint so với mẫu ~60 giây trước nếu có). Alert không bao giờ gọi Force Quit.
- **Model:** `OverviewModel` ghi mẫu vào buffer và đánh giá alert mỗi nhịp system; đổi sampling interval áp dụng từ nhịp kế; sleep làm đóng đợt và đứt đoạn; mất mẫu hệ thống (stale) làm hỏng cửa sổ cảnh báo; đợt critical gửi thông báo macOS chỉ khi người dùng bật trong Settings (xin quyền tại thời điểm bật).
- **UI:** thêm mục điều hướng **Alerts/Settings** (sidebar/compact). Overview thêm `SystemActivityChart` (Swift Charts, đường CPU busy đứt đoạn theo segment, ghi rõ RAM used chưa có collector) và `ActiveAlertBanner` bấm để mở Alerts. Màn **Alerts**: đợt mới nhất, chart quanh đợt (60 giây trước tới hết đợt), bảng contributors, notification threshold, danh sách đợt gần đây và trạng thái trống. Màn **Settings**: sampling interval (1/2/5/10s), history window (1/5 phút), toggle từng rule kèm ngưỡng hiện tại, macOS notifications opt-in, ghi chú data availability; hàng `Saved sessions: Off` là thông tin (M4b), không phải nút bấm.
- **Fixtures/previews:** `M4PreviewFixtures` tạo history/đợt bằng engine thật trên chuỗi mô phỏng; thêm preview Alerts/Settings/chart ở wide/compact.
- **Tests:** thêm `AlertEngineTests` (7) và `SystemHistoryBufferTests` (4): CPU dashboard/critical đúng mốc, spike ngắn không kích hoạt, gap/mẫu thiếu reset, hồi phục + cooldown, RAM warning/critical, tắt rule, contributors; cắt cửa sổ/giới hạn điểm, đứt đoạn, nil giữ nguyên.

### Kiểm tra đã chạy

- Typecheck app và test source (kèm emit module testable) → sạch, không warning.
- `xcodebuild build` Debug → `** BUILD SUCCEEDED **` (xem mục M5).
- `xcodebuild test` Debug → `** TEST SUCCEEDED **`, 48/48 test pass. Lần chạy đầu có 3 test fail do helper test lấy `clock.now` mỗi lần gọi làm trôi mốc; đã cố định base instant trong test và chạy lại pass (không đổi logic engine).

### Chưa kiểm chứng / lệch design đã biết

- Chưa xem trực quan Alerts/Settings/banner/chart; chưa chạy tải thật kéo dài đủ ngưỡng trên máy. Replay test chỉ xác minh quy tắc trên chuỗi giả lập.
- Chart RAM used (xanh lá trong board) chưa vẽ vì chưa có collector RAM đã dùng đã xác minh; card Memory pressure hiển thị `<RAM> RAM · <swap> swap` thay vì `28.4 of 32 GiB` của mockup.
- Chart `Xcode CPU share · Last 5 min` trên Workloads chưa dựng; fan speed thuộc P2. Saved sessions/GRDB là M4b (cần duyệt dependency).

## 2026-12-21 · M3 — Workload grouping/process tree + Force Quit thủ công

**Trạng thái:** Đã viết xong code M3 và các sửa lỗi từ lượt review trước (freshness theo thời điểm hoàn tất, CPU math dùng chung, bundle path cho app metadata). Đã thêm test target `MacPulseTests` và 8 tệp test. Kiểm tra tĩnh đạt: typecheck source app và test source đều sạch, lint project/scheme hợp lệ, `xcodebuild -list` thấy đủ target/scheme. **Chưa build app, chưa chạy test, chưa mở app/Simulator, chưa kiểm tra preview bằng mắt** — người dùng tự test theo yêu cầu.

### Phạm vi đã làm

- **Domain:** `ProcessIdentity` (PID + start time µs), `WorkloadFamily` (Xcode, Simulator, VS Code, Codex CLI), `WorkloadGroupID` (+ `.shared`, `.unattributed`), `AttributionConfidence`, `WorkloadCoverage`, `WorkloadProcess`/`WorkloadUsage`/`WorkloadSnapshot`. Snapshot luôn đủ 6 nhóm theo thứ tự; nhóm rỗng có trạng thái `notCollected` và `capturedAt == nil`; `markingStale()` giữ giá trị/timestamp gốc.
- **Collectors:** `ProcessTreeReader` đọc metadata BSD tối thiểu (PID, PPID, start time, uid, cờ zombie/system, tên executable; đường dẫn chỉ transient để phân nhóm) và helper `identity(pid:)`. `ProcessUsageReader` dùng `RUSAGE_INFO_V0` + `ri_proc_start_abstime`; `RunningApplicationCatalog`/`RunningAppMetadata` bổ sung `bundlePath` transient, không đưa vào snapshot/log.
- **Attribution:** `WorkloadAttributor` là luật thuần, test được bằng fixture: root trực tiếp theo bundle ID/executable (`exact`); con kế thừa family qua ancestry hợp lệ (`inferred`, kiểm tra parent còn sống, khác identity, sinh trước/cùng lúc child); Simulator gán ở mức tool (`inferred`) cho CoreSimulator/Simulator.app/runtime; daemon toolchain, LSP, MCP không rõ chủ → `.shared`; runtime chung không thuộc app GUI/bundle nào và không có shell ancestor sở hữu → `.unattributed`; shell/Terminal chỉ là ngữ cảnh, không phải thành viên; helper của app GUI khác không đổ vào Unattributed; nhãn hiển thị được sanitize (một dòng, bỏ control char, giới hạn độ dài).
- **Aggregator:** `WorkloadAggregator.build` nhận dictionary theo `ProcessIdentity`, mỗi tiến trình đúng một nhóm; dựng cây tiền thứ tự root→con, tính lại depth, bỏ parentID mồ côi/khác nhóm/tự tham chiếu/vòng lặp; coverage riêng CPU/footprint; tổng CPU `available` khi đủ coverage, `estimated` khi thiếu; footprint luôn `estimated`; nguồn ghi rõ số tiến trình được cộng trên tổng.
- **Engine/sampling:** `ProcessCPUMath` dùng chung cho `OverviewEngine` và `WorkloadEngine` (Mach timebase, `ContinuousClock`, gap tối đa 15 giây, counter giảm → nil, 0 tick hợp lệ = 0%). `WorkloadEngine` quét metadata → gắn bundle app GUI → phân nhóm → chỉ đọc rusage cho tiến trình đã phân nhóm → xác minh lại identity sau khi đọc; loại observation đã thoát/đổi instance khi đọc lỗi. Baseline CPU giữ theo `ProcessIdentity` nên PID reuse không kế thừa delta cũ.
- **Freshness (sửa lỗi review):** `FreshnessPolicy` dùng mốc thời điểm **hoàn tất** lượt đọc (`ContinuousClock.Instant`) cho system/apps/workloads; sửa lỗi lượt quét chậm > 3 nhịp vừa publish đã bị đánh dấu stale. `OverviewModel` chạy 3 vòng refresh độc lập + monitor freshness, mỗi vòng publish snapshot giữ nguyên phần còn lại; discard dòng app đã thoát trong lúc đọc.
- **Force Quit:** `ForceQuitService` chỉ mở từ menu ngữ cảnh của một dòng app GUI (qua `ForceQuitApplicationHandle`); policy từ chối: đã thoát, `pid <= 1`/cờ system, chính MacPulse (PID hoặc bundle ID), không phải GUI thường, khác user, app trong `/System/`, thiếu start time. `com.apple.*` không bị chặn chung. `confirm` xác minh lại danh tính (start time + bundle ID + executable), kiểm tra policy, kiểm tra instance gốc còn sống ngay trước khi gửi `forceTerminate()`, rồi poll đến khi instance tắt hoặc hết timeout (mặc định 3 giây, poll 50 ms); không gửi lệnh nếu policy từ chối hoặc instance đã thoát/đổi; báo `.terminated`/`.alreadyExited`/`.identityMismatch`/`.refused(lý do)`. Không có đường nào gọi từ cảnh báo hay cho tiến trình con/nhóm.
- **UI:** `ForceQuitDialog` (alert xác nhận nêu tên app + cảnh báo thay đổi chưa lưu; nút `Cancel`/`Force Quit`; alert kết quả `OK`; `AppListSection` chờ 250 ms cho alert xác nhận đóng hẳn trước khi mở kết quả). Màn `Workloads` (`WorkloadsContentView`, `WorkloadsComponents`, `WorkloadsPreviews`), `TopWorkloadsSection` trên Overview, `AppSection`/navigation, fixtures DEBUG `M3PreviewFixtures` (Force Quit service/handle giả trong bộ nhớ, không đụng tiến trình thật).
- Không thêm dependency, không đổi App Sandbox/Hardened Runtime/signing, không dùng API đặc quyền; không thêm history/alerts/M4.

### Test target

- Đã thêm target `MacPulseTests` (synchronized root group `MacPulseTests/`, product `MacPulseTests.xctest`, Debug/Release, `TEST_HOST`/`BUNDLE_LOADER`/`ENABLE_TESTING_SEARCH_PATHS`) vào `MacPulse.xcodeproj/project.pbxproj` và `TestableReference` vào scheme `MacPulse`.
- Tệp test: `ProcessCPUMathTests.swift`, `FreshnessPolicyTests.swift`, `WorkloadAttributorTests.swift`, `WorkloadAggregatorTests.swift`, `WorkloadModelsTests.swift`, `WorkloadRankingTests.swift`, `ForceQuitPolicyTests.swift`, `ForceQuitServiceTests.swift`.
- Đã rà tĩnh test expectation so với implementation; sửa fixture số liệu trong `ProcessCPUMathTests` (chia delta 24.000.000 ticks thành user 20.000.000 + system 4.000.000) để assertion 100%/200% khớp công thức. Các chỗ phụ thuộc thứ tự dictionary đã kiểm tra là ổn định nhờ sort theo `isRoot`/role/name/pid trước khi lấy reason/aggregate.

### Kiểm tra đã chạy

- `swiftc -typecheck -sdk "$(xcrun --show-sdk-path --sdk macosx)" -target arm64-apple-macos26.0 -swift-version 6 -strict-concurrency=complete -D DEBUG $(find MacPulse -name '*.swift' | sort)` → exit 0.
- Emit module testable tạm trong `/private/var/folders/h6/dl5nty692z57b33hk9h3brjr0000gn/T/opencode/macpulse-test-typecheck/` (`-emit-module -parse-as-library -enable-testing ... -module-name MacPulse`), rồi typecheck `MacPulseTests/*.swift` với `-I <tempdir> -F .../Developer/Library/Frameworks -plugin-path .../host/plugins/testing -D DEBUG` → exit 0, không output.
- `plutil -lint MacPulse.xcodeproj/project.pbxproj` → OK; `xmllint --noout MacPulse.xcodeproj/xcshareddata/xcschemes/MacPulse.xcscheme` → OK.
- `xcodebuild -list -project MacPulse.xcodeproj` → targets `MacPulse`, `MacPulseTests`; scheme `MacPulse`.

### Chưa chạy / cần kiểm chứng thực tế

- `xcodebuild build`, `xcodebuild test`, mở app, chạy Simulator, kiểm tra preview trực quan (rộng/compact, cây mở sẵn, trạng thái thiếu quyền/stale) — chưa thực hiện.
- Coverage thực của cây tiến trình Xcode, Simulator, VS Code, Codex CLI trên macOS 27.3 (đặc biệt `sourcekit-lsp`/`lldb` bị reparent, tên tiến trình CoreSimulator, Electron/Code Helper thực tế).
- Luồng Force Quit thật chỉ nên thử với một app fixture tự viết (theo `AGENTS.md`), kiểm tra tên app/cảnh báo mất dữ liệu, báo từ chối của macOS, kết quả sau khi thoát, và việc không kích hoạt từ cảnh báo.

### Giả định và ghi chú tài liệu

- Test target dùng app `MacPulse` làm test host; chạy qua `xcodebuild test -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS'`.
- Mốc freshness là thời điểm hoàn tất đọc; ngưỡng stale = 3 × refresh interval (mặc định 6 giây).
- Sửa ghi chú lệch tài liệu M1: cửa sổ mặc định thực tế là **680 × 704** (không phải 1240 × 820 như mục M1 ghi); tệp collector hiện tại là `ProcessUsageReader.swift` (không phải `ProcessFootprintReader.swift` như danh sách M1 ghi).

## 2026-12-21 · Bổ sung màn hình siêu nhỏ vào Penpot design

**Trạng thái:** Đã thêm board `Overview · Ultra-small (280 × 256)` vào page `MacPulse · UI Review` của file Penpot đang mở; không sửa code app, không build/chạy.

- Vị trí x=-940, y=120 (bên trái bản Compact 680 px, cách 40 px). Chỉ giữ các ý chính: CPU busy 46% (kèm 54% idle · 10 cores), memory pressure Warning (kèm 28.4 of 32 GiB), top workload Xcode 142% CPU · 6.2 GiB, một dòng cảnh báo `Memory pressure elevated · 1m 18s` và footer cập nhật 2s trước + link `Open full view →`.
- Lược bỏ so với bản 380 px: thanh điều hướng, fan speed, biểu đồ, bảng nhiều dòng, nút dạng pill; thẻ CPU/Memory gộp thành hai cột cạnh nhau có divider; dùng lại palette, Inter và pill `Sample data`.
- Đã export PNG kiểm tra: không tràn khỏi board, không chồng lấn board khác. Lưu ý z-order trong Penpot: pill `Sample data` tạo sau nhãn nên che mất chữ; đã đưa nhãn lên trên.

## 2026-12-21 · Bổ sung màn hình nhỏ vào Penpot design

**Trạng thái:** Đã thêm một board mới vào page `MacPulse · UI Review` của file Penpot đang mở; không sửa code app, không build/chạy.

- Board `Overview · Small screen (380 × 560)` đặt tại x=-620, y=888 (dưới bản Compact 680 px). Chỉ giữ thông tin cần thiết: CPU busy, memory pressure, cảnh báo memory pressure, top 4 workload theo CPU (tên, CPU, footprint) và thời điểm cập nhật; bỏ sidebar, fan speed, biểu đồ và bảng đầy đủ.
- Dùng lại palette và typography hiện có (Inter; nền #10141C, title bar #151A25, card #1A2130, viền #2C3749, chữ chính #F1F5FB, phụ #ADBACB, nhấn xanh #90B8FF, cảnh báo #F6CE88, tốt #78E0BA). Có nút `Open full view →` và pill `Sample data` theo mẫu các màn hiện có.
- Đã kiểm tra bằng export PNG của Penpot: không có phần tử tràn khỏi board, không chồng lấn board khác, không có text bị cắt.

## 2026-12-21 · Rà trạng thái source (không build)

**Trạng thái:** M2 đã xong phần code theo phạm vi đã chốt; M3–M5 chưa bắt đầu. Lượt này chỉ đọc source và tài liệu, không sửa code, không build/run.

- Đã có: app shell một cửa sổ, Overview rộng/compact, CPU toàn máy, CPU/footprint theo app GUI, pressure/swap, search/sort/selection, trạng thái warming-up/stale/permission, preview fixture DEBUG.
- Bằng chứng build: PROGRESS ghi build Debug arm64 thành công; artifact `/tmp/macpulse-m2-verify/Build/Products/Debug/MacPulse.app` còn tồn tại (`local.macpulse.app`, deployment target 26.0). Chưa build lại trong lượt này.
- Chưa có: M3 workload grouping/process tree/Force Quit; M4 history/cảnh báo/saved session; M5 release/perf/packaging; test target; README/license; commit Git (repo chưa có commit).
- Điểm cần xử lý: `OverviewModel.refreshApps` đặt `appsCapturedAt` bằng thời điểm bắt đầu quét rồi gọi `expireOverdueReadings()` ngay sau khi publish; nếu một lượt quét kéo dài quá 3 nhịp (6 giây), kết quả vừa publish bị đánh dấu stale ngay. Cần đo lại khi quét chậm và sửa mốc freshness theo thời điểm hoàn tất.
- Tài liệu lệch code: PROGRESS M1 ghi cửa sổ mặc định 1240×820, code dùng 680×704 (`OverviewLayout.swift`); danh sách file M1 còn nhắc `ProcessFootprintReader.swift`, hiện là `ProcessUsageReader.swift`.

## 2026-12-21 · M2 — Đã triển khai xong

**Trạng thái:** Hoàn tất code theo phạm vi M2 đã chốt cho Overview. Đã rà source, điểm nối AppKit/SwiftUI và khai báo Darwin cần dùng trong SDK cục bộ. Đã build Debug arm64 thành công sau khi bỏ phần nhánh layout cũ còn sót trong `OverviewView.swift`. Người dùng sẽ tự kiểm chứng runtime. Chưa mở app hay chạy test.

### Phạm vi đã làm

- CPU từng app và footprint lấy từ cùng một bản ghi `RUSAGE_INFO_V0` của tiến trình chính. Dùng PID + `ri_proc_start_abstime` theo Mach ticks cho danh tính, thay cho cặp lời gọi BSD info và rusage ở M1. Tính CPU bằng delta user/system đã quy đổi Mach timebase chia elapsed monotonic. Một logical core bận hoàn toàn tương đương 100%, có thể vượt 100% khi chạy nhiều luồng. Baseline được lấy lại sau sleep/wake, mất mẫu, đổi instance, counter giảm hoặc gap quá 15 giây.
- System sampler và lượt quét app chạy trên hai actor riêng và hợp nhất vào một Overview snapshot. Nhịp mặc định 2 giây, bỏ qua tick khi lượt trước kéo dài. Hai phần có timestamp riêng. Giá trị quá ba nhịp (mặc định 6 giây) chuyển sang trạng thái số liệu cũ và giữ timestamp gốc. Khi wake, vòng lấy mẫu bắt đầu lại, với baseline CPU mới.
- Thẻ Bộ nhớ hiển thị RAM vật lý, memory pressure và swap đã dùng. M2 dùng hai nguồn `sysctl` đã quan sát ở POC trên M1 Pro, macOS 27.3 là `kern.memorystatus_vm_pressure_level` và `vm.swapusage`. Nguồn thiếu, bị từ chối hoặc trả dữ liệu không hợp lệ có nhãn riêng. Khả năng đọc pressure từ app trên macOS đích vẫn cần kiểm chứng.
- Overview tìm theo tên, định danh app hoặc PID, sắp xếp giảm dần theo CPU/footprint, xếp số liệu cũ và thiếu xuống cuối. Selection gắn với instance và không phụ thuộc bộ lọc. Giữ điều khiển bảng khi đổi layout rộng/compact. Hai layout và dữ liệu mẫu vẫn dùng chung đường hiển thị.
- Đơn vị CPU dựa trên từng logical core ở bảng và toàn máy ở thẻ CPU. Tooltip hiển thị đơn vị, nguồn và timestamp theo metric. Preview DEBUG có ví dụ CPU trên 100%, pressure, swap và các trạng thái chưa có dữ liệu.
- Phạm vi chốt cho lượt này là Overview và sampler. Inspector và Settings nằm trong backlog rộng hơn của `PLANS.md`. Gộp helper, Workloads và Force Quit thuộc M3.

### Checklist để người dùng tự kiểm chứng

- [x] Build Debug scheme `MacPulse` cho macOS arm64 bằng `xcodebuild`. Sản phẩm ở `/tmp/macpulse-m2-verify/Build/Products/Debug/MacPulse.app`.
- [ ] Mở Overview rộng và compact, kiểm tra card, tìm kiếm và sort ở kích thước compact.
- [ ] So CPU từng app với Activity Monitor trên cùng khoảng đo. Thử app một luồng và nhiều luồng, kiểm tra warm-up và số liệu trên 100%.
- [ ] Đối chiếu memory pressure và swap với Activity Monitor hoặc các nguồn sysctl tương ứng. Xác nhận swap 0 khi đọc thành công và nhãn đúng khi thiếu nguồn hoặc thiếu quyền.
- [ ] Thử sleep/wake, gián đoạn trên 15 giây và mở lại app đang chọn. Xác nhận không có spike qua gap, baseline cũ không đi theo instance mới và nhãn số liệu cũ giữ timestamp gốc.
- [ ] Trong lượt quét app chậm, kiểm tra timestamp của CPU/pressure tiếp tục cập nhật. Kiểm tra sắp xếp, lọc rồi bỏ lọc và selection khi giá trị refresh hoặc app thoát.

## 2026-12-21 · M1 — Đã triển khai xong

**Trạng thái:** Đã hoàn tất phần code trong phạm vi M1. Ảnh người dùng gửi thể hiện Overview compact có CPU toàn máy, RAM vật lý và bảng app có footprint. Lượt rà source và cập nhật tài liệu không build, chạy app hay chạy test. Người dùng sẽ tự kiểm chứng khi cần. Nhật ký triển khai ghi nhận `plutil -lint` cho project, `xmllint --noout` cho scheme và `swiftc -parse` để kiểm tra cú pháp Swift.

### Project và scheme

- Project: `MacPulse.xcodeproj/project.pbxproj` (objectVersion 77, `PBXFileSystemSynchronizedRootGroup` trỏ vào thư mục `MacPulse/`), một app target `MacPulse` (`com.apple.product-type.application`, ID `A1B2C3D40000000000000006`), sản phẩm `MacPulse.app`. Không có dependency, asset catalog hay test target.
- Scheme chia sẻ: `MacPulse.xcodeproj/xcshareddata/xcschemes/MacPulse.xcscheme` (Debug khi chạy, Release khi archive).
- Build settings chính: `PRODUCT_BUNDLE_IDENTIFIER = local.macpulse.app`, `MACOSX_DEPLOYMENT_TARGET = 26.0`, `SWIFT_VERSION = 6.0`, `SWIFT_STRICT_CONCURRENCY = complete`, `GENERATE_INFOPLIST_FILE = YES`, `ENABLE_APP_SANDBOX = NO`, `ENABLE_HARDENED_RUNTIME = YES`, `ENABLE_PREVIEWS = YES`, ký ad-hoc `CODE_SIGN_IDENTITY = "-"` / `CODE_SIGN_STYLE = Manual`.

### Phạm vi đã làm

- App macOS native SwiftUI + AppKit, một cửa sổ `Window("MacPulse", id: "main")`, mặc định 1240 × 820, kích thước tối thiểu 560 × 560; một pipeline lấy mẫu qua `.task` gắn vòng đời cửa sổ.
- Overview rộng (bề rộng ≥ 920 px): sidebar dọc (chỉ có Overview, không thêm mục nav inert), tiêu đề + pill trạng thái, hai thẻ CPU toàn máy và Bộ nhớ, bảng ứng dụng GUI (icon + tên, CPU, footprint), footnote footprint tiến trình chính.
- Overview compact (< 920 px): không có sidebar dọc, header ngang có pill trạng thái, hai thẻ CPU + Bộ nhớ cạnh nhau, metric phụ (logical cores, RAM vật lý, nguồn CPU, giờ cập nhật) xuống dòng dưới; bảng vẫn giữ icon/tên, CPU, footprint.
- Ứng dụng GUI: `NSWorkspace.shared.runningApplications` lọc `activationPolicy == .regular` và chưa terminated; tên/icon đọc từ `NSRunningApplication` (`localizedName`, `bundleIdentifier`, `executableURL?.lastPathComponent`, `icon`). Fallback tên: `localizedName` → tên executable → bundle ID → "Ứng dụng không tên". Icon render PNG 96 px, cache theo bundle ID (xóa cache của app đã thoát); thiếu icon dùng icon chung `app.dashed`.
- CPU toàn máy: `host_processor_info(PROCESSOR_CPU_LOAD_INFO)` trong `HostCPUSampler`, giải phóng buffer bằng `vm_deallocate`. Lần đọc đầu, đổi số logical core, counter giảm hoặc khoảng cách > 15 giây trả `unavailable(.warmingUp)` và lấy baseline mới; còn lại `100 * Δbusy / Δtotal`, kẹp 0…100, đơn vị `%`, nguồn `Mach host_processor_info`.
- Footprint: `proc_pid_rusage(RUSAGE_INFO_V0).ri_phys_footprint` của tiến trình chính, đơn vị `bytes`, nguồn `libproc proc_pid_rusage · RUSAGE_INFO_V0`; lỗi map `ESRCH` → `.processExited`, `EPERM`/`EACCES` → `.permissionDenied`, khác → `.readFailed`; `ri_proc_exit_abstime != 0` → `.processExited`.
- Danh tính instance: PID + start time (`PROC_PIDTBSDINFO`, `pbi_start_tvsec * 1_000_000 + pbi_start_tvusec`) + bundle ID; dùng làm `ForEach` id và selection. Selection xóa khi ID không còn trong snapshot; scroll giữ qua refresh nhờ id ổn định.
- Trạng thái thiếu: CPU chưa có mẫu → "Đang làm nóng"; thẻ Bộ nhớ → "Chưa có dữ liệu" (áp lực/swap chưa nối, chỉ hiển thị RAM vật lý thật từ `ProcessInfo`); CPU theo app luôn `unavailable(.notCollected)` → "Chưa có"; footprint thiếu → nhãn lý do. Không điền số giả trong đường chạy thật.
- Fixture và preview nằm trong `#if DEBUG` (`M1PreviewFixtures.swift`, `OverviewPreviews.swift`, `OverviewModel.preview(snapshot:)`), không khởi động vòng lấy mẫu thật.
- Không thêm dependency, nút inert, Workloads/Alerts/Settings, Force Quit, RPM hay lịch sử.

### Tệp đã tạo

- `MacPulse.xcodeproj/project.pbxproj`
- `MacPulse.xcodeproj/xcshareddata/xcschemes/MacPulse.xcscheme`
- `MacPulse/App/MacPulseApp.swift`
- `MacPulse/Domain/MetricReading.swift`, `AppUsage.swift`, `OverviewSnapshot.swift`, `M1PreviewFixtures.swift`
- `MacPulse/Collectors/HostCPUSampler.swift`, `ProcessFootprintReader.swift`, `RunningApplicationCatalog.swift`
- `MacPulse/Sampling/OverviewEngine.swift`, `OverviewModel.swift`
- `MacPulse/Features/Overview/OverviewLayout.swift`, `OverviewPalette.swift`, `OverviewFormat.swift`, `OverviewView.swift`, `MetricCards.swift`, `AppListSection.swift`, `OverviewPreviews.swift`

### Giả định

- Deployment target macOS 26.0 là giả định tạm (máy local macOS 27.3, Xcode 27.2, SDK 27.2); chưa xác minh trên macOS 26 hay OS khác.
- Palette dark-first nhưng theo appearance hệ thống (`@Environment(\.colorScheme)`), không ép dark; preview light chỉ để kiểm tra bảng màu.
- Footprint chỉ tính tiến trình chính; helper/app con chưa gộp (M3). CPU theo app, áp lực bộ nhớ/swap, lịch sử và các màn khác để M2–M4.
- Ngưỡng chuyển rộng/compact 920 px; kích thước tối thiểu cửa sổ 560 × 560. Chu kỳ refresh 2 giây; gap CPU > 15 giây coi như không liên tục.
- Chưa thêm menu bar, Force Quit, Workloads, Alerts, Settings hay nút inert.
- Ký ad-hoc `-`, tắt App Sandbox, bật Hardened Runtime để chạy cục bộ; chưa cấu hình Developer ID/notarization.

### Checklist để người dùng tự kiểm chứng

Giữ checklist dưới đây để người dùng dùng khi tự kiểm chứng. Chưa cần chạy lại ngay.

- [ ] `xcodebuild -project MacPulse.xcodeproj -scheme MacPulse -destination 'platform=macOS' build` — xác nhận project parse, Swift 6 strict concurrency compile sạch và link thành công.
- [ ] `xcodebuild -project MacPulse.xcodeproj -list` và `-showBuildSettings` — xác nhận scheme, bundle ID, deployment target, signing.
- [ ] Mở app: cửa sổ rộng ~1240 px có sidebar, 2 thẻ, bảng app thật (tên + icon), CPU toàn máy live sau lượt warm-up, footprint tiến trình chính, "Chưa có" cho CPU theo app và "Chưa có dữ liệu" cho Bộ nhớ.
- [ ] Thu cửa sổ xuống ~680 px: không còn sidebar dọc, header ngang, hai thẻ cạnh nhau, metric phụ xuống dưới, bảng còn icon/tên + CPU + footprint; resize qua lại giữ thông tin chính.
- [ ] Chọn một dòng, chờ nhiều lượt refresh: selection và vị trí scroll không nhảy; app thoát thì selection được xóa.
- [ ] Giao diện light/dark theo hệ thống; icon thiếu dùng icon chung; trạng thái warming-up/permissionDenied hiển thị đúng.
- [ ] Kiểm tra biên dịch thực tế cho `mach_task_self_`, `errno`, actor isolation của `OverviewModel`/`OverviewEngine`, `#Preview` và macro `@Observable`; ghi nhận kết quả compile khi tự kiểm chứng.

## 2026-12-21 · POC đo RPM hai quạt khi build và debug

Chạy lại fixture Xcode 27.2 + Chrome với bốn tab HTML cục bộ trên M1 Pro 32 GiB, macOS 27.3. Dùng iPhone 17 Simulator iOS 27.2 riêng. Clean build và incremental build thành công. LLDB attach, resume, xác nhận app đang chạy rồi detach. Bộ đo độc lập lấy CPU, memory pressure, swap và RPM mỗi 2 giây. Đọc `F0Ac`/`F1Ac` qua AppleSMC ở quyền người dùng thường. Cả hai quạt trả kết quả ở 99/99 mẫu.

| Pha | Thời lượng | Mẫu | Quạt 0 | Quạt 1 |
| --- | ---: | ---: | ---: | ---: |
| Clean build | 8,2 s | 4 | 0 RPM | 0 RPM |
| Incremental build | 1,9 s | 1 | 0 RPM | 0 RPM |
| Boot, cài và launch | 19,7 s | 9 | 0 RPM | 0 RPM |
| Debug, gồm thời gian attach/detach | 128,5 s | 65 | đỉnh 2.321 RPM | đỉnh 2.521 RPM |
| Recovery sau debug | 15,8 s | 8 | 0 RPM | 0 RPM |

- Cả hai quạt có RPM khác 0 ở 23/65 mẫu debug. Mẫu quay đầu tiên khoảng 54,2 giây sau mốc bắt đầu pha attach, mẫu quay cuối khoảng 98,3 giây. Đỉnh từng quạt tính riêng. Số liệu thuộc toàn máy, chưa tách được phần tải do riêng fixture debug.
- CPU toàn máy chạm 100% ở một số mẫu. Trung bình trượt cao nhất là 78,8%/90 giây và 67,7%/120 giây. Memory pressure chuyển từ normal sang warning, không ghi nhận critical; swap 0 MiB. Không đổi ngưỡng cảnh báo. Clean build ngắn và incremental build chỉ có một mẫu, nên kết luận về RPM lúc build giới hạn ở các mẫu đã thu.
- Đã xác minh đọc được RPM khác 0 trên máy này. AppleSMC là giao diện chưa được Apple tài liệu hóa cho mục đích này; kết quả chưa xác minh cho model hoặc phiên bản macOS khác. Fixture, trình đo và `fan-host.csv` ở `/tmp/macpulse-fan.17CxbTSK`. Đã dừng Chrome profile và Simulator của POC. Chỉ cập nhật tài liệu, chưa viết code MacPulse.

## 2026-12-21 · POC Xcode + Chrome + debug trên Simulator

**Kết luận:** Tạm giữ các ngưỡng hiện tại cho MVP. Lượt đo lại có các đỉnh CPU 100% lúc boot/launch, nhưng trung bình cửa sổ 90 giây và 120 giây vẫn dưới ngưỡng. Memory pressure giữ ở warning đủ lâu để hiện trên dashboard, chưa chạm critical. Đây là kết quả của một workflow mẫu trên một máy; chưa xác minh được hành vi ở tải kéo dài thực sự chạm ngưỡng nghiêm trọng.

### Môi trường và cách đo

- M1 Pro 10 logical cores, 32 GiB, cắm nguồn, macOS 27.3, Xcode 27.2 (27B52), Chrome 159.0.8154.112. Giữ nguyên Xcode, Chrome và một Simulator đã chạy trên máy. POC dùng thêm một iPhone 17 Simulator iOS 27.2 riêng và một profile Chrome riêng với bốn tab HTML cục bộ.
- Mở fixture SwiftUI tạm trong Xcode, chạy clean build và incremental build Debug bằng `xcodebuild`, cài fixture và dùng `simctl launch --wait-for-debugger` rồi LLDB attach/continue. Lượt đầu boot Simulator mới, lượt hai boot lại cùng thiết bị sau khi tắt. Cả hai lượt xác nhận app chạy dưới debugger. Ảnh Simulator xác nhận giao diện fixture; thao tác chạm thử chưa xác nhận thay đổi giao diện, nên số đo debug chủ yếu phản ánh runtime đang mở.
- Dùng Mach CPU ticks, `vm.swapusage` và `kern.memorystatus_vm_pressure_level` đọc với quyền thường. Lấy mẫu 2 giây theo đồng hồ monotonic và áp dụng cửa sổ trung bình CPU có trọng số thời gian. XNU xuất bitmask `1` normal, `2` warning và `4` critical qua sysctl này. Đây là nguồn đối chiếu trong POC, chưa xác minh dùng được trên các macOS đích của app. Footprint nhóm dùng `proc_pid_rusage`; phân nhóm theo executable path và gồm cả tiến trình có sẵn của người dùng. [Apple XNU pressure conversion](https://github.com/apple-oss-distributions/xnu/blob/main/bsd/kern/kern_memorystatus_notify.c)

### Kết quả

| Pha | Quan sát |
| --- | --- |
| Baseline trước profile Chrome và Simulator fixture | Khoảng 30 giây. CPU toàn máy p50 **18,1%**, p95 **23,6%**. Pressure normal, swap **0 MiB**. |
| Lượt đầu · Build | Clean build thành công khoảng **8,4 giây**, incremental build cũng thành công. Clean build có đỉnh CPU toàn máy **56,1%** ở sample hợp lệ; thời gian build ngắn hơn cửa sổ cảnh báo. |
| Lượt đầu · Boot nguội và debug | Từ boot đến sẵn sàng khoảng **35 giây**; LLDB giữ app chạy khoảng **145 giây**. Bộ lấy mẫu chung mất nhịp khoảng **86,6 giây** khi boot/launch. Delta CPU qua khoảng đó tương đương **94,1%** busy trung bình, nhưng không đủ bằng chứng về chuỗi mẫu liên tục để đánh giá ngưỡng. Loại khoảng trống này khỏi kết quả cảnh báo. |
| Lượt đầu · Footprint theo nhóm | Trung vị từ baseline sang debug lần lượt **Xcode 6,21 → 8,76 GiB**, **Chrome 5,42 → 5,59 GiB**, **Simulator 2,53 → 4,93 GiB**. Các tổng là ước tính theo họ tiến trình và bao gồm workload sẵn có. Không cộng các nhóm để suy lượng RAM vật lý duy nhất. |
| Lượt đo lại · CPU | Collector hệ thống chạy riêng, tách việc quét tiến trình. Có 93 sample 2 giây hợp lệ trong khoảng **189 giây** của lượt đo lại, không có khoảng trống trên 3,5 giây. Có đỉnh **100%** quanh boot/launch. CPU bận trung bình cao nhất **64,2%/90 giây** và **69,0%/120 giây** trên cả lượt. Riêng pha attached debug, các cực đại lần lượt là **63,8%** và **59,7%**. Không đạt mức hiển thị CPU cao trên dashboard hoặc cảnh báo nghiêm trọng. |
| Lượt đo lại · RAM | Pressure ở **warning khoảng 189 giây**, **0 giây critical** và peak swap **0 MiB**. `top` trong một cửa sổ debug báo khoảng **31 GiB RAM dùng**, trong đó khoảng **14 GiB compressor**, và **383–624 MiB unused**. Quy tắc sẽ hiện áp lực bộ nhớ trên dashboard, không phát cảnh báo nghiêm trọng. |

- POC kiểm tra ngưỡng bằng cách áp dụng lại quy tắc dự kiến lên chuỗi mẫu, chưa chạy code cảnh báo của MacPulse. Lượt đo lại bắt đầu khi pressure đã ở warning, nên đây là phép lặp workflow với trạng thái máy còn tải, chưa phải phép lặp từ baseline normal. Fixture nhỏ, tab cục bộ, chưa có dự án build lớn hoặc tải kéo dài chạm ngưỡng. Không thay ngưỡng hoặc suy ra nguyên nhân khó phản hồi từ kết quả này.
- Tài liệu này là thay đổi duy nhất trong workspace. Fixture, harness và log thô nằm trong thư mục tạm `/tmp/macpulse-poc.fYnI0vRk`; không tạo app target hay code MacPulse. Dữ liệu chính là `samples.csv`, `host.csv`, các mốc `markers.tsv`/`repeat-markers.tsv` và log LLDB. Đã dừng sampler, Chrome profile và Simulator của POC; workspace fixture có thể vẫn hiện trong Xcode. Simulator đã boot từ trước vẫn đang chạy.

## Điều chỉnh ngưỡng cảnh báo nghiêm trọng

- Theo ưu tiên cảnh báo khi máy gần hết tài nguyên, dùng CPU idle còn tối đa 20% trong 90 giây để hiện tải cao trên dashboard. Nâng ngưỡng phát cảnh báo mặc định lên CPU idle còn tối đa 10% trong 120 giây.
- Memory pressure warning kéo dài 60 giây chỉ hiện trên dashboard. Cảnh báo mặc định khi critical kéo dài 60 giây. RAM trống không dùng làm điều kiện cảnh báo.
- Đây là ngưỡng POC chưa kiểm chứng. Chỉ cập nhật tài liệu, chưa sửa hoặc chạy app.

## Nghiên cứu bổ sung · Xcode, Chrome, debug và máy ảo

- Đối chiếu tài liệu Apple về CPU, memory pressure, build timing, Simulator và Virtualization, tài liệu Chrome DevTools, Android Studio và Docker Desktop. Các mức hệ thống Android và budget Docker là thông số cấu hình, chưa phải mức sử dụng quan sát được của workflow.
- Điều chỉnh đề xuất cảnh báo: dùng tải và pressure toàn máy làm điều kiện, đính kèm nhóm đóng góp và mức bao phủ. Giữ 30% CPU làm ứng viên theo dõi app có opt-in. Bỏ điều kiện một app phải vượt 25% RAM để cảnh báo áp lực do nhiều app cộng lại.
- Thêm ma trận POC Xcode + Chrome từ idle, build, debug Simulator đến thêm emulator/guest VM. Chưa chạy workload thực tế hoặc có số đo cho các biến thể này. Chỉ cập nhật tài liệu.

## 2026-12-21 · Điều chỉnh trọng tâm MVP

- Yêu cầu mới ưu tiên bảng xếp hạng IDE/app theo CPU và RAM, xem tiến trình đóng góp và cảnh báo khi tải cao. Đưa cảnh báo vào P0. Chuyển đĩa/mạng và chi tiết CPU từng core sang P1 theo giả định thu hẹp MVP.
- Đề xuất chuẩn hóa CPU theo logical cores, RAM theo RAM vật lý, kết hợp thời lượng và pressure cho RAM. Ghi ngưỡng thử trong [PLANS.md](PLANS.md) để hiệu chỉnh qua POC. Chưa có số liệu xác nhận ngưỡng hay quyết định bật thông báo nền.
- Chỉ sửa tài liệu. App target và M0 vẫn chưa bắt đầu.

## 2026-12-21 · Nghiên cứu ban đầu và lập kế hoạch

**Trạng thái:** Bản kế hoạch sẵn sàng để review. M0 vẫn đang chờ bắt đầu. Lượt này chỉ tạo ba tài liệu Markdown, chưa tạo repo Git, app target, dependency, source app hay build. Kiểm tra bằng lệnh hệ thống và probe Python chạy trong bộ nhớ ở quyền người dùng thường.

- Đọc toàn bộ 253 dòng, 15 mục của [bản ý tưởng v1.0](</Users/tranminhtien/Desktop/MacPulse_Project_Idea_v1.0.md>). Dùng tài liệu để hiểu mục tiêu và các phương án. Scope hiện tại theo yêu cầu trực tiếp của người dùng.
- Trong workspace `ChatGPT`, không phát hiện repo MacPulse hiện có. Tạo thư mục con `MacPulse/` riêng để lưu [AGENTS.md](AGENTS.md), [PLANS.md](PLANS.md) và tài liệu này.
- Máy local: MacBookPro18,3, Apple M1 Pro, arm64, 32 GiB RAM. macOS 27.3 (26C62), Xcode 27.2 (27B52), Swift 6.4.2, macOS SDK 27.2. Đây là môi trường quan sát, chưa có kết quả cho OS khác.

### Quan sát có thể tái lập

| Kiểm tra | Kết quả local | Kiểm chứng tiếp theo |
| --- | --- | --- |
| Mach CPU | Hai lần gọi `host_processor_info(PROCESSOR_CPU_LOAD_INFO)` cách khoảng 1,1 giây trả 10/10 logical cores có delta dương. Đọc/tính tổng tick và giải phóng buffer thành công. | So với reference cùng cửa sổ trên idle, tải có kiểm soát và sleep/wake; lặp từ app Release. |
| Process visibility | Một lần `proc_listallpids` trả 966 PID dương. Đọc đầy đủ BSD info và rusage cho 755, rusage bị từ chối vì quyền ở 211. Self và process con cùng user có start time và footprint dương. PID 1 trả `EPERM` cho BSD info và rusage. | Đo coverage theo nhóm mục tiêu thay vì lấy tỷ lệ toàn máy làm SLA. Test churn, PID reuse, process protected và signed build. |
| Đơn vị CPU process | Với vòng lặp một luồng cỡ 1,5 giây, chia raw `ri_user_time + ri_system_time` delta cho wall ns chỉ khoảng 2,40%. Quy đổi bằng Mach timebase `125/3` cho 99,81%, khớp với process CPU clock trong lần chạy này. `PROC_PIDTASKINFO` cũng trả delta dạng tick trong kiểm tra riêng. | Lặp các cửa sổ một/nhiều worker, đo process khác và kiểm tra target OS thấp nhất; thêm test riêng cho timebase. [Apple timebase](https://developer.apple.com/documentation/apple-silicon/addressing-architectural-differences-in-your-macos-code) · [XNU recount test](https://github.com/apple-oss-distributions/xnu/blob/main/tests/recount/recount_perf_tests.c) |
| RAM, swap, pressure | `vm_stat` báo page size 16.384 bytes; `sysctl hw.memsize vm.swapusage` đọc được, sample swap used là 0. SDK có `HOST_VM_INFO64` và dispatch pressure masks. | Thu trực tiếp VM snapshot, chốt định nghĩa các vùng, kiểm tra sự kiện pressure và trạng thái lúc cold start, so sánh Activity Monitor. |
| Disk | `df -k /System/Volumes/Data` và `iostat` trả dữ liệu. `ioreg -a -r -c IOBlockStorageDriver -d 1` tìm thấy 13 instances có bộ đếm integer read/write bytes, bao gồm tập thiết bị cần phân loại. | Xác nhận mapping ổ vật lý, dedupe driver/media, counter tăng theo workload kiểm soát, rút ổ và ký app. Con số instances không phải số ổ vật lý. |
| Network | `netstat -ibn` có các dòng link và dùng được làm comparator, SDK khai báo `if_msghdr2`. | Đọc direct 64-bit counters và so delta trên interface chọn. Test VPN, interface reconnect và dữ liệu reset. |
| Developer roots | Đọc Info.plist local cho Xcode `com.apple.dt.Xcode` và VS Code `com.microsoft.VSCode`. `codex` và `opencode` đều có trên PATH. | Chưa xác nhận bundle/runtime thực tế của Simulator và cây process của bất kỳ adapter. Kiểm tra cài đặt và workflow của cả bốn tool trong M0. |

Nguồn kỹ thuật, quyết định P0/P1/P2 và ứng viên dependency nằm trong [PLANS.md](PLANS.md). Mọi kết quả trên là quan sát trên một máy và không đại diện cho benchmark hoặc tương thích chính thức.

### Quyết định tạm thời

| Nội dung | Trạng thái | Điều kiện xác nhận |
| --- | --- | --- |
| POC trước UI | Đề xuất | Người dùng cho phép bắt đầu POC. |
| Swift 6, SwiftUI/AppKit và sampling pipeline dùng chung | Đề xuất | Chốt sau khi kiểm tra importer, quyền runtime, hiệu năng và UI basic ở M0/M1. |
| arm64, dùng M1 Pro làm máy đầu tiên; min macOS 26+ dự kiến | Đề xuất | Kiểm tra OS đích thật và thông qua trước khi thiết lập deployment target. |
| Codex CLI adapter đầu tiên; OpenCode dự phòng | Đề xuất | So root detection/child attribution bằng metadata tối thiểu. |
| Lịch sử RAM 60s/5m và SQLite opt-in trong MVP; menu bar tùy hiệu năng | Đề xuất | Chốt quota và retention sau benchmark. |
| MIT và Developer ID DMG; Homebrew sau | Đề xuất | User duyệt tên/license và xác nhận signing/phân phối nếu đến beta. |

### Backlog theo thứ tự thực hiện

- [x] Đọc brief, kiểm kê workspace và toolchain.
- [x] Đối chiếu SDK, tài liệu Apple, license ứng viên và smoke probe local cho API rủi ro cao.
- [x] Tạo tài liệu kế hoạch, phạm vi, tiêu chí nghiệm thu và hướng dẫn duy trì context.
- [x] M0 · Chạy POC ngưỡng CPU/RAM cho Xcode + Chrome + debug trên Simulator. Đối chiếu warning/critical và chạy lại với collector hệ thống tách riêng.
- [ ] M0 · Mở rộng POC sang build/indexing lớn kéo dài, xác minh coverage của bốn adapter và kiểm tra pressure provider trên macOS đích. Đo ca có tải nghiêm trọng nếu xuất hiện tự nhiên.
- [ ] M0 · Chốt deployment target và fallback P0 theo bằng chứng. Xác định thiết bị/OS beta có thể dùng.
- [ ] M1–M3 · App target, slice live, providers còn lại, công cụ tìm kiếm/sắp xếp và workload grouping.
- [ ] M4 · Cảnh báo CPU/RAM, history opt-in, benchmark, quyết định menu bar và thông báo nền.
- [ ] M5 · Beta acceptance, quy trình phân phối và xác minh build đã ký khi có điều kiện.

Mỗi lượt tiếp theo thêm ngày, mục công việc, kết quả/giới hạn kiểm tra, quyết định mới và hành động còn lại. Cập nhật `PLANS.md` khi scope hoặc tiêu chí nghiệm thu thay đổi.
