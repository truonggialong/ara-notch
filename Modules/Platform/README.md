# Nền tảng (NotchCore, NotchShell)

Sổ của module **Platform**. Đọc `Modules/README.md` trước: luật ranh giới và quy trình sửa lỗi.

## Vai trò

Khung notch dùng chung cho mọi tính năng: hình notch, mở và đóng theo con trỏ, trang và hàng tab, hoạt động hai bên notch (live activity), biển thông báo, nhiều màn hình, cỡ hiển thị, phím tắt toàn cục, cài đặt của khung, và bộ thiết kế `Design/` (màu, chữ, nút, thẻ, widget, chọn ngày giờ, icon). Không biết tính năng nào cụ thể.

## Target và thư mục

- `NotchCore` — `Modules/Platform/NotchCore/`
- `NotchShell` — `Modules/Platform/NotchShell/`

## Phụ thuộc và ai dùng

- Dùng: Chỉ framework hệ thống; `NotchShell` dùng `NotchCore`.
- Được dùng bởi: Mọi `<X>Feature` và app `AraNotch`.

## Giao diện công khai

Những gì app gọi (hàm `public` của controller; các kiểu `public` khác xem trong mã):

- `NotchController.var onOpenSettings: (() -> Void)?`
- `NotchController.var geometry: NotchGeometry?`
- `NotchController.let settings: ShellSettings`
- `NotchController.var isOpenPublisher: AnyPublisher<Bool, Never>`
- `NotchController.var isKeyWindow: Bool`
- `NotchController.var selectedPageID: String?`
- `NotchController.var pageChrome: CGFloat`
- `NotchController.var selectedPagePublisher: AnyPublisher<String?, Never>`
- `NotchController.owns(_ window: NSWindow?) -> Bool`
- `NotchController.let shortcuts: ShortcutCenter`
- `NotchController.var isHiddenByUser = false`
- `NotchController.init(settings: ShellSettings, shortcuts: ShortcutCenter? = nil, leadingPageID: String? = nil)`
- `NotchController.var onFileDrag: (() -> Void)?`
- `NotchController.register(page: NotchPage)`
- `NotchController.var allPages: [PageDescriptor]`
- `NotchController.isPageHidden(id: String) -> Bool`
- `NotchController.setPageHidden(_ isHidden: Bool, id: String)`
- `NotchController.movePage(id: String, by offset: Int)`
- `NotchController.start()`
- `NotchController.open()`
- `NotchController.toggleOpen()`
- `NotchController.focusTextField()`
- `NotchController.toggleHidden()`
- `NotchController.close()`
- `NotchController.setKeepsOpen(_ keeps: Bool, forPage id: String)`
- `NotchController.setBeingEdited(_ isEdited: Bool, forPage id: String)`
- `NotchController.releaseKeyboardFocus()`
- `NotchController.setSheetHeight(_ height: CGFloat?, forPage id: String)`
- `NotchController.selectPage(id: String)`
- `NotchController.present(_ activity: NotchLiveActivity)`
- `NotchController.dismissActivity(id: String)`
- `NotchController.setRestingActivity(_ activity: NotchLiveActivity?, id: String)`
- `NotchController.var treatsDisplaysAsNotchless = false`

- `NSAlert.runInFrontOfNotch()` — hỏi bằng hộp đứng trước notch.
- `NotchController.report(_:)` với `NotchProblem(id:mark:title:reason:step:)`: nói một việc không làm được, ở chân trang khi notch mở, hoặc thành biển khi notch đóng. Mỗi dòng dài tối đa 170 điểm; câu chữ đặt khoá `problem.*` để `NotchProblemWordingTests` đo. Tính năng không giữ notch thì có `onProblem` cho app nối.
- `AccessibilityPermission.shared` (`isGranted`, `openSettings()`), `UnsavedChangesGuard` (đặt làm `delegate` của cửa sổ và tự giữ lại, `closeAll(_:)` khi thoát app).
- `AraType.smallest` (9): cỡ chữ nhỏ nhất; `SmallestTypeTests` báo lỗi khi có chỗ nhỏ hơn.

## Ghi chú cho người sửa

- **Ngoại lệ có chủ ý:** `ShortcutAction` (danh mục phím tắt toàn cục, có tên hành động của Clipboard, Translate, Capture) nằm ở đây, vì việc kiểm tra trùng phím cần thấy mọi phím. Thêm một phím tắt toàn cục mới cho tính năng = thêm một case ở đây; đó là thay đổi giao diện công khai của nền tảng, phải báo trước.
- `NotchController` là đầu mối mà tính năng dùng: `register(page:)`, `present(_:)`, `setRestingActivity`, `setSheetHeight`, `setKeepsOpen`, `setBeingEdited`, `shortcuts`.
- Hoạt động bên notch có thể có một dải dưới camera (`NotchLiveActivity.setBottom(height:hoveredHeight:_:)`): notch đóng nhô xuống thêm chừng ấy, vì chỗ camera không có điểm ảnh. Với `keepsSides = true`, hai cánh và dải đó là của hoạt động: rê chuột vào đó notch không mở, panel nhận chuột để view của hoạt động tự xử lý bấm và kéo, view đọc `\.notchActivityIsHovered`; rê vào giữa (chỗ camera) thì mở như thường. Vùng tính trong `NotchActivityZones` (NotchCore).
- Notch mở (2026-11-16, theo Vorssaint): không còn hàng tab. Dải cạnh camera chứa tên trang bên trái (`NotchPage.bandLeading` thay được) và nút riêng của trang bên phải (`headerAccessory`). Quanh notch có các nút tròn (`OrbitLayout`, lưu ở `shell.orbitSlots`), vẽ trong `NotchChrome.swift`; cửa sổ notch rộng hơn notch một khoảng `OrbitLayout.windowMargin` cho nút và độ nảy của lò xo, và vùng chuột của notch mở gồm cả nút (`NotchGeometry.openHitRect(size:reach:)`). Bấm một nút tròn thì notch chờ con trỏ quay lại (`stateMachine.hold()`), vì notch có thể đổi cỡ dưới nút vừa bấm.
- Mỗi trang có thể có cỡ riêng (`NotchPage.sheetSize`, tính bằng `PageSize.open`); trang không nói gì vẫn mở 640 × 200 trên tờ gốc. Lưới "Mọi trang" (`NotchExploreGrid`) có phím ⌥⌘ + chữ cái (`ExploreKeys`) khi notch giữ bàn phím.
- Thứ nằm cạnh notch đóng: người dùng chọn một thứ hoặc "Cả hai" trong lưới "Mọi trang" (`RestingSelection`, lưu ở `shell.restingChoice`); khi gộp, thứ phụ nằm bên trái camera, thứ chính bên phải, và dải dưới camera của thứ chính bị bỏ. Hai cánh rộng vừa nội dung (`ActivityWings`, đo bằng `sideMeasure` trong `NotchRootView`).
- Nền notch mở: Đen, Kính tối (mặc định) hoặc Liquid Glass (`NotchMaterial`, `shell.material`); dải cạnh camera luôn đen; Giảm trong suốt thì đen. Hình notch che nội dung phải là `outline` (luôn đặc), không phải `shape` (trong suốt khi nền kính), nếu không nội dung tàng hình.
- Lò xo: mở nảy (0,44 s, độ nảy 0,25), đóng không nảy (0,30 s) (`NotchMotion`).
- Bộ widget dùng chung: `WidgetSize`, `WidgetAlert`, `WidgetMeasure`, `WidgetPalette` (`NotchCore`), `AraWidget` và `\.araTileSize` (`NotchShell/Design`).

## Dữ liệu lưu

- UserDefaults `shell.*`: `openOnHover`, `hoverDelay`, `hapticsEnabled`, `pageOrder`, `hiddenPages`, `startPage`, `hidesFromCapture`, `swipeToOpen`, `swipeSensitivity`, `interactionPadding`, `displayMode`, `hidesInFullScreen`, `pillStyle`, `notchSize`, `appearance`, `hasSeenWelcome`, `material`, `orbitSlots`, `restingChoice` (`ShellSettingsStore`).
- UserDefaults `shortcut.<action>` cho từng `ShortcutAction` (`ShortcutStore`); hàng phím số lưu ở khoá do tính năng khai báo (`NumberRow.storageKey`).
- Khoá cũ chỉ còn để dọn hoặc chuyển dữ liệu: `recentNames.event|reminder|timer` và `calendar.pageSize` bị xoá mỗi lần mở app (`RetiredSettings` trong `Pickers.swift`); `clipboard.panelAppearance` vẫn được đọc làm giá trị dự phòng khi chưa có `shell.appearance` (`ShellSettingsStore.appearance`).

## Quyền hệ thống

Không cần quyền nào. `PointerMonitor` theo dõi chuột toàn cục không cần quyền; phím tắt toàn cục dùng Carbon hot key, không cần quyền.

## Test

- Chạy: `Scripts/test-module.sh Platform`, rồi `Scripts/test.sh`.
- Bộ test: `Modules/Platform/Tests/NotchCore/`, `Modules/Platform/Tests/NotchShell/`

## Tệp

- `Modules/Platform/NotchCore/AppAppearanceAndSearch.swift` — The look of the app's windows.
- `Modules/Platform/NotchCore/AppLanguage.swift` — The language the app speaks: the Mac's, or one chosen for this app alone.
- `Modules/Platform/NotchCore/AppUpdate.swift` — The rules of the app's updates that need no updater to state: when it runs, which feed it may be pointed at by hand, and how releases are named where they are published.
- `Modules/Platform/NotchCore/DisplayChooser.swift` — Which display the notch lives on when several are connected.
- `Modules/Platform/NotchCore/FullScreenRule.swift` — When an app is full screen on a display (a video, a presentation), the notch on that display gets out of the way; a notice still drops out of it for its few seconds.
- `Modules/Platform/NotchCore/LiveActivityQueue.swift` — A request to show something beside the closed notch for a while.
- `Modules/Platform/NotchCore/NotchActivityZones.swift` — Where the pointer is on a closed notch showing an activity that keeps its sides for itself: the middle opens the notch, the sides and the strip under it are the activity's.
- `Modules/Platform/NotchCore/NotchDropLayout.swift` — A notice that drops out of the closed notch: the notch grows downwards into a sign, one piece with it, instead of showing something on either side.
- `Modules/Platform/NotchCore/NotchLayoutModel.swift` — Nền notch, lò xo, nút tròn, cỡ trang, cánh notch, lựa chọn thứ cạnh notch, phím lưới trang.
- `Modules/Platform/NotchCore/NotchGeometry.swift` — How the notch is drawn on a display that has no hardware notch.
- `Modules/Platform/NotchCore/NotchStateMachine.swift` — Decides when the notch opens and closes.
- `Modules/Platform/NotchCore/PageRegistry.swift` — Identity and tab appearance of one notch page.
- `Modules/Platform/NotchCore/Pickers.swift` — The geometry of the clock face a time is chosen on.
- `Modules/Platform/NotchCore/ScreenDescriptor.swift` — Plain measurements of one display, in global coordinates with a bottom-left origin.
- `Modules/Platform/NotchCore/ShellSettingsStore.swift` — Reads and writes the shell's settings.
- `Modules/Platform/NotchCore/Shortcuts.swift` — The modifier keys of a shortcut.
- `Modules/Platform/NotchCore/SwipeAccumulator.swift` — Turns the scroll deltas of one trackpad gesture into at most one page switch.
- `Modules/Platform/NotchCore/ThemePalette.swift` — A colour of the theme, as plain numbers, so the palette can be checked without drawing.
- `Modules/Platform/NotchCore/TooltipAndKeys.swift` — Where a tooltip goes on screen, in AppKit's coordinates (y grows upwards).
- `Modules/Platform/NotchCore/UninstallPlan.swift` — What taking AraNotch off a Mac removes, besides the app itself: its hooks and status line are taken out of Claude Code's settings (which are changed, never removed), the caches go, and with them, when the user asks, the clipboard history, the agent data and the settings.
- `Modules/Platform/NotchCore/VerticalSwipeDetector.swift` — How far two fingers must travel for a swipe to count.
- `Modules/Platform/NotchCore/WidgetAlert.swift` — When a widget turns from its own colour to the alert orange: something wants the user soon.
- `Modules/Platform/NotchCore/WidgetMeasure.swift` — How much of a widget's bars to fill.
- `Modules/Platform/NotchCore/WidgetPalette.swift` — The colours of the overview's widgets: dark cards on the black notch, in every appearance, with each feature's colour made brighter so it stands out, and one orange for what wants the user now.
- `Modules/Platform/NotchCore/WidgetSize.swift` — How big a widget is drawn, in cells of the grid it stands on: small is one cell, wide two side by side, large two by two.
- `Modules/Platform/NotchShell/Design/AraControls.swift` — Whether the pointer is over a control.
- `Modules/Platform/NotchShell/Design/AraGlyph.swift` — The app's own drawings, for the places that give it a face: the tabs of the notch and the menu bar.
- `Modules/Platform/NotchShell/Design/AraIcon.swift` — The app's icons, by what they mean.
- `Modules/Platform/NotchShell/Design/AraMomentPicker.swift` — What the floating picker is choosing.
- `Modules/Platform/NotchShell/Design/AraPalette.swift` — One of the colours mixed in beside the black, the white and the orange: each page of the notch has one, and so has each kind of clip.
- `Modules/Platform/NotchShell/Design/AraPaper.swift` — A small caption: what the things under or beside it are.
- `Modules/Platform/NotchShell/Design/AraPickers.swift` — Names typed before, for features that do not see the core module.
- `Modules/Platform/NotchShell/Design/AraSpinningPictogram.swift` — Hình xoay cạnh notch, do hệ thống tự xoay (Core Animation) thay vì SwiftUI vẽ lại từng khung.
- `Modules/Platform/NotchShell/Design/AraQuickLook.swift` — Shows files in the system's Quick Look panel, the one the space bar opens in Finder.
- `Modules/Platform/NotchShell/Design/AraScale.swift`
- `Modules/Platform/NotchShell/Design/AraSettingsKit.swift` — A group of related switches in Settings shown as one row of chips: a lit chip is on.
- `Modules/Platform/NotchShell/Design/AraPictogram.swift` — Bộ 29 biểu tượng riêng của notch (`AraPictogram`, `AraPictogramView`): lưới 24 pt, nét 1,75, đầu tròn, phần tô chỉ cho trạng thái.
- `Modules/Platform/NotchShell/Design/AraGlance.swift` — Thông báo đọc lướt cạnh notch đóng (`AraGlance`, `NotchLiveActivity(glance:detail:)`): biểu tượng bên trái camera, hình đo hoặc chữ ngắn bên phải, hai bên bằng nhau; màu theo nơi gửi (`AraNoticeColor`).
- `Modules/Platform/NotchShell/Design/AraSign.swift` — A notice written like a wayfinding sign: on the left what speaks (an icon, its name and perhaps a line about it), a hairline, and on the right the news in one or two rows, each a label with, where it helps, a small line under it and a box of digits or a disc.
- `Modules/Platform/NotchShell/Design/AraSurface.swift` — Measures and motion shared by every surface of the app.
- `Modules/Platform/NotchShell/Design/AraTooltip.swift` — Shows the name of an icon button right away.
- `Modules/Platform/NotchShell/Design/AraWidget.swift` — The smallest text a widget has, before enlargement.
- `Modules/Platform/NotchShell/GlobalHotKeys.swift` — Global shortcuts that work in every app.
- `Modules/Platform/NotchShell/InputMethodKeys.swift`
- `Modules/Platform/NotchShell/L10n.swift` — Looks up user-facing strings in the app bundle's `Localizable.strings`.
- `Modules/Platform/NotchShell/NSScreen+Descriptor.swift`
- `Modules/Platform/NotchShell/NotchChrome.swift` — Nền kính, nút tròn quanh notch, lưới Mọi trang, chip chọn thứ cạnh notch.
- `Modules/Platform/NotchShell/NotchLayoutEditor.swift` — Bản xem trước trong Cài đặt để đặt nút tròn, chọn cỡ và nền.
- `Modules/Platform/NotchShell/NotchController.swift` — Owns the notch window and connects pointer input to the state machine.
- `Modules/Platform/NotchShell/NotchLiveActivity.swift` — Something shown beside the closed notch for a short while: one view to the left of the notch and one to the right.
- `Modules/Platform/NotchShell/NotchPage.swift` — A page shown inside the open notch: its tab descriptor plus the view to display.
- `Modules/Platform/NotchShell/NSAlert+Notch.swift` — Hộp hỏi đứng trước notch đang mở (`runInFrontOfNotch`), và mức cửa sổ của notch.
- `Modules/Platform/NotchShell/NotchProblem.swift` — Mẫu báo lỗi chung của mọi tính năng (`NotchProblem`, `NotchController.report`): việc gì, vì sao, bước tiếp theo.
- `Modules/Platform/NotchShell/AccessibilityPermission.swift` — Quyền Trợ năng, theo dõi khi được cấp hay bị rút, và mở đúng chỗ trong Cài đặt hệ thống.
- `Modules/Platform/NotchShell/UnsavedChangesGuard.swift` — Hỏi Lưu, Huỷ hay Bỏ trước khi đóng cửa sổ còn thay đổi chưa lưu.
- `Modules/Platform/NotchShell/NotchPanel.swift` — Transparent window that sits above the menu bar.
- `Modules/Platform/NotchShell/NotchRootView.swift` — The notch itself: a black shape that grows from the notch into the open panel.
- `Modules/Platform/NotchShell/NotchShape.swift` — Black notch outline: rounded bottom corners, and concave "ears" where it meets the screen edge.
- `Modules/Platform/NotchShell/NotchViewModel.swift` — State the notch views render from.
- `Modules/Platform/NotchShell/PointerMonitor.swift` — Reports pointer movement, clicks and scrolling, whichever app they are delivered to.
- `Modules/Platform/NotchShell/ShellSettings.swift` — Observable settings for the shell; every change is written through to the store.
- `Modules/Platform/NotchShell/ShortcutCenter.swift` — The app's global shortcuts in one place: which keys they are (the user can change or remove each one), what they do, and whether the system accepted them.
- `Modules/Platform/NotchShell/KeyboardLayout.swift` — Phím nào gõ ra một chữ khi giữ ⌘, theo bố cục bàn phím đang dùng.
- `Modules/Platform/NotchCore/ScrollLayout.swift` — Mép cuộn còn nội dung (`ScrollEdges`), cách xếp khay hàng đều hoặc cuộn ngang (`RailLayout`), cú bấm thông báo có hiệu lực (`NoticeClick`), giá trị thanh trượt và lăn chuột (`SliderValue`).
- `Modules/Platform/NotchShell/Design/AraRail.swift` — Mép cuộn mờ (`araScrollEdgeFade`), khay hàng đều hoặc cuộn ngang (`AraRail`), chữ số lăn theo chiều đếm (`araRollingDigits`).

## Lỗi và giới hạn đã biết

- Khi bật ẩn khỏi quay màn hình, công cụ chụp ảnh của chính Claude cũng không thấy notch, panel và Library.
- Notch chỉ hiện trên một màn hình tại một thời điểm, không hiện đồng thời trên mọi màn hình.
- Viên Pill nổi phía trên cửa sổ các app, ngay dưới thanh menu, nên che một dải nhỏ ở mép trên của cửa sổ nằm giữa màn hình. Vị trí và kích thước viên chưa chỉnh được.
- Phím tắt toàn cục: macOS không cho biết app khác có đang dùng cùng tổ hợp hay không. Trên máy chủ dự án, ⇧⌘2 (chụp vùng, mặc định tắt) cũng là phím của CleanShot X, nên bật lên thì cả hai cùng mở khung chụp; cần đổi tổ hợp ở một trong hai app.
- Icon vẽ riêng mới có cho các tab của notch, nút cài đặt và thanh menu; các icon còn lại dùng thư viện ký hiệu của macOS qua danh mục `AraIcon`. Chú giải tức thì có ở nút icon và tab; các menu thả xuống dạng icon vẫn dùng chú giải chậm của macOS.
- Bấm vào hoạt động bên notch: cú bấm cũng đi xuống thanh menu nằm dưới vùng đó, vì cửa sổ của notch không chặn chuột khi đang đóng.
- Notch chỉ nhận bàn phím khi được mở bằng phím tắt (hoặc sau khi bấm vào một ô chữ); mở bằng rê chuột thì phím vẫn thuộc về app đang dùng. Tab trong notch đổi trang, không đi lần lượt qua từng nút.
- Giao diện Sáng chưa áp cho notch (luôn tối) và chú giải tức thì (luôn tối).
- Cỡ hiển thị: notch mở ở 110% rộng 704 điểm, ở 150% rộng 960 điểm, nên lúc mở che thêm vài mục của thanh menu ở hai bên notch. Ở 150% hàng tab và thông báo cạnh notch chỉ lớn tới 130%. Lựa chọn "Lớn" hay "Rất lớn" đã lưu từ trước bản 0.2.1 nay ứng với 125% và 150%.
- Vuốt ngang trên notch đóng để chuyển bài chưa có công tắc tắt riêng. Thứ bị vuốt ẩn cạnh notch trở lại sau lần mở notch kế tiếp, không có nút gọi lại riêng.
- Vẫn cần bàn phím: gõ nội dung (ô tìm, ghi chú, chữ chú thích trên ảnh, văn bản cần dịch), mật mã khi không dùng Touch ID, ghi phím tắt trong Cài đặt, và Esc để huỷ chụp một vùng (do công cụ chụp của hệ thống đảm nhận). Chip gợi ý hiện dòng đầu của clipboard nếu ngắn hơn 40 ký tự, kể cả khi đó là thứ bạn không định dùng làm tên.
- Toàn màn hình và gỡ cài đặt (0.18.0): app toàn màn hình được nhận ra bằng một cửa sổ thường phủ kín màn hình, nên một cửa sổ không viền phủ kín (một số trò chơi, trình chiếu) cũng làm notch ẩn, và một app toàn màn hình chưa kịp hiện cửa sổ trong 0,6 giây có thể chưa được nhận ra cho tới lần đổi app sau. Gỡ cài đặt chỉ mới thử trên thư mục nhà giả; mục mở cùng máy và việc chuyển app vào Thùng rác chưa thử thật. Biển ở cuối trang Lịch che một phần danh sách trong vài giây.
- Notch trên mọi màn hình: chỉ notch ở màn hình có con trỏ trả lời. Khi notch đang mở hoặc đang ghim ở một màn hình thì notch ở các màn hình khác không mở được cho tới khi nó đóng. Mỗi lần con trỏ đổi màn hình, hiệu ứng của biển đang hiện bắt đầu lại ở hai màn hình vừa đổi vai. Trên màn hình không có tai thỏ, từ bản 0.17.1 notch chờ chỉ là vạch 150 × 10 điểm; khi nó lớn ra (bị chạm, có thông báo, có bài đang phát hay đồng hồ) nó vẫn che một đoạn giữa thanh menu, và lúc chờ phải đưa chuột lên sát mép trên mới chạm được.
- Biển thông báo: mỗi dòng chữ dài quá 170 điểm bị cắt bằng dấu ba chấm; lời của agent tối đa hai dòng. Phần trên của biển cao bằng notch và để trống, vì ở giữa là tai thỏ. Biển không theo giao diện sáng của các cửa sổ khác. Các tia màu vẽ lại liên tục trong vài giây biển hiện, tốn khoảng một phần năm một lõi CPU trong lúc đó (đo ở bản dựng thử), nhiều hơn dải màu của bản 0.15.0. Trên biển hẹp gần bằng tai thỏ, hai góc trên nằm sát tai thỏ nên màu ở góc ít thấy hơn. Chưa có cài đặt để chọn lại kiểu thông báo hai bên notch như trước.
- Cỡ hiển thị: tỉ lệ chỉ áp dụng cho notch và những gì hiện cạnh notch; cửa sổ Thư viện, bảng clipboard và Cài đặt giữ cỡ chữ riêng. Ở 120% trang Lịch cao hết mức hiện ít hàng hơn một chút, vì notch vẫn dừng ở 80% chiều cao màn hình.
- Trang thấp đi dưới con trỏ (0.7.1): khi một trang co lại làm con trỏ nằm ngoài notch (mở bảng chọn ngày giờ, đóng ô chỉnh, xong một lời nhắc ở cuối danh sách), notch ở yên chờ con trỏ quay lại. Nếu con trỏ đi thẳng sang chỗ khác thì notch vẫn mở cho tới lần bấm chuột kế tiếp ở ngoài. Chưa thử tay với con trỏ thật: chủ dự án đang dùng máy.
- Chủ đề thẻ giấy: màu của trang và của loại clip là cố định, chưa có cài đặt để đổi hay tắt. Ô chọn, thanh trượt và công tắc trong Cài đặt vẫn là điều khiển của macOS, chỉ đổi màu nhấn sang đỏ gạch. Ở chế độ Sáng, viền đỏ gạch của thẻ trùng màu nền đỏ rượu nên thẻ tách khỏi nền bằng màu kem của nó chứ không bằng viền. Thanh tiêu đề của Thư viện và Cài đặt không còn chữ tiêu đề. Màu của lịch (vạch bên trái sự kiện) vẫn là màu người dùng đặt trong app Lịch.
- Hàng tab chỉ chứa khoảng 6 tab bên trái notch.
- Trên màn hình không có notch, bấm notch ảo đang đóng cũng bấm trúng mục thanh menu bên dưới.

## Nhật ký sửa lỗi

Mỗi dòng: ngày — lỗi hoặc thay đổi — test đã thêm — commit.

- 2026-10-26 — tái cấu trúc theo module (nhánh `refactor/feature-modules`): bỏ tên Overview khỏi nền tảng (`PageRegistry.order(_:leading:)`, `NotchController(leadingPageID:)`); `OverviewTileSize` → `WidgetSize`, `OverviewAlert` → `WidgetAlert`; hàng phím số thành khái niệm chung `NumberRow`, `ShortcutCenter.setNumberRow`; chuỗi `settings.shortcuts.quickPaste.refused` → `settings.shortcuts.numberRow.refused`.
- 2026-10-26 — thêm test cho việc `ShortcutCenter` truyền mọi hàng phím số đã khai báo làm `others`: hai hàng không dùng chung phím bổ trợ, `numberRow(using:)` tìm đúng hàng (`ShortcutCenterNumberRowTests`, có `isRecording` để không đăng ký phím thật). Khi tạm truyền `others: []`, test thất bại.
- 2026-10-28 — thêm cho hoạt động bên notch: dải dưới camera (`setBottom(height:hoveredHeight:_:)`), `keepsSides` (hai cánh và dải nhận chuột, không mở notch), môi trường `notchActivityIsHovered`; dùng cho nhạc ở notch đóng — `NotchActivityZonesTests` (6 test).
- 2026-11-16 — đợt 1 của bản thiết kế lại theo Vorssaint: nút tròn quanh notch, lưới Mọi trang, gộp hai thứ cạnh notch, lò xo mở nảy đóng không nảy, nền kính; bỏ hàng tab. Lỗi tìm khi thử tay: nội dung tàng hình trên nền kính (mặt nạ trong suốt), notch tự đóng sau khi bấm nút tròn (cỡ đổi dưới con trỏ) — `NotchLayoutModelTests`.
- 2026-11-16 — đợt 2 của bản thiết kế lại: mỗi trang một cỡ (C1, `NotchPage.sheetSize`); trang hẹp chỉ hiện biểu tượng cạnh camera; thông báo không cần làm gì thành một dòng hai bên notch (C4, `NoticeForm`, `AraSign.brief`, `AraBriefSide`, `AraBriefValue`), biển lớn chỉ cho thông báo cảnh báo, cần chú ý, có tiêu đề, nhiều dòng hoặc có việc để bấm; `araScrollFade` chỉ mờ ở mép còn nội dung, thêm `araScrollEdgeFade(.horizontal)` (U1, `ScrollEdges`); `AraRail` xếp hàng đều khi vừa, cuộn ngang khi không (U2, `RailLayout`); hoạt động cạnh notch đổi nhau qua màu đen (U3, `NotchRootView.wingSwap`); bấm thông báo có việc chỉ chạy khi nhả chuột và thông báo vẫn là cái đã nhấn (U4, `NoticeClick`, `PointerMonitor.onRelease`); thanh trượt coi 6 pt ở mỗi đầu là đầu mút (U4, `SliderValue`) — `ScrollLayoutTests`, `NotchLayoutModelTests`.
- 2026-11-16 — nhóm D của bản thiết kế lại: một kiểu nhún cho mọi nút (`AraTheme.hoverLift` 1,022, `pressDepth` 0,965; 18 chỗ đặt riêng đã bỏ) (D1); thanh trượt không núm, rãnh 8 pt, vùng bấm 24 pt, lăn chuột 5% mỗi nấc, vuốt ngang bỏ qua (`SliderWheel`, `SliderValue.wheelStep`, tham số `respondsToWheel`) (D3); chữ số lăn theo chiều đếm (`araRollingDigits`) (D6); `AraEmptyState` thành một kiểu chung: ô 56 pt, một dòng, tối đa một nút viên thuốc, notch thấp thì xếp ngang (D8); trang Cài đặt › Chung › Notch có bản xem trước để đặt nút tròn (kéo đổi chỗ, + thêm, bấm để đổi hay bỏ), thẻ cỡ và thẻ nền (`NotchLayoutEditor`) (D11) — `ScrollLayoutTests`.
- 2026-11-16 — thêm `AraIcon.awake`.
- 2026-11-16 — thông báo nói bằng hình (chủ dự án duyệt trang docs/research/notice-pictograms.html): bộ 29 biểu tượng riêng `AraPictogram`; kiểu thông báo `AraGlance` (biểu tượng bên trái camera, hình đo hoặc chữ ngắn tối đa 120 pt bên phải, hai bên bằng nhau, màu theo nơi gửi `AraNoticeColor`, chuyển động nhỏ cho biểu tượng); `AraSign.Icon.pictogram` cho biển lớn — thử tay bằng ảnh chụp 13 thông báo.
- 2026-12-27 — bấm vào ô phím tắt rồi chuyển app hay đóng Cài đặt mà không gõ thì mọi phím tắt toàn máy chết. Sửa: ô ngừng ghi khi cửa sổ mất phím, đóng, hay khi nó rời cửa sổ — `ShortcutRecorderTests`.
- 2026-12-28 — hộp hỏi hiện ra dưới notch đang mở hay đang ghim nên không đọc được. Sửa: `NSAlert.runInFrontOfNotch()` đặt hộp trên notch; App (thoát khi ghi chú chưa lưu) và Capture (chưa có quyền chụp) dùng nó — `AlertInFrontTests`, thử tay.
- 2026-12-28 — ẩn notch rồi tạo ghi chú mới thì notch mở mà không thấy. Sửa: `open()` hiện lại notch trước khi mở — `OpeningHiddenNotchTests`.
- 2026-12-28 — việc không làm được chỉ kêu bíp. Thêm mẫu báo lỗi chung `NotchProblem` — `NotchProblemTests`, `NotchProblemWordingTests`.
- 2026-12-28 — chữ và biểu tượng nhỏ tới 7 điểm. Sửa: cỡ nhỏ nhất `AraType.smallest` — `SmallestTypeTests`.
- 2026-12-28 — ⌘V và ⌘C app gửi đi sai phím trên bàn phím Dvorak. Thêm `KeyboardLayout.keyCode(for:else:)`, Clipboard và Translate dùng chung — `KeyboardLayoutTests`.
- 2026-12-28 — tệp tạm của Xem nhanh nằm lại trên đĩa. Sửa: `AraQuickLook.temporaryFile(named:holding:)` chỉ giữ tệp đang xem, xoá khi đóng và khi mở app — `QuickLookFilesTests`.
- 2026-12-28 — thêm `AraGlance.Value.stopwatch(since:text:)`: đồng hồ cạnh notch tự chạy, không phải gửi lại cả hoạt động mỗi giây — `StopwatchWidthTests` (Agent).
- 2026-12-28 — hình xoay cạnh notch được vẽ lại 30 lần mỗi giây, mỗi lần dựng lại cả notch trên từng màn hình. Sửa: `AraSpinningPictogram` để hệ thống tự xoay, đặt trên tấm `drawingGroup` của hai cánh (`araSpinsInPlace`), vì trong tấm đó view của AppKit bị thay bằng biển cấm. Bản debug, một agent đang làm: từ 16–20% CPU còn khoảng 2,4% — `SpinningPictogramTests`, thử tay.
- 2026-12-28 — trang được giữ lại sau notch đóng: chữ số không lăn khi không ai thấy (`araPageIsShown`, `araRollingDigits`) — đo tay bằng bản thử.
