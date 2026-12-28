# Hẹn giờ (TimerCore, TimerFeature)

Sổ của module **Timer**. Đọc `Modules/README.md` trước: luật ranh giới và quy trình sửa lỗi.

## Vai trò

Trang Hẹn giờ: tối đa bốn bộ đếm ngược có nhãn, mốc đặt sẵn, đếm cạnh notch khi đóng, báo hết giờ có âm thanh, widget Hẹn giờ của Tổng quan.

## Target và thư mục

- `TimerCore` — `Modules/Timer/Core/`
- `TimerFeature` — `Modules/Timer/Feature/`

## Phụ thuộc và ai dùng

- Dùng: `TimerFeature` dùng `TimerCore`, `NotchShell`, `NotchCore`.
- Được dùng bởi: App (`TimerController`).

## Giao diện công khai

Những gì app gọi (hàm `public` của controller; các kiểu `public` khác xem trong mã):

- `TimerController.init(settings: TimerSettings, notch: NotchController)`
- `TimerController.makeOverviewTile() -> AnyView`
- `TimerController.makePage() -> NotchPage`
- `TimerController.makeSettingsSection() -> AnyView`
- `TimerController.start(seconds: TimeInterval)`
- `restoreCountdowns()`: lấy lại các bộ đếm của lần chạy trước; app gọi một lần khi notch đã hiện.

## Ghi chú cho người sửa

- Không có.

## Dữ liệu lưu

- UserDefaults `timer.presets`, `timer.minutes`, `timer.seconds`, `timer.label`, `timer.sound` (`TimerSettingsStore`). Bộ đếm đang chạy chỉ nằm trong bộ nhớ.
- UserDefaults `timer.board`: các bộ đếm đang chạy hay tạm dừng (JSON), ghi khi có thay đổi, bỏ khi không còn bộ nào.

## Quyền hệ thống

Không cần quyền.

## Test

- Chạy: `Scripts/test-module.sh Timer`, rồi `Scripts/test.sh`.
- Bộ test: `Modules/Timer/Tests/Core/`, `Modules/Timer/Tests/Feature/`

## Tệp

- `Modules/Timer/Core/CountdownTimer.swift` — A single countdown.
- `Modules/Timer/Core/TimerBoard.swift` — The countdowns under way, each with what it is for.
- `Modules/Timer/Core/TimerFormat.swift`
- `Modules/Timer/Core/TimerSettingsStore.swift` — Reads and writes the timer settings.
- `Modules/Timer/Feature/TimerController.swift` — State the timer page renders from.
- `Modules/Timer/Feature/RestingCountdownViews.swift` — Vòng và giờ còn lại cạnh notch đóng; tự cập nhật theo `TimerViewModel`.
- `Modules/Timer/Feature/TimerPageView.swift` — The timer page of the notch: the choice of a length, one countdown writ large, or several side by side.
- `Modules/Timer/Feature/TimerSettings.swift` — Observable timer settings; every change is written through to the store.
- `Modules/Timer/Feature/TimerSettingsSection.swift` — The timer's line in Settings › Notices.
- `Modules/Timer/Feature/TimerWidget.swift` — The countdowns as a widget of the overview.

## Lỗi và giới hạn đã biết

- Hẹn giờ: tối đa bốn bộ đếm cùng lúc; khi app đang đóng thì hết giờ không có chuông, lần mở sau mới báo (quá một giờ thì thôi); phím tắt trên trang chỉ tác động bộ đầu tiên.
- Chữ số cạnh notch đóng đổi tại chỗ, không lăn (lăn tốn khoảng 20–30% CPU ở bản debug suốt lúc đếm). Trên trang đang mở chữ số vẫn lăn (D6).

## Nhật ký sửa lỗi

Mỗi dòng: ngày — lỗi hoặc thay đổi — test đã thêm — commit.

- 2026-10-26 — tái cấu trúc theo module (nhánh `refactor/feature-modules`): widget dùng `WidgetSize`, `WidgetAlert`.
- 2026-11-16 — bộ đếm đang chạy nằm cạnh notch dưới dạng thứ nằm yên (`setRestingActivity`, id `timer`) thay cho hoạt động gửi lại mỗi giây, để chọn được giữa nó và nhạc hoặc gộp cả hai — thử tay.
- 2026-11-16 — trang Hẹn giờ có cỡ riêng 480 × 200: hẹp hơn tờ thường, giữ chiều cao vì mặt đồng hồ được giữ (D5 không duyệt) — thử tay bằng ảnh chụp.
- 2026-11-16 — giờ đếm ngược trên trang và cạnh notch lăn chữ số theo chiều đếm (D6) — thử tay bằng ảnh chụp.
- 2026-11-16 — hết giờ: chuông cam lắc, kèm nhãn của bộ hẹn giờ nếu có, không thì vòng đầy — thử tay.
- 2026-12-28 — bộ đếm mất khi app mở lại. Sửa: giữ trong `timer.board` — `TimerBoardLifeTests`, `TimerControllerTests`.
- 2026-12-28 — bộ thứ năm chỉ kêu bíp, bộ đã xong vẫn chiếm chỗ. Sửa: bộ xong trước nhường chỗ, trang ghi rõ tối đa bốn — `TimerBoardLifeTests`, `TimerControllerTests`.
- 2026-12-28 — hoạt động cạnh notch được giao lại mỗi giây khi hẹn giờ chạy. Sửa: giao một lần, hai bên tự cập nhật (CPU không đổi đáng kể, xem mục giới hạn) — `TimerControllerTests`.
- 2026-12-28 — hẹn giờ đang chạy tốn khoảng 20–30% CPU (bản debug) vì chữ số cạnh notch lăn mỗi giây. Sửa: ở đó chữ số đổi tại chỗ; còn khoảng 2–3%, kể cả khi trang Hẹn giờ nằm sau notch đóng — đo tay bằng bản thử.
