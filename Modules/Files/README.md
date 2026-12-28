# Tệp (FilesCore, FilesFeature)

Sổ của module **Files**. Đọc `Modules/README.md` trước: luật ranh giới và quy trình sửa lỗi.

## Vai trò

Trang Tệp: thả tệp lên notch để đổi định dạng ảnh, thu nhỏ, nén, gộp PDF, gửi AirDrop; kéo kết quả ra ngoài, Xem nhanh.

## Target và thư mục

- `FilesCore` — `Modules/Files/Core/`
- `FilesFeature` — `Modules/Files/Feature/`

## Phụ thuộc và ai dùng

- Dùng: `FilesFeature` dùng `FilesCore`, `NotchShell`.
- Được dùng bởi: App (`FilesController`; `NotchController.onFileDrag` mở trang Tệp khi đang kéo tệp).

## Giao diện công khai

Những gì app gọi (hàm `public` của controller; các kiểu `public` khác xem trong mã):

- `FilesController.init()`
- `FilesController.makePage() -> NotchPage`
- `FilesController.showDropTargets()`
- `FilesController.filesAreBeingDragged()`
- `FilesController.add(_ urls: [URL])`
- `FilesController.run(actionNamed name: String)`

## Ghi chú cho người sửa

- Không có.

## Dữ liệu lưu

- Kết quả ghi cạnh tệp gốc (tên có số khi trùng), qua tệp tạm `.partial`. Danh sách tệp chỉ nằm trong bộ nhớ.

## Quyền hệ thống

Không cần quyền.

## Test

- Chạy: `Scripts/test-module.sh Files`, rồi `Scripts/test.sh`.
- Bộ test: `Modules/Files/Tests/Core/`, `Modules/Files/Tests/Feature/`

## Tệp

- `Modules/Files/Core/FileActions.swift` — The image formats files can be converted to.
- `Modules/Files/Core/FileDropTile.swift` — The actions shown as places to drop while files are dragged over the Files page: letting go over one adds the files and does it at once.
- `Modules/Files/Feature/FilesController.swift` — State the Files page renders from.
- `Modules/Files/Core/Downloads.swift` — Các tệp đang tải vào thư mục Tải về, gộp thành một vòng tiến độ và nhãn (`DownloadTally`).
- `Modules/Files/Feature/DownloadsController.swift` — Theo dõi tiến độ tải mà trình duyệt công bố (`Progress.addSubscriber`), đặt vòng tiến độ cạnh notch, báo một dòng khi tải xong.

## Lỗi và giới hạn đã biết

- Trang Tệp chỉ xử lý ảnh; tệp loại khác chỉ gửi được AirDrop. Danh sách tệp mất khi thoát app. Chưa chọn được mức nén hay kích thước tuỳ ý.
- Đổi định dạng và thu nhỏ không giữ siêu dữ liệu của ảnh gốc (EXIF, vị trí chụp); ảnh xoay theo EXIF được ghi lại theo chiều đứng đúng.
- Khi giữ nút chuột, app theo dõi vị trí con trỏ 15 lần mỗi giây để nhận ra tệp đang được kéo tới notch.
- Kéo tệp: nếu vẫn đẩy tệp lên sát mép trên màn hình thì macOS vẫn có thể bật Mission Control; app không tắt được hành vi đó của hệ thống, chỉ mở notch sớm để không cần lên tới mép. Vùng mở sớm cũng có nghĩa notch sẽ mở khi kéo tệp ngang qua ngay dưới notch để tới chỗ khác.

## Nhật ký sửa lỗi

Mỗi dòng: ngày — lỗi hoặc thay đổi — test đã thêm — commit.

- Chưa có.
- 2026-11-16 — hàng tệp mờ ở mép còn nội dung — thử tay bằng ảnh chụp.
- 2026-11-16 — N4: tiến độ tải xuống vào thư mục Tải về cạnh notch đóng (vòng và phần trăm, nhiều tệp thì kèm số tệp), xong thì báo một dòng "Đã tải xong" (`DownloadTally`, `DownloadsController` theo `Progress.addSubscriber`, không đọc tệp) — `DownloadsTests`, thử bằng một chương trình nhỏ công bố tiến độ giả. Chưa làm: kéo tệp vừa tải ra từ notch.
- 2026-11-16 — đang tải: khay xanh và vòng tiến độ, không số; tải xong: khay xanh và tên tệp — thử tay bằng tiến độ giả.
- 2026-11-17 — thêm `DownloadsController.isDownloading` cho giữ máy thức "đến khi tải xong".
- 2026-12-27 — thả tệp vào ô AirDrop, đổi cỡ, nén, PDF thì cả các tệp giữ trên trang từ trước cũng bị gửi hay bị đổi. Sửa: chỉ làm với tệp vừa thả; tệp không hợp thao tác thì trang nói rõ — `DropOnTileTests` (bộ test mới `FilesFeatureTests`).
- 2026-12-28 — ảnh lớn được mở nguyên cỡ trên luồng giao diện để vẽ thẻ nhỏ. Sửa: bản thu nhỏ 320 điểm ảnh, làm ở nền, trong lúc chờ hiện biểu tượng tệp — `FileThumbnailTests`.
