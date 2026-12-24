# Kiểm chứng và bàn giao

Mục tiêu: kiểm đủ mọi AC với chi phí thấp nhất. Kiểm trên máy dev trước, chỉ chạy trên máy ảo hoặc thiết bị những gì máy dev không kiểm được. Không quy tắc nào ở đây cho phép bỏ một AC, gọi một kiểm tra chưa chạy là đạt, hoặc bỏ review.

Mọi lệnh dưới đây dùng `fvm flutter` / `fvm dart`. Máy không có fvm thì dùng `flutter` / `dart` trên PATH đúng phiên bản trong `.fvmrc` và ghi điều đó vào ghi chú bằng chứng.

## Lệnh cho từng check

Danh sách check bắt buộc lấy từ `workflow.py plan` (theo phạm vi diff trong `config/agents/workflow.json`). Mỗi check chạy qua `python3 scripts/agents/workflow.py run-check --id <id> --cmd "<lệnh>" --dir $W`: log đầy đủ ghi vào `.agents/evidence/logs/` (git bỏ qua), chỉ in lệnh, mã thoát và đường dẫn log; khi lỗi in thêm 30 dòng cuối.

| Check | Lệnh | Kiểm gì |
| --- | --- | --- |
| `analyze` | `fvm flutter analyze --no-pub` (cộng `fvm dart analyze packages/text_prep packages/audio_mix` khi có) | Lỗi tĩnh, lint |
| `format` | `fvm dart format --output=none --set-exit-if-changed lib test integration_test packages` | Mã đã format |
| `unit` | `fvm flutter test --reporter=failures-only` rồi `fvm dart test packages/text_prep packages/audio_mix` | Toàn bộ unit và widget test |
| `invariants` | `fvm dart test packages/text_prep packages/audio_mix --tags property` | Property test TextPrep và mixer trên ≥ 1.000 đầu vào có seed |
| `audio-vectors` | `fvm dart test packages/text_prep packages/audio_mix --tags vectors` rồi `fvm flutter test test/core/render test/core/audio --reporter=failures-only` | Vector chuẩn hoá và tách câu trong `test/fixtures/text_prep/vectors.json`, khoá cache, ghép, cân bằng âm lượng, `timeline.json`, đọc lại header file sau encode |
| `widget` | `fvm flutter test test/features --reporter=failures-only` | Màn hình: trạng thái, nhập liệu, chuỗi l10n |
| `android-build` | `python3 scripts/agents/android.py build` | APK debug build và cài được lên máy ảo |
| `android-integration` | `python3 scripts/agents/android.py integration` | Integration test bị ảnh hưởng chạy trên máy ảo |
| `ios-build` | `fvm flutter build ios --debug --no-codesign` (trên Mac) | Build iOS |
| `ios-runtime`, `ios-native-runtime` | `fvm flutter test integration_test -d <simulator>` (trên Mac) | Chạy thật trên iOS |
| `android-device`, `ios-device` | Chủ dự án hoặc worker có máy thật chạy user journey của story | Definition of Done trên máy thật |
| `agent-tests` | `python3 scripts/agents/verify.py && python3 scripts/agents/test_setup.py && python3 scripts/agents/test_workflow.py && python3 scripts/agents/test_evidence_tools.py && python3 scripts/agents/test_android.py` | Bộ công cụ agent |

Story chưa có công cụ cho một check (ví dụ `audio-vectors` trước US-16, phần encoder trước US-31) vẫn phải chạy check đó bằng lệnh gần nhất có nghĩa (test của package tương ứng) và ghi rõ trong ghi chú; không ghi đạt cho một lệnh không tồn tại.

## Kiểm trên máy dev (luôn chạy)

- `analyze`, `format`, `unit`.
- TextPrep, cache, mixer: test viết trước, chạy thất bại trước khi viết mã.
- Màn hình: widget test với `WidgetTester` cho trạng thái rỗng, đang tải, lỗi, nhập liệu và chuỗi hiển thị. Bọc widget trong `ProviderScope` với override, `MaterialApp` có `AppLocalizations` và theme thật.
- Drift: migration có test mở DB ở phiên bản cũ rồi nâng cấp (`drift_dev` `SchemaVerifier`).
- TtsEngine: test với `TtsBackend` giả trả PCM tổng hợp; không nạp model thật trong unit test.
- Widget test có Drift (kinh nghiệm từ 1001bode, nơi lỗi này đã gây treo nhiều lần; US-05 tạo các helper dưới đây):
  - Mở DB bằng `openTestDatabase()` hoặc `testDatabaseOverrides()` trong `test/support/test_database.dart` (stream đóng đồng bộ, không để lại timer).
  - Gọi repository hay đọc DB trong `testWidgets` qua `runDb(tester, () => …)`; `await` thẳng một lời gọi Drift trên đồng hồ giả sẽ treo.
  - Màn hình đọc stream Drift thì dùng `settle(tester)` (`test/support/layout_checks.dart`), không dùng `pumpAndSettle`.
  - `test/flutter_test_config.dart` cho mỗi widget test tối đa 30 giây (Flutter mặc định 10 phút). Test treo sẽ báo `TimeoutException` kèm stack; đọc stack, đừng tăng timeout.

## Kiểm trên máy ảo hoặc thiết bị

Chỉ cho những AC mà máy dev không kiểm được:

| Loại story | Cần chạy native |
| --- | --- |
| Khung app, điều hướng, lưu trữ (US-03, US-04, US-05, US-11, US-38) | Integration test: mở app, đi qua tab, tạo bài, khởi động lại app thấy dữ liệu còn |
| Soạn và import (US-12 đến US-15, US-17 đến US-20) | Một integration test ngắn mỗi luồng chính của AC, dùng tệp mẫu trong `test/fixtures/import/` |
| Tải model, TTS, giọng đọc (US-06 đến US-10, US-21, US-22) | Integration test với model nhẹ hoặc `TtsBackend` giả; tốc độ và RAM bắt buộc máy thật |
| Tạo bài, trình phát, tuỳ chỉnh (US-23 đến US-30) | Integration test tới khi phát được; chạy nền khi tắt màn hình và RTF bắt buộc máy thật |
| Xuất file, chia sẻ (US-31 đến US-35) | Integration test tới bảng chia sẻ và đọc lại file; phát trên loa kéo/USB là việc của chủ dự án |
| Fallback TTS hệ điều hành (US-37) | Máy ảo có giọng tiếng Anh cài sẵn, cộng một máy thật |
| Mua trong app (US-42, nếu có) | Sandbox store trên máy thật và tài khoản thử |

Bảng trên là mặc định đề xuất. AC của story quyết định cuối cùng.

## Integration test

`scripts/agents/android.py` có ba lệnh, mỗi lệnh in một dòng:

| Lệnh | Việc |
| --- | --- |
| `android.py doctor` | Kiểm fvm/flutter, `adb`, máy ảo `LISTENSTUDIO_SERIAL` (mặc định `emulator-5554`), app đã scaffold. Chạy trước build. |
| `android.py build` | `flutter pub get`, `flutter build apk --debug --target-platform` theo ABI của thiết bị (`ro.product.cpu.abi`, máy ảo x86_64 là `android-x64`; ABI lạ thì build mọi ABI), cài lên máy ảo. `sherpa_onnx` có thư viện native cho mọi ABI nên APK đủ ABI rất lớn. Bỏ qua khi dấu vân tay của `pubspec.yaml`, `pubspec.lock`, `.fvmrc`, `android/` và ABI không đổi, app đã cài. `--force` để build lại. |
| `android.py integration` | Chọn test theo diff so với `origin/main` qua `integration_test/tests.json`, luôn kèm `smoke_test.dart`; gộp các tệp vào `integration_test/bundle.g.dart` (tự sinh, tự xoá, không commit) để build, cài và mở app một lần. `--separate` build và mở app riêng cho từng tệp, dùng khi nghi test này ảnh hưởng test kia. Báo cáo ở `.agents/evidence/integration/report.json`. Chạy trước test đã hỏng ở lượt trước và test vừa sửa; dừng ở test hỏng đầu tiên và ghi các test chưa chạy vào `not_run`. `--keep-going` chạy hết dù có test hỏng. `--all` chạy bộ đầy đủ; truyền tên test để chạy riêng. |

```
python3 scripts/agents/workflow.py run-check --id android-build --cmd "python3 scripts/agents/android.py build" --device emulator-5554 --build <head> --build-kind development --artifact .agents/evidence/android-build.json --dir $W
python3 scripts/agents/workflow.py run-check --id android-integration --cmd "python3 scripts/agents/android.py integration" --device emulator-5554 --build <head> --build-kind development --runtime --artifact .agents/evidence/integration/report.json --dir $W
```

- Máy ảo dùng chung với dự án khác trên cùng máy: `build` và `integration` tự giữ khoá `~/.local/state/android-device.lock` (`device_lock.py`, giống hệt ở `listening-studio` và `1001bode`) và chờ tối đa 20 phút (`ANDROID_DEVICE_LOCK_WAIT`, tính bằng giây). `WAIT:` là đang chờ, không phải treo; `FAIL: emulator busy` là chưa chạy gì, chạy lại sau. Lệnh khác có build hoặc thao tác máy ảo (`flutter run`, `adb install`, `adb shell input`) phải đi qua `flock -o ~/.local/state/android-device.lock <lệnh>`. Không `adb kill-server`, không tắt hay wipe máy ảo.
- Cấu hình riêng của máy (cổng ADB, serial) đặt ở `~/.config/listening-studio/android.env`, mỗi dòng `KEY=VALUE`; `android.py` tự đọc. Khi US-03 tạo `android/`, đặt `org.gradle.jvmargs` tối đa `-Xmx3G` vì máy dev còn chạy build của dự án khác.
- Mỗi test có `expect` cho AC. Không dùng ảnh chụp màn hình làm bằng chứng.
- Khởi động app bằng helper chung `integration_test/common/app.dart` (US-03 tạo), dùng DB trong bộ nhớ.
- Test ngắn, mỗi tệp một nhóm AC. Tệp mới phải có mục trong `tests.json` (`test_android.py` kiểm việc này). Các tệp chạy chung một tiến trình app: dùng DB trong bộ nhớ hoặc thư mục tạm, trả lại mọi trạng thái toàn cục khi xong.
- Story chỉ chạy test bị ảnh hưởng cộng `smoke`. Bộ đầy đủ chạy trước phát hành, hoặc tự động khi diff đụng `pubspec.*`, `.fvmrc`, `android/`, `lib/main.dart`, `lib/app/`, `integration_test/common/`.
- Khi lỗi, đọc dòng tóm tắt (tên test, log). Chỉ mở log khi dòng đó không đủ để chẩn đoán. Không chạy lại test đã đạt khi không có thay đổi mới.
- `android-integration` thuộc cổng phát hành; khi merge được hoãn có ghi lý do nếu chưa có máy ảo, không bao giờ ghi là đạt.
- Maestro MCP chỉ bật khi cần thao tác thử hộp đen; không thay integration test.

## Review và bàn giao

- Reviewer nhận: story, base/head, diff, lệnh đã chạy và đường dẫn bằng chứng. Không nhận cả lịch sử hội thoại.
- Phát hiện của reviewer ghi tệp/dòng, tình huống gây lỗi và ảnh hưởng. Sửa xong chỉ chạy lại kiểm tra bị ảnh hưởng, rồi chạy đủ ở commit cuối.
- Mô tả PR gồm: AC và cách kiểm từng AC, lệnh và kết quả, phần chưa kiểm cùng lý do, đường dẫn log. Không dán log hay diff.
