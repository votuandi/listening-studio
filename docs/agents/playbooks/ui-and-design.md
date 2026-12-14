# Giao diện và thiết kế

Mục tiêu: màn hình trông như app Material 3 được làm kỹ, đúng thương hiệu Listening Studio (tươi vui, khối nổi nhẹ; tím cho thao tác chính, cam cho hành động phụ nổi bật và trạng thái đang phát/cần tạo lại, xanh lá cho thành công; nền chuyển từ màu nhạt sang trắng), dễ dùng với giáo viên mọi lứa tuổi, không mang dấu hiệu "AI làm".

## 1. Đọc gì

Tệp `design/mockups/*.html` mà story trỏ tới, `design/tokens.json`, mục tương ứng trong `design/README.md`. Mockup quyết định bố cục, thứ bậc nội dung, chuỗi, màu và chữ. Mockup không quyết định cách dựng control native.

## 2. Token thành theme

US-04 sinh theme từ `design/tokens.json` một lần; màn hình chỉ đọc theme.

| Token | Thành |
| --- | --- |
| `color` | `ColorScheme` (primary tím, secondary cam, tertiary xanh lá, surface trắng; `onSecondary`/`onTertiary` là màu chữ tối `onOrange`/`onGreen`) và `ThemeExtension<AppColors>` cho màu vai trò không có trong `ColorScheme` (đã tạo, cần tạo lại, đang phát, cảnh báo) |
| `characterColors` | `ThemeExtension<CharacterColors>`, chọn theo thứ tự nhân vật (0–3) |
| `background` | `ThemeExtension<AppBackgrounds>`: `LinearGradient` cho nền màn (tím, cam, xanh lá, onboarding) |
| `elevation` | `ThemeExtension<AppElevation>`: `BoxShadow` hai lớp (gờ cứng `offset (0, 4)` không blur + bóng mềm); trạng thái nhấn dịch xuống 4 px và bỏ gờ |
| `font`, `type` | `TextTheme` với Baloo 2 (tiêu đề) và Be Vietnam Pro (nội dung), font đóng gói trong `assets/fonts/`, không tải lúc chạy |
| `radius`, `spacing`, `size` | `ThemeExtension<AppSpacing>`, hằng số trong một tệp; vùng chạm tối thiểu 44, nút chính cao 52–56 |

Đặt tên màu theo vai trò (`primary`, `scoreHighlight`), không theo giá trị (`blue`). Không `Color(0x…)` hay `fontSize:` trong `lib/features/`.

## 3. Chuyển mockup thành widget

| Trong mockup | Dựng bằng |
| --- | --- |
| Thanh tab nổi dưới (Thư viện, Giọng đọc, Cài đặt) | `NavigationBar` bọc trong khung bo góc nổi, trong `StatefulShellRoute.indexedStack` của go_router (skill `flutter-setup-declarative-routing`) |
| Tiêu đề, nút quay lại | `AppBar` / `SliverAppBar`; giữ nút Back của Android và vuốt quay lại của iOS |
| Nút chính, phụ, viền, chữ | `FilledButton`, `FilledButton.tonal`, `OutlinedButton`, `TextButton` với `ButtonStyle` lấy gờ nổi từ `AppElevation`; nút cam, xanh lá, nguy hiểm là biến thể của theme, không tự vẽ |
| Ô nhập, ô tìm | `TextField`/`TextFormField` với `InputDecorationTheme`; `SearchBar` cho tìm |
| Thanh phân đoạn, chip lọc, chip nhân vật | `SegmentedButton`, `FilterChip`, `InputChip` |
| Slider tốc độ, khoảng nghỉ; bộ đếm số lần phát | `Slider` với `SliderTheme`; `IconButton.filled` cho − / + |
| Tiến trình tải model, tạo bài | `LinearProgressIndicator`, `CircularProgressIndicator` có giá trị thật |
| Bảng trượt, menu | `showModalBottomSheet` (có tay nắm), `MenuAnchor`/`PopupMenuButton` |
| Dialog (DS-04) | `showDialog` với `AlertDialog`; hành động nguy hiểm dùng màu error của theme |
| Thông báo ngắn | `SnackBar` (có nút Hoàn tác khi xoá) |
| Biểu tượng nét | `Icons` Material Symbols bản outlined; một họ biểu tượng |
| Bong bóng thoại (E02) | Widget dùng chung trong `lib/ui/`, `ReorderableListView` để kéo đổi thứ tự, `Dismissible` để vuốt xoá có hoàn tác |
| Sóng âm, vòng tiến độ (R01, R02) | `CustomPainter` đọc từ dữ liệu thật (timeline, tiến độ), không ảnh tĩnh |

## 4. Dấu hiệu "AI làm" phải tránh

- Mỗi dòng một thẻ, thẻ lồng thẻ. Gom dòng liên quan vào một `Card`, ngăn bằng `Divider` mảnh.
- Viền xám quanh mọi khối; bóng đổ nặng. Dùng khoảng cách và màu bề mặt (`surfaceContainer*`).
- Cùng một khoảng cách ở mọi nơi. Khoảng cách dòng nhỏ hơn khoảng cách nhóm, nhỏ hơn khoảng cách mục.
- Hiệu ứng ở mọi thao tác. Chuyển động chỉ dành cho lúc hiếm (tạo bài xong, tải model xong) và trạng thái đang phát.
- Emoji làm biểu tượng, gradient trang trí, dialog tự vẽ bằng `Stack`.
- Bàn phím che ô đang nhập (thanh soạn lượt thoại US-18 nằm ở đáy): dùng `Scaffold` có `resizeToAvoidBottomInset`, cuộn tới ô đang focus.
- Vòng xoay toàn màn hình cho việc nhanh. Việc dài (tải model, tạo bài, encode) có tiến độ thật và nút huỷ.

## 5. Trạng thái phải có

Mỗi màn có trạng thái rỗng (kèm một hành động), đang tải, lỗi (kèm cách thử lại), và trạng thái dữ liệu thật. Màn tạo âm thanh và giọng đọc có thêm: chưa có model, đang tải model, máy yếu (gợi ý gói Nhẹ), câu lỗi khi tạo.

## 6. Kiểm tra

- Widget test cho từng trạng thái và chuỗi hiển thị (skill `flutter-add-widget-test`); test bố cục với `textScaler` 2.0 và màn hẹp 320 dp.
- Chữ dài (tên bài nghe 80 ký tự, tên nhân vật 30 ký tự, lời thoại nhiều dòng), cỡ chữ hệ thống lớn nhất, màn hình hẹp. Lỗi tràn theo skill `flutter-fix-layout-issues`.
- Vùng chạm tối thiểu 48 dp. Trạng thái audio (đã tạo, cần tạo lại, chưa tạo, đang phát) phân biệt bằng chữ và kiểu viền, không chỉ bằng màu. `Semantics` cho nút chỉ có biểu tượng.
- Bàn phím, nút Xong, chuyển ô, nút Back của Android.
- Xem nhanh widget trong IDE bằng skill `flutter-add-widget-preview` khi cần; khi app đang chạy, hot reload qua Dart MCP (rule `flutter-hot-reload`).
- Luồng chính chạy trên máy ảo bằng `scripts/agents/android.py integration` theo `docs/agents/verification.md`. Không chụp ảnh làm bằng chứng; chủ dự án so giao diện với mockup bằng mắt.
- Lượt soát cuối: đối chiếu từng mục trong `design/README.md` › Quy tắc và các trạng thái ở mục 5. Không thiết kế lại màn đã duyệt.

## 7. Giới hạn

Sửa lỗi AC, trợ năng và chức năng trước, rồi mới đến lệch hình ảnh. Ghi phần trau chuốt chưa làm vào PR. Không lặp vô hạn để đạt hoàn hảo sau khi các kiểm tra đã đạt.
