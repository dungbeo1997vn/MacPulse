# MacPulse — trạng thái và bằng chứng

## Bàn giao triển khai cho OpenCode

- Đã chuẩn bị [lộ trình triển khai](OPENCODE.md) và [prompt theo từng mốc](OPENCODE_PROMPTS.md). POC ban đầu đủ để bắt đầu M1 theo quyết định của người dùng. M1 đã triển khai xong với project `MacPulse.xcodeproj`, scheme `MacPulse` và mã nguồn trong `MacPulse/`. Người dùng sẽ tự kiểm chứng khi cần.
- Figma có Overview rộng, Overview compact và hai mockup Force Quit. Prototype đã nối compact → menu → xác nhận; bản rộng dùng làm mẫu tĩnh. Việc này không chặn triển khai.

- Người dùng đồng ý kết thúc POC ban đầu. Đã khảo sát tính năng liên quan và thêm đề xuất xem chi tiết đợt tải cao vào kế hoạch. Việc triển khai app và những kiểm chứng sâu hơn nằm ở các mốc tương ứng.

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
