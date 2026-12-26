# Backlog

Thứ tự trong tệp này là thứ tự làm. Đánh dấu `[x]` khi story đạt Definition of Done (xem `docs/stories/README.md`). Ghi chú ngắn ngay dưới story nếu có phần dang dở, quyết định mới, hoặc AC cần chủ dự án xem.

Không sửa tiêu đề dòng checkbox khi thêm ghi chú. Ước lượng tính bằng story point (1 SP ≈ nửa ngày làm part-time). Lộ trình và phạm vi từng phase: `docs/02-ke-hoach-phat-hanh.md`.

## MVP (142 SP, 8 sprint × 2 tuần, khoảng 4 tháng)


### Sprint 0 · Spike & nền tảng (tuần 1–2, 16 SP)

Mục tiêu: có số liệu thật để chốt model TTS và license trước khi viết tính năng, đồng thời dựng xong khung app.

- [ ] [US-01](stories/US-01.md) Spike: benchmark Kokoro vs Kitten trên máy thật (5 SP, Must)
  - Gate 1: chốt model mặc định, model nhẹ và ngưỡng chuyển từ số liệu thật. Chưa có số liệu thì không mở Sprint 1.
  - Quyết định của chủ dự án ngày 2026-12-24: đo máy thật sau, được mở Sprint 1 và phát triển tiếp trên máy ảo. Gate 1 vẫn chưa đạt; phải đo xong trước khi phát hành.
  - Dở dang: app benchmark (`spikes/tts_benchmark`), file mẫu và danh sách giọng đã có; AC1 và AC3 còn nợ số liệu trên 3 máy thật (`before_release`). Tạm dùng Kokoro int8 làm mặc định, Kitten nano làm gói Nhẹ, chuyển khi RTF > 1.0 hoặc RAM < 4 GB. Cách đo và phát hiện: `docs/spike-tts.md`.
  - Cần chủ dự án xem: Kitten không có giọng Anh-Anh nên AC2 chưa đạt đủ; từ điển của Kitten có thể lấy từ dữ liệu GPL (`docs/licenses.md`); `sherpa_onnx` 2.x bỏ espeak-ng và bỏ qua từ ngoài từ điển (ảnh hưởng US-02, US-08, US-16).
- [ ] [US-02](stories/US-02.md) Spike: license espeak-ng và phương án G2P (2 SP, Must)
  - Kết luận license quyết định cách đóng gói espeak-ng và LAME (US-32, US-40).
  - Kết luận: hướng (b), thay G2P bằng CMUdict (BSD) cộng luật tự viết; không dùng espeak-ng và các từ điển sinh từ nó. 200 từ đề thi: 0 từ sai ở cả hai giọng sau khi chỉnh, so với phiên âm do agent viết, chưa có người kiểm. Số đo và cách làm: `docs/spikes/us-02-g2p.md`; license: `docs/licenses.md`.
  - Cần chủ dự án xem: nghe thử giọng Anh-Anh vì được suy bằng luật; cách phát hành LAME trên iOS (US-32).
  - Việc cho story sau: US-07 tự host gói model đã bỏ `espeak-ng-data`; US-08 truyền âm vị thay vì chữ; US-16 đưa G2P vào `packages/text_prep`.
- [ ] [US-03](stories/US-03.md) Khởi tạo project Flutter, kiến trúc, CI (3 SP, Must)
  - Khung app, flavor `dev`/`prod`, hai package thuần Dart và CI đã có. AC1 còn nợ chạy trên máy Android thật và trên iOS (`before_release`); iOS mới được kiểm bằng build không ký trên CI.
  - Cần chủ dự án chốt: id `com.listeningstudio.app` (bản dev thêm `.dev`) là giá trị giữ chỗ, không đổi được sau khi phát hành lên store.
  - Mã dữ liệu đặt ở `lib/data/` theo `docs/agents/rules.md`, không phải `core/data` như mô tả story.
- [ ] [US-04](stories/US-04.md) App shell: điều hướng, theme, l10n (3 SP, Must)
  - Khung 3 tab, theme sáng/tối, l10n và widget dùng chung (`lib/ui/`) đã có. Còn nợ kiểm trên máy Android thật và iOS (`before_release`).
  - Trang `/dev/components` mở từ tab Cài đặt, chỉ có ở bản dev; thêm widget vào `lib/ui/` thì thêm mẫu vào trang này.
  - Cần chủ dự án xem: bảng màu tối do agent chọn vì `design/tokens.json` chỉ có màu sáng (`AppPalette.dark`).
  - Tab Giọng đọc và Cài đặt mới có trạng thái rỗng (US-09, US-36). Nút "Tạo bài nghe" ở Thư viện trống chờ US-11.
- [ ] [US-05](stories/US-05.md) Data layer: schema drift và repository (3 SP, Must)
  - Sáu bảng, repository, trang `/dev/db` (mở từ tab Cài đặt của bản dev) và test đã có. Còn nợ kiểm trên máy Android thật và iOS (`before_release`).
  - Đổi bảng: tăng `schemaVersion` ở `lib/data/database.dart`, chạy các lệnh ghi ở đầu `lib/data/tables.dart`, viết bước migration và test giữ dữ liệu. v1 → v2 thêm chỉ mục cho khoá ngoại.
  - Việc cho story sau: xoá nhân vật còn lượt thoại bị DB chặn, phải chuyển hoặc xoá lượt trước (US-17); xoá bài chỉ xoá bản ghi, chưa xoá tệp (US-38).
  - Cần chủ dự án chốt trước khi phát hành: Android Auto Backup và iCloud mặc định sao lưu DB, tức là nội dung bài nghe, lên tài khoản đám mây của người dùng. Tắt thì đúng quy tắc 1 theo nghĩa hẹp, nhưng đổi máy sẽ mất bài.

### Sprint 1 · Engine TTS & quản lý model (tuần 3–4, 18 SP)

Mục tiêu: app tải được model về, đọc được một câu bất kỳ bằng mọi giọng, và không làm đơ UI.

- [ ] [US-06](stories/US-06.md) Onboarding lần đầu và chọn gói giọng đọc (3 SP, Must)
  - Giới thiệu, màn chọn gói, nghe mẫu, cảnh báo 4G và banner ở Thư viện đã có. Còn nợ kiểm trên máy Android thật (nhãn đề xuất ở máy RAM 3 GB, cảnh báo khi dùng SIM) và iOS (`before_release`).
  - Đã chọn tải mà chưa cài xong thì lần mở sau vẫn hiện giới thiệu, đúng theo AC1; việc tải vẫn chạy tiếp phía sau (US-07).
  - Nợ đo máy thật (`before_release`): nghe mẫu lần đầu trễ khoảng 1,8 giây trên máy ảo, mục tiêu của journey là 1 giây.
  - "Bỏ qua" ở phần giới thiệu dẫn tới màn chọn gói. Link "Dùng giọng hệ thống" trong mockup O02 để lại cho US-37.
  - Cần chủ dự án xem: gói Chuẩn ghi 90 MB theo story, còn gói thử ở US-01 nén 109 MB. Màn hình nay lấy số từ manifest (US-07), chỉ dùng 90 MB khi chưa đọc được manifest; muốn đúng 90 MB thì phải bỏ bớt giọng khi đóng gói. Chữ và hình của màn giới thiệu 2 do agent soạn vì mockup chỉ có màn 1.
- [ ] [US-07](stories/US-07.md) Download manager cho model (5 SP, Must)
  - Trình tải, kiểm SHA256, giải nén, kiểm chỗ trống và thẻ tiến trình ở Thư viện đã có. Định dạng manifest và yêu cầu với máy chủ: `docs/model-manifest.md`.
  - Chưa kiểm với host thật: `modelManifestUrl` (`lib/core/models/model_config.dart`) là giá trị giữ chỗ nên app chưa tải được gói nào, mới chạy với máy chủ thử trong integration test. Khi chủ dự án chốt nơi host: đóng gói lại hai model không kèm `espeak-ng-data`, đăng, đổi địa chỉ, rồi tải thử cả hai gói.
  - Còn nợ máy thật (`before_release`): tải khi tắt màn hình, tắt hẳn app giữa lúc tải rồi mở lại (mới có test với trình tải giả), tắt và bật Wi-Fi giữa chừng trên máy có SIM, và toàn bộ phần iOS (tải nền, cờ không sao lưu iCloud, thông báo).
  - Còn nợ máy thật (`before_release`): cờ `requiresWiFi` khi máy đang dùng 4G thật, với plugin tải thật.
  - Chưa đồng ý dùng dữ liệu di động thì chỉ tải qua Wi-Fi, kể cả khi đang tải mà rớt sang 4G; thẻ ghi "Tạm dừng – chờ mạng · cần Wi-Fi", bấm vào để đổi ý.
  - Đã sửa: gói tải xong đúng khoảng 5 giây sau khi mở app bị `background_downloader` tưởng là đã mất và tải lại từ đầu (thừa dữ liệu, sót tệp tạm, đè thông báo "File tải về bị hỏng"). App tắt bước tự chạy lại của plugin (`doRescheduleKilledTasks: false`) và tự tải lại khi hệ thống đã bỏ tác vụ. Chưa kiểm trên iOS.
  - Đã sửa: bấm tải lần nữa (đồng ý 4G, bấm nhanh, huỷ rồi tải lại) trong lúc lần đầu còn xoá tệp cũ thì mỗi lần bấm tạo một tác vụ tải, tác vụ thừa không ai huỷ; huỷ lúc đó thì vẫn tải. Nay yêu cầu mới có hiệu lực ngay khi bấm, còn giao, tạm dừng, nối lại và huỷ tác vụ chạy lần lượt trong `ModelDownloadService`. Rút lại đồng ý 4G trước khi tác vụ chạy thì chờ chặn 4G xong mới chạy. Mới kiểm với trình tải giả và máy chủ thử trên máy ảo.
  - Trước khi lên App Store: `background_downloader` có mã đụng tới thư viện ảnh (tắt bằng biến môi trường `BYPASS_PERMISSION_IOS…` lúc build, hoặc khai báo trong `Info.plist`), và đọc dung lượng trống cần khai báo trong privacy manifest.
  - Việc cho story sau: US-08 lấy thư mục model từ `ModelStore.directory`; US-10 thêm tải gói thứ hai, xoá gói và cập nhật phiên bản (cài bản mới đã tự xoá bản cũ).
- [ ] [US-08](stories/US-08.md) TTS Engine service (isolate, queue, huỷ) (5 SP, Must)
  - `TtsEngine` (`lib/core/tts/`), backend Kokoro và Kitten, và trang `/dev/tts` (mở từ tab Cài đặt của bản dev) đã có. Cách chạy với gói model cục bộ: `docs/model-manifest.md`.
  - Còn nợ máy thật (`before_release`): đo 60 fps bằng DevTools khi chạy stress test (AC2), RTF, RAM trước và sau khi giải phóng model, và việc giải phóng khi app ở nền quá 5 phút. Chưa chạy trên iOS.
  - Cần chủ dự án biết: hệ điều hành có thể đóng băng app ở nền (iOS, Android 11 trở lên), khi đó hẹn giờ 5 phút không chạy nên RAM của model chưa được trả. App quay lại sau hạn thì luôn giải phóng rồi nạp lại ở câu kế tiếp.
  - Chạy tay trên máy ảo Android (commit 2f6a7fc, model Kitten, không có trong integration test vì test không tự bấm Home được): bấm Home rồi quay lại 3 lần thì model chỉ nạp 1 lần (trước khi sửa là 4 lần). Ở nền 5,5 phút thì hệ điều hành đã đóng băng app: model chỉ được giải phóng lúc app được đánh thức, không phải đúng phút thứ 5.
  - Integration test chứng minh trình phát chạy hết câu trên máy ảo, không chứng minh nghe đúng; cần người nghe thử ở `/dev/tts`.
  - App ở nền mà đang tạo bài thì không giải phóng model; 5 phút tính lại từ khi đọc xong câu cuối.
  - Huỷ: câu đang đọc chạy hết và trả về đủ, các câu sau báo huỷ. Engine không ghi cache; US-24 chỉ ghi âm thanh engine trả về.
  - Từ US-16, câu có từ lạ vẫn được đọc và kèm danh sách từ lạ; chỉ câu không có từ nào đọc được mới báo lỗi. Câu quá 500 âm vị được cắt rồi nối lại, vì Kitten làm sập app từ khoảng 505.
  - Tạm thời cho đến Gate 1, đặt ở `lib/core/tts/tts_config.dart`: số luồng bằng nửa số nhân, tối đa 4.
- [ ] [US-09](stories/US-09.md) Màn Giọng đọc: danh sách và nghe thử (3 SP, Must)
  - Danh sách giọng của gói đang dùng, lọc, nghe thử với ô Câu thử, giọng yêu thích và trạng thái chưa có gói đã có.
  - Còn nợ máy thật (`before_release`): bấm ▶ tới lúc có tiếng ≤ 1,5 giây (lần đầu còn phải nạp model), và chạy trên iOS. Cần người nghe thử từng giọng; integration test chỉ chứng minh trình phát chạy.
  - Gói Chuẩn có 10 giọng đã chọn ở US-01, không phải 28 như mockup (không có Lily, Lewis); màn hình ghi số giọng thật. Tên giọng gói Nhẹ lấy từ `config.json` của Kitten. Cài cả hai gói thì hiện gói Chuẩn cho đến khi US-10 có gói mặc định.
  - Ô Câu thử qua `TextPrep` (US-16): đọc được số, giờ, tiền; từ lạ vẫn đọc và hiện "Từ lạ, hãy nghe lại".
  - Góp ý từ review, chưa làm: đổi bộ lọc làm ẩn giọng đang phát thì không còn nút dừng giọng đó trên màn hình.
- [ ] [US-10](stories/US-10.md) Quản lý model: dung lượng, xoá, đổi mặc định (2 SP, Should)
  - Màn Gói giọng đọc (mở từ Cài đặt) đã có đủ 4 AC: dung lượng đo từ đĩa, tải thêm, cập nhật, đặt mặc định, xoá gói, xoá cache. Đã xử lý hai việc chuyển từ review US-07 về `setAllowMobile`: quá hạn thì thẻ tải báo lỗi và thử lại được, bỏ phép 4G mà chưa áp dụng được thì dừng tải.
  - Gói cài trước là mặc định. Giọng đã gán (`characters.voice_id`) không bao giờ bị ghi đè; giọng thật sự đọc được quy đổi lúc dùng bằng `equivalentVoices` (`lib/core/tts/tts_voices.dart`) theo gói mặc định: giữ giới tính, không để hai nhân vật trùng giọng, rồi mới đến accent. Đổi về gói cũ thì ra đúng giọng cũ.
  - Việc cho story sau: US-24 ghi tệp vào `AudioCacheStore.directory` (thư mục cache của hệ điều hành, có thể bị hệ điều hành dọn, nên phải kiểm tệp còn hay không). Khoá cache dùng giọng và model đã quy đổi, không dùng giọng đã gán.
  - Công tắc "Giọng hệ thống làm dự phòng" trong mockup T02 thuộc US-37, chưa làm.
  - Còn nợ máy thật (`before_release`): chạy lại hành trình trên máy Android và iOS thật.

### Sprint 2 · Thư viện project & đoạn văn (tuần 5–6, 19 SP)

Mục tiêu: giáo viên tạo được bài nghe dạng đoạn văn bằng cách gõ tay hoặc import .txt/.docx, và văn bản đã được chuẩn hoá sẵn cho TTS.

- [ ] [US-11](stories/US-11.md) Màn Thư viện project (3 SP, Must)
  - Danh sách, tìm, lọc theo loại, sắp xếp, tạo bài và màn soạn tối thiểu (chỉ sửa tiêu đề) đã có. Còn nợ máy thật (`before_release`): cuộn 200 bài trên máy Android và iOS thật.
  - Nhãn audio trên thẻ đã theo trạng thái thật (US-23). Nút nghe trên thẻ có từ US-25, hiện khi bài đã có âm thanh, kể cả bản cần tạo lại. Menu ⋮ trên thẻ chờ US-38.
  - Hai nút "bắt đầu từ file" ở bảng ＋ và mô tả có nhắc import đã thêm cùng US-19.
  - Thời lượng trên thẻ và ở màn soạn dùng chung `estimateDuration` (`lib/domain/reading_time.dart`): 150 từ/phút ở tốc độ 1×, theo tốc độ từng người đọc, cộng các khoảng nghỉ (US-26) và thời gian của tag; số từ không tính cú pháp tag (US-27).
  - Sửa nhân vật hay lượt thoại nay đổi `projects.updated_at` ngay trong repository.
- [ ] [US-12](stories/US-12.md) Editor đoạn văn (5 SP, Must)
  - Khung soạn tự lưu, số liệu, xem trước dạng câu, giới hạn 5.000 từ và hoàn tác/làm lại đã có. Còn nợ máy thật (`before_release`): gõ mượt trong bài 5.000 từ, và tắt app từ màn đa nhiệm ngay sau khi gõ, trên Android và iOS.
  - Tự lưu trong vòng 1 giây sau khi gõ, kể cả khi gõ liên tục, khi rời màn và khi app rời tiền cảnh. App sập đúng lúc đang gõ thì mất tối đa khoảng 1 giây chữ cuối.
  - Góp ý nhỏ từ review, chưa sửa: gõ Telex làm chuỗi ngắn lại (`aa` → `â`) bị `TextHistory` coi là xoá nên bước hoàn tác vụn; dán trong nửa giây sau khi gõ thì gộp chung một bước. Mở menu ⋮ đúng lúc đang chờ lưu để rời màn thì `pop()` đóng menu thay vì màn soạn.
  - Bài mới đặt con trỏ ở khung soạn theo journey US-12; journey US-11 muốn tiêu đề được chọn sẵn, nên chạm vào tiêu đề lần đầu sẽ chọn cả để gõ đè.
  - Phần của mockup E01 chờ story khác: thẻ người đọc, nút cài đặt bài (US-26), nút chèn tag (US-27, đã có). Còn thiếu gạch đứt và dòng "sẽ đọc là…" cho số, giờ ngay trong khung soạn: không nằm trong AC của story nào. Xem trước dạng câu đã hiện "Đọc là" (US-16).
  - Mỗi đoạn là một dòng `segments`, giữ cả dòng trống ở cuối; đọc và ghi qua `SegmentRepository.readPassage`/`savePassage`.
- [ ] [US-13](stories/US-13.md) Import .txt (2 SP, Must)
  - Import từ ⋮ và "Mở bằng" đã có trên Android. Còn nợ máy thật (`before_release`): mở file .txt từ Zalo và Files trên Android, iPhone. Phần iOS (`AppDelegate.swift`, `SceneDelegate.swift`, `Info.plist`) chưa build lần nào vì cần Mac.
  - "Mở bằng" chỉ nhận tệp mà app kia khai là `text/plain`. Nếu Zalo gửi .txt với kiểu khác thì app không hiện trong danh sách; kiểm khi có máy thật.
  - Lớp chặn URI ở native (`OpenedFiles.isShared`) chưa có test tự động; US-14 không sửa lớp này.
  - File không phải UTF-8 hay UTF-16 được đọc theo Windows-1252 như story ghi. File tiếng Việt cũ lưu bằng Windows-1258, TCVN3 hay VNI sẽ ra sai dấu; tiếng Anh không ảnh hưởng.
  - Giới hạn 5.000 từ tính trên file. Chèn vào cuối mà cả bài vượt 5.000 từ thì vẫn chèn, màn soạn hiện cảnh báo sẵn có.
- [ ] [US-14](stories/US-14.md) Import .docx (3 SP, Must)
  - Import và "Mở bằng" .docx đã có trên Android. Còn nợ (`before_release`): đo file 50 trang dưới 2 giây trên máy tầm trung; import một file do Google Docs xuất thật, vì mẫu trong `test/fixtures/import/` là dựng tay; "Mở bằng" trên máy thật và iOS.
  - Dấu nháy cong, gạch ngang dài giữ nguyên trong khung soạn vì chữ hiển thị là bản gốc; đổi cho TTS là việc của `TextPrep` (US-16).
  - Cách xử lý phần AC không nói: dấu đầu dòng (•) bị bỏ, chữ trong text box được lấy và đứng trước đoạn chứa nó, ngắt dòng mềm thành xuống dòng, chữ đã xoá khi bật Track Changes không được lấy, footnote bị bỏ.
  - Giới hạn: file .docx 20 MB, `document.xml` 16 MB sau giải nén; quá mức sau báo "Không đọc được file này".
  - Mất mà không báo cho giáo viên: ký hiệu chèn bằng Insert → Symbol (`w:sym`) và công thức toán.
  - Chưa làm: chữ ẩn (Hidden) vẫn được lấy; file có phần chính không tên `word/document.xml` (một số bản Word trên web) báo không đọc được.
- [ ] [US-15](stories/US-15.md) Xử lý file không hỗ trợ và file lỗi (1 SP, Must)
  - Hộp thoại, bảng hướng dẫn 3 bước và log lỗi đã có trên Android. Còn nợ (`before_release`): đi hết journey trên máy Android thật và iPhone.
  - Hộp thoại .xls chỉ dẫn lưu sang .xlsx hoặc .csv, kèm câu "rồi import lại" từ khi US-19 đọc được hai loại đó.
  - App không đăng ký "Mở bằng" cho .doc và .xls, để không hiện trong danh sách app mở được các tệp đó. Tệp cũ mà app kia gửi với kiểu .docx hoặc text thì vẫn ra hướng dẫn.
  - Hình minh hoạ vẽ bằng widget, không phải ảnh chụp Word. Tên mục menu theo AC ("Lưu thành"); chưa đối chiếu với Word và WPS bản tiếng Việt.
  - Log gồm nguồn, loại lỗi và tên kiểu của lỗi gốc, ghi vào log hệ điều hành (`logImportError`), không lưu thành tệp.
- [ ] [US-16](stories/US-16.md) Text normalizer và tách câu (5 SP, Must)
  - `packages/text_prep` có tách câu, chuẩn hoá (`explain`), G2P và 251 vector (310 câu). Trang `/dev/textprep`, ô Câu thử, `/dev/tts` và Xem trước dạng câu đều dùng chung. Test chạy bằng `dart test packages/text_prep`, không phải `flutter test test/text_prep` như journey ghi.
  - Còn nợ (`before_release`): người nghe thử bản đọc trên máy thật Android và iOS, nhất là tên Việt và giọng Anh-Anh. Bảng tên Việt, bảng ngoại lệ và câu trong vector do agent viết, chưa có người kiểm.
  - AC4 đo trên máy phát triển: 5.000 từ dày số và giờ mất khoảng 124–152 ms (bản biên dịch sẵn, tính cả tách câu). Chưa đo trên điện thoại, nơi có thể chậm hơn vài lần (`before_release`). Màn hình chỉ gọi `explain` cho câu đang hiện; US-23 phải chạy nó ngoài main isolate.
  - Từ lạ: chữ Latinh được đọc đoán theo mặt chữ; chữ Hán, emoji thì bỏ. Cả hai đều nằm trong `PcmAudio.unknownWords`. US-23 và US-24 phải lưu danh sách này cùng audio và báo cho giáo viên, kể cả khi câu lấy từ cache.
  - Câu quá 400 ký tự được cắt ở dấu câu ngay trong `splitSentences`. Backend cắt tiếp theo số âm vị (tối đa 500) rồi nối âm thanh, nên câu nào cũng đọc được.
  - Cách đọc đã chọn khi tài liệu không nói: số có "and" kiểu Anh; ngày `5/6/2024` hiểu là ngày trước tháng; số điện thoại và mã đọc từng số, 0 là "oh"; số bốn chữ số từ 1100 đến 2099 đọc như năm; 13:00 là "thirteen hundred".
  - Giờ viết bằng dấu chấm (`7.30`) đoán theo chữ xung quanh: đi sau at, until, from, to…, trong khoảng, hay trước "train", "bus". `It is 7.30 now` vẫn đọc như số thập phân; giáo viên viết `7:30` thì luôn đúng. Mã từ ba nhóm số nối gạch đọc từng chữ số; hai nhóm (`12-34`) vẫn là khoảng.
  - Chưa làm: `£30-40k` đọc thành "thirty pounds to forty K"; khoảng chữ cái `A–C` đọc như chỗ ngắt; viết tắt thứ, tháng không có dấu chấm và đứng một mình (`in Aug`, `I met Mon`) giữ nguyên.
  - Góp ý từ review, chưa làm: "from 5.50 to 6.50 in IELTS" và "pages 3.10 to 3.20" bị đọc như giờ; lời thoại nháy đơn kéo qua nhiều câu ("'Call me. My room is 5'.") đọc thành "five feet"; "Pages 10-12-14", "30-40-50 rule" đọc từng chữ số; "Call 1800 123 456" đọc như số thường; "Monday–Friday..." ra hai dấu chấm.
  - Việc cho US-24: khoá cache gồm `g2pVersion`. Từ US-27, câu của bài đi qua `readSentence`, nơi tách tag rồi mới gọi `explain`.
  - Giới hạn: từ đồng tự (lead, live, record, wind) vẫn chỉ có một cách đọc; giáo viên sửa bằng từ điển của US-29. Tên Việt trùng từ tiếng Anh (Son, Van, My, Ha) chỉ đọc kiểu Việt khi đứng cạnh tên Việt khác.

### Sprint 3 · Hội thoại (tuần 7–8, 14 SP)

Mục tiêu: giáo viên soạn được hội thoại 2–4 nhân vật, bằng tay hoặc import từ Excel/CSV, có preview và cảnh báo lỗi trước khi import.

- [ ] [US-17](stories/US-17.md) Quản lý nhân vật hội thoại (2–4) (3 SP, Must)
  - Dải chip, thêm, đổi tên, xoá (chuyển hoặc xoá lượt trong một transaction) và bong bóng thoại chỉ đọc đã có. Còn nợ (`before_release`): đi hết journey trên máy Android thật và iPhone.
  - Chạm hay bấm giữ chip đều mở bảng có Đổi tên và Xoá. Còn 2 nhân vật thì mục Xoá bị tắt kèm lý do. Nút + đứng đầu dải như mockup E02, có chữ "Nhân vật" như story.
  - Màu lưu ở cột `characters.color_index` (schema v4), không tính theo thứ tự, nên xoá người khác không làm đổi màu. Nhân vật mới lấy màu còn trống và tên theo màu đó (A, B, C, D). Migration thêm A và B cho hội thoại cũ chưa có nhân vật nào.
  - Màu đầu tiên là tím theo `design/tokens.json` và mockup; journey của story ghi "xanh".
  - Giới hạn 2–4 nhân vật và quy tắc tên nằm trong `CharacterRepository`, báo `CharacterException`. Import thay cả nhóm nhân vật qua `prepareCast` (US-19).
  - Trình phát (US-25) lấy màu bằng `CharacterColors.of(context).colors[character.colorIndex]` hoặc dùng `CharacterAvatar`; phần trình phát của AC5 đã có test ở US-25.
  - Góp ý từ review, chưa sửa: "Hoà" và "Hòa" (hai kiểu đặt dấu) đang được coi là hai tên khác nhau.
- [ ] [US-18](stories/US-18.md) Editor hội thoại (5 SP, Must)
  - Thanh soạn, sửa, kéo đổi thứ tự, vuốt xoá có Hoàn tác, thời lượng từng lượt, thanh thông tin và tự lưu đã có. Còn nợ máy thật (`before_release`): cuộn và kéo trong bài 300 lượt trên máy Android và iOS; bàn phím ngoài thật; đi hết journey trên iPhone.
  - Chạm vào một lượt thì thanh soạn chuyển sang "Sửa lượt n", chữ tự lưu như US-12; xoá trống thì giữ chữ cũ. Sửa xong thì chữ đang gõ dở của lượt mới hiện lại.
  - Chữ gõ dở chưa bấm Thêm nằm ở bảng `turn_drafts` (schema v5), không tính vào số lượt, số từ và không được tạo âm thanh. US-38 nhân bản bài thì quyết định có chép dòng này không.
  - Bong bóng trái hay phải theo màu của nhân vật nên không đổi khi xoá người khác. Ngoại lệ: chỉ còn hai người vốn cùng một bên thì người có màu sau sang bên kia.
  - Dán nhiều dòng thành một lượt có xuống dòng, không tách thành nhiều lượt; tách lượt từ file là việc của US-19.
  - Chừa chỗ: nút nghe thử từng lượt (US-22) đặt trong `_Turn`, giữa bong bóng và tay cầm; nút "Nhân vật và giọng" (US-21) đặt ở `AppBar.actions`.
  - Chưa làm vì không có trong AC: nút hoàn tác/làm lại khi gõ và Xem trước dạng câu cho hội thoại.
  - Góp ý từ review, chưa làm: kéo thả lượt thoại chưa có hành động "chuyển lên/xuống" cho TalkBack và VoiceOver (`dialogue_editor.dart`, `_list`); gõ lại y hệt trong vài mili giây sau khi bấm Thêm thì bản nháp có thể không được ghi.
- [ ] [US-19](stories/US-19.md) Import hội thoại từ .xlsx/.csv (5 SP, Must)
  - Import từ ⋮, từ bảng ＋ và "Mở bằng" đều qua màn Xem trước; chỉ khi bấm Import mới ghi, trong một transaction. Còn nợ (`before_release`): "Mở bằng" từ Zalo, Files và đi hết journey trên máy Android thật và iPhone; file do WPS và Google Sheets xuất thật, vì mẫu hiện có đều từ Excel 16.
  - Chủ dự án duyệt ngày 2026-12-26: đọc .xlsx bằng `archive` + `xml`, không dùng package `excel` (bản 4.0.6 không chạy cùng `archive` 4 và `xml` 7 mà import .docx đang dùng). AC1 và `AGENTS.md` đã sửa theo.
  - Màn Xem trước có thêm danh sách "Nhân vật tìm thấy" mà mockup E03 không vẽ, vì story cần chỗ gộp và bỏ tên. Bỏ một tên thì mọi lượt của tên đó bị bỏ qua.
  - Bài đang có nội dung thì hỏi Thay thế hay Chèn trước khi xem trước. Khi chèn, nhân vật sẵn có tính vào giới hạn 4 và không bỏ được, nhưng gộp được tên trong file vào họ. Khi thay thế, người trùng tên giữ giọng và màu.
  - File chỉ có một nhân vật thì thêm một nhân vật mặc định, vì hội thoại cần ít nhất hai người.
  - Giới hạn: .csv 1 MB; .xlsx 20 MB và 32 MB sau giải nén; 10.000 dòng; 5.000 từ; tên 30 ký tự. Sheet ẩn và sheet trống không hiện để chọn.
  - Dấu phân cách của .csv (phẩy, chấm phẩy, tab) lấy theo dấu đứng ngay sau ô đầu tiên của đa số dòng; giáo viên chưa tự đổi được. Tên có dấu phẩy ở đa số dòng của tệp phân cách bằng chấm phẩy (`Lee, Tom;Hi`) thì đoán sai.
  - Có tiêu đề "Lời thoại | Nhân vật" thì đọc hai cột theo tiêu đề. Cột đảo mà không có tiêu đề thì không tự đổi; danh sách tên và dòng xem trước cho thấy ngay.
  - Lời thoại trong .csv có đúng dấu phân cách mà không đặt trong nháy kép thì phần sau bị coi là cột thừa và mất; file do Excel lưu luôn có nháy kép.
  - Chưa làm, từ review: nháy kép mở mà không đóng trong .csv làm các dòng sau gộp vào một lượt, không có cảnh báo riêng (chỉ thấy ở màn Xem trước); ô ngày trong .xlsx dùng hệ ngày 1904 (Excel cho Mac cũ) sẽ lệch 1.462 ngày.
- [ ] [US-20](stories/US-20.md) Tải file Excel mẫu (1 SP, Should)
  - "Tải file mẫu" có ở menu ⋮ của màn soạn hội thoại và ở màn Xem trước import; file dựng bằng mã trong app (`dialogue_template.dart`), chạy được khi mất mạng. Import lại chính file đó được đủ 6 lượt.
  - Còn nợ (`before_release`): mở file bằng Excel, WPS và Google Sheets thật (mới đọc thử bằng openpyxl và calamine); share sheet có Zalo, Gmail trên máy Android thật; đi hết journey trên iPhone.
  - Share sheet của Android không có sẵn lựa chọn lưu vào máy, nên app thêm mục "Lưu vào Tệp" (`SaveFileActivity.kt`), mở trình lưu của hệ thống và không cần quyền bộ nhớ. iOS có sẵn mục này. Mục có ở mọi lần chia sẻ đúng một tệp qua `share_plus`, nên US-33 và US-35 dùng lại được qua `shareSheetProvider`; gửi hai tệp cùng lúc thì chưa có.
  - Chữ của sheet "Hướng dẫn" nằm ở cột C, vì import chỉ đọc cột A và B: màn Xem trước không hiện sheet đó để chọn nhầm.
  - Nhánh hết chỗ khi đang ghi vào nơi giáo viên chọn (xoá tệp dở, báo lỗi) chưa thử bằng ổ đầy thật; mới thử bằng cách làm mất tệp nguồn trên máy ảo.

### Sprint 4 · Gán giọng & tạo âm thanh (tuần 9–10, 20 SP)

Mục tiêu: có bản demo end-to-end. Giáo viên soạn bài, gán giọng, bấm Tạo âm thanh rồi nghe được bài hoàn chỉnh ngay trong app.

- [ ] [US-21](stories/US-21.md) Gán giọng cho nhân vật và đoạn văn (3 SP, Must)
  - Bảng "Nhân vật & giọng" (nút micro ở màn soạn hội thoại, thẻ "Người đọc" ở màn soạn đoạn văn), bảng chọn giọng và dấu "Cần tạo lại" đã có đủ 5 AC. Còn nợ (`before_release`): đi hết journey trên máy Android thật và iPhone; cần người nghe thử vì test chỉ chứng minh trình phát chạy.
  - App gán giọng lúc mở bài và mỗi khi có thêm nhân vật (`assignMissingVoicesProvider`), nên bài mới, bài import và bài cũ đi chung một đường. Việc này không đổi thời gian sửa của bài. Quy tắc nằm ở `assignVoices` (`lib/core/tts/voice_assignment.dart`).
  - Journey nêu Lily và Lewis; gói Chuẩn không có nên app dùng Isabella và Fable. Bảng chọn giọng xếp giọng cùng giới và cùng vùng trước, không lọc sẵn như mockup B03. Chưa có ô "Tìm giọng" của mockup vì chỉ có 10 giọng và đã có bộ lọc.
  - Không trùng giọng được ưu tiên hơn đúng vùng: gói Chuẩn chỉ có 2 giọng nữ Anh-Anh, người nữ thứ ba giữ giọng Mỹ và bảng nói vì sao. Gói Nhẹ chỉ có giọng Mỹ nên nút Anh và Trộn bị tắt. Đoạn văn có một người đọc nên không có nút Trộn.
  - Giáo viên chọn giọng khi đang dùng gói Nhẹ thì giọng gói Nhẹ thay giọng đã gán; chỉ đổi gói thì không bao giờ ghi đè.
  - Từ US-23, bài chưa từng tạo âm thanh thì đổi giọng vẫn hiện "Chưa tạo audio", không hiện "Cần tạo lại".
  - Schema v6: `projects.voice_id` (người đọc của đoạn văn) và `segments.audio_stale`. Vùng giọng của bài nay là `ProjectAccent` (Mỹ, Anh, Trộn), lưu ở cột `accent` cũ.
- [ ] [US-22](stories/US-22.md) Nghe thử từng câu / lượt thoại (3 SP, Must)
  - Nút ▶ cạnh từng lượt thoại và từng câu ở "Xem trước dạng câu" đã có: đọc trọn lượt theo từng câu, bấm câu khác thì huỷ, có cache. Còn nợ (`before_release`): AC1 (≤ 1,5 giây) phải đo trên máy tầm trung thật; người nghe thử; đi hết journey trên máy Android thật và iPhone.
  - Đo trên máy ảo với gói Chuẩn, từ lúc bấm tới lúc có tiếng: câu 11 từ khi model đã nạp 6,1 giây, lần đầu tiên kể cả nạp model 7,1 giây (câu 2 từ), lấy từ cache 0,17 giây. Gần như toàn bộ là thời gian model sinh giọng, nên AC1 phụ thuộc RTF của máy thật (US-01). Cần chủ dự án xem: máy thật không đạt 1,5 giây thì phải chọn gói Nhẹ hoặc sửa AC. Máy sinh chậm hơn tốc độ đọc thì lượt nhiều câu có khoảng chờ giữa hai câu, nút hiện vòng xoay.
  - Sửa chữ, xoá, đổi người nói, đổi giọng, mở bảng khác, rời màn hoặc xuống nền thì dừng tiếng. Đổi chỗ lượt thì vẫn nghe tiếp. Đang sửa mà bấm ▶ thì đọc đúng chữ vừa gõ.
  - Câu model đang đọc dở không ngắt được (US-08), nên bấm câu khác phải chờ nó đọc xong; câu đó vẫn vào cache.
  - Chỗ nối cho story sau: `SentenceAudio.load` (`lib/core/audio/sentence_audio.dart`) lấy âm thanh một câu từ cache hoặc engine, US-23 gọi nó với `TtsPriority.render`; `speed` là phần trăm dạng số nguyên (US-26).
  - Review US-21 nêu máy chỉ có gói Nhẹ có thể bị gán giọng gói Chuẩn khi trạng thái gói chưa tải xong (`project_voices.dart`): không xảy ra, vì `main` mở xong trình tải rồi mới mở app nên gói mặc định đã biết từ khung hình đầu. Đã sửa góp ý còn lại: bấm mở bảng giọng khi dữ liệu còn đang đọc thì chờ thay vì báo lỗi.
  - Chưa làm, ngoài phạm vi: chip nhân vật (`character_strip.dart`) có thao tác bấm giữ nhưng nút trợ năng đó không có nhãn cho TalkBack.
- [ ] [US-23](stories/US-23.md) Pipeline tạo bài nghe (render, ghép, tiến trình) (8 SP, Must)
  - Tạo bài, hàng đợi, màn tiến trình, dịch vụ nền Android, WAV + `timeline.json` và trạng thái "Đã tạo"/"Cần tạo lại" đã có. Còn nợ (`before_release`): AC2 và AC6 trên máy Android tầm trung thật; toàn bộ phần iOS (chạy tiếp khoảng 30 giây, tạm dừng, chạy tiếp, thông báo) mới viết, chưa chạy.
  - AC6 đo trên máy ảo (API 36, 6 nhân, RAM 2 GB còn trống 365 MB, tải 3,65; máy dev tải 1,95), gói Chuẩn: đoạn văn 510 từ mất 248 giây cho 155 giây âm thanh, phần lớn thời gian màn hình tắt, app dùng khoảng 740 MB RAM. Tức 1,6 lần độ dài bài, chậm hơn mốc 3 phút. Máy ảo không đại diện cho máy tầm trung. Cần chủ dự án xem: máy thật không đạt thì phải chọn gói Nhẹ hoặc sửa AC.
  - AC2 kiểm trên máy ảo: bấm Home, tắt màn hình, thông báo tăng từ 6% lên 13% rồi 20%, xong thì báo "Đã tạo xong" và dịch vụ dừng. Từ chối quyền thông báo thì vẫn tạo được. Bấm Back ở màn đầu khi đang tạo thì app ra nền chứ không đóng.
  - Mỗi lần tạo là một thư mục riêng trong `project_audio/` của Application Support; bảng `project_audios` (schema v8) trỏ tới thư mục đang dùng. Tạo hỏng, bị huỷ hay app bị tắt thì bản cũ còn nguyên; thư mục thừa được dọn ở lần tạo sau, nên xoá bài chưa trả chỗ ngay.
  - Vuốt app khỏi màn đa nhiệm thì việc tạo dừng, câu đã đọc vẫn trong cache. Android 15 trở lên giới hạn dịch vụ nền 6 giờ mỗi ngày.
  - Lên Google Play phải khai lý do dùng foreground service loại `mediaProcessing` và `dataSync` trong Play Console (US-41).
  - Chưa có cân bằng âm lượng giữa các giọng (US-30), nên bước thứ ba của mockup R01 ghi "Ghép các câu và lưu bài".
- [ ] [US-24](stories/US-24.md) Cache audio theo câu (3 SP, Must)
  - Từ US-22: khoá `audioCacheKey` (chữ sau `TextPrep`, giọng, tốc độ, model, phiên bản, `g2pVersion`), `AudioCacheStore.read`/`write` (`lib/core/audio/audio_cache.dart`), cột `audio_cache.unknown_words` (schema v7) và test cho khoá, có/không có trong cache, tệp mất hoặc hỏng, ghi dở.
  - Đã có đủ 4 AC: giới hạn 500 MB đo theo tệp thật, dọn LRU, giữ câu đang dùng, dòng "Tạo lại N câu" ở màn tiến trình và log chỉ có số câu (`render: 24 sentences, 1 synthesized`). Còn nợ (`before_release`): đi hết journey trên máy Android thật và iPhone.
  - Khoá có thêm `g2pVersion` so với story, vì đổi cách ra âm vị là đổi âm thanh; giữ nguyên khoá cũ nên cache đang có không mất.
  - Thời điểm dùng gần nhất là thời điểm sửa của tệp, cập nhật ngay khi đọc tệp, nên không cần cột mới và không ghi DB cho từng câu. Độ chính xác là một giây.
  - `AudioCacheStore` chạy mọi việc đụng tới tệp lần lượt; việc dọn chạy khi mở cache, khi ghi quá giới hạn và khi thả các câu đang giữ. Bài đang tạo và lượt đang nghe thử giữ câu của mình bằng `hold`, nên cache có thể tạm vượt giới hạn cho tới khi xong. Nút "Xoá cache" vẫn xoá hết, kể cả câu đang giữ; bài đang tạo thì đọc lại phần thiếu.
  - Dòng "Tạo lại N câu" chỉ hiện khi bài đã từng có âm thanh. Từ US-25, câu có tệp mất hoặc hỏng cũng được đếm (đọc header và độ dài tệp), và cache đầy thì dọn xuống 90% giới hạn để không quét lại sau mỗi câu.
  - Đã sửa góp ý review US-23: bài xong khi trình phát bài khác che màn tiến trình, bấm "Mở" nghe rồi Back thì không mở trình phát lần nữa.
- [ ] [US-25](stories/US-25.md) Trình phát bài nghe trong app (3 SP, Must)
  - Đã có đủ 4 AC và nút nghe trên thẻ Thư viện. Còn nợ (`before_release`): đo AC1 và đi hết journey trên máy Android thật (loa, tai nghe Bluetooth, cuộc gọi, rút tai nghe, màn hình khoá có mật khẩu); toàn bộ phần iOS (`UIBackgroundModes` audio, màn hình khoá) mới viết, chưa chạy.
  - AC1 đo trên máy ảo API 36, từ lúc có tiếng tới lúc khung hình mới vẽ xong: trễ 15–90 ms ở 0,75x, 1,0x và 1,25x, gần cuối bài 10 phút, sau khi nhảy câu, và khi nghe liền cả bài ở 1,25x (không trôi). Đổi tốc độ khi đang phát từng lệch tới khoảng 250 ms, đã sửa bằng cách nhảy lại đúng chỗ sau khi đổi. Số đo chưa tính độ trễ của loa.
  - Khoảng lặng thuộc về câu đứng trước, cho tới mẫu đầu tiên của câu sau (`Timeline.sentenceAt`).
  - AC2 kiểm trên máy ảo: bấm Home và tắt màn hình vẫn phát; `dumpsys media_session` có tên bài; dừng, phát, tua được từ khay thông báo; chuông hẹn giờ reo thì dừng và không tự phát lại; Back, mở lại và vuốt tắt app đều đúng. Máy ảo không đặt khoá màn hình nên chưa thấy thẻ trên chính màn hình khoá.
  - Dùng `audio_service` thay vì `just_audio_background`, vì gói sau chỉ cho một `AudioPlayer` còn app có ba. Phím phát và phím dừng riêng của tai nghe đều bị gói này coi là "đổi trạng thái"; cần thử với tai nghe thật.
  - Chỗ nghe dở lưu ở `project_audios.position_ms` (schema v9), khoảng 5 giây một lần và khi dừng, nhảy, ra nền, rời màn. Tạo lại bài hoặc nghe hết bài thì về 0. Rời màn là dừng; tốc độ nghe không lưu.
  - Mọi trình phát mới phải gọi `playbackTurn.take` trước khi kêu để không chồng tiếng.
  - Nút "Xuất file" đặt ở đáy `PlayerScreen` khi làm US-33. Lên Google Play phải khai thêm foreground service loại `mediaPlayback` (US-41).

### Sprint 5 · Tuỳ chỉnh bài nghe (tuần 11–12, 17 SP)

Mục tiêu: bài nghe có cấu trúc và nhịp đọc giống đề thi thật, đọc đúng tên riêng, đánh vần và số điện thoại.

- [ ] [US-26](stories/US-26.md) Tuỳ chỉnh tốc độ và khoảng nghỉ (3 SP, Must)
  - Đã có đủ 4 AC. Còn nợ (`before_release`): đi hết journey trên máy Android thật và iPhone; nghe so sánh các mức tốc độ bằng loa thật.
  - Tốc độ lưu bằng số nguyên phần trăm (85 là 0.85x), chỉ đổi sang số thập phân ở `SentenceAudio`, nên mỗi nấc đúng một khoá cache; 1.0x giữ nguyên khoá cũ.
  - Nhân vật lưu độ lệch so với tốc độ chung (`characters.speed_offset`), không lưu tốc độ tuyệt đối: đổi tốc độ chung thì tương quan giữa các nhân vật giữ nguyên và không bao giờ lệch quá 0.15. Tốc độ thật luôn nằm trong 0.7–1.2; chạm biên rồi kéo về thì độ lệch cũ trở lại.
  - "Cần tạo lại" do tốc độ và "Chỉ cần ghép lại" được suy ra khi đọc, không đánh dấu: so `segments.rendered_speed` và `project_audios.settings_json` (schema v10) với cài đặt hiện tại. Nhờ vậy đổi về như cũ thì bài lại là mới, và đổi cài đặt giữa lúc tạo thì bài không thành "Đã tạo". Sửa chữ, giọng, người nói vẫn dùng `markAudioStale`.
  - Chỉ đổi khoảng nghỉ thì ghép lại từ WAV và timeline đang có, không cần cache, cũng không cần gói giọng (gói đã xoá vẫn ghép được); chỗ nghe dở chuyển theo đúng câu. Tệp cũ mất hoặc hỏng thì tạo như thường.
  - Nghỉ đầu và cuối bài là một thanh trượt, hai đầu bằng nhau, mặc định 0 giây. Mẫu: A2 0.85x, câu 1.0 giây, lượt 1.5 giây; B1 0.95x, 0.6, 1.0 (theo mockup B04); B2+ 1.0x, 0.3, 0.6. Story chỉ cho tốc độ và nghỉ câu của A2, các số còn lại tự chọn. Mẫu không đổi nghỉ đầu, cuối và tốc độ riêng của nhân vật.
  - Nút trong mockup ghi "Lưu làm mặc định", app ghi "Đặt làm mặc định cho bài mới" theo AC3. Phần "Cấu trúc bài thi" của B04 thuộc US-28.
  - Ước tính 150 từ/phút dài hơn thực tế: US-23 đo 510 từ thành 155 giây, tức khoảng 197 từ/phút kể cả nghỉ. Chưa đổi vì mới đo một bài; cân nhắc chỉnh khi có số đo của nhiều giọng.
  - Đã sửa góp ý review US-25: nhảy hoặc đổi tốc độ nghe khi trình phát còn đang nạp không còn bị mất; phần tính vị trí của `lesson_player.dart` có test bằng đồng hồ giả.
  - Chưa sửa góp ý review US-25: `MainActivity.kt` `cleanUpFlutterEngine` dừng `RenderService` khi màn hình đóng, dù engine còn sống nhờ dịch vụ phát, nên việc tạo bài có thể mất thông báo nền. Không test tự động được; đề xuất dừng bằng `FlutterEngine.EngineLifecycleListener.onEngineWillDestroy`, làm cùng lần kiểm trên máy thật.
- [ ] [US-27](stories/US-27.md) Tag inline: pause, spell, digits (5 SP, Must)
  - Đã có đủ 4 AC trên máy ảo Android: bốn tag, tô màu và gạch chân đỏ, thanh chèn tag cho cả đoạn văn lẫn hội thoại, nút "Có N lỗi tag – xem". Còn nợ (`before_release`): nghe bằng tai xem từng chữ cái có rõ không, gõ Telex quanh tag bằng bàn phím thật (Gboard, Laban Key) trên Android; toàn bộ story trên iPhone.
  - Cú pháp (`packages/text_prep/lib/src/tags.dart`, vector ở `test/fixtures/text_prep/tags.json`): tên tag không phân biệt hoa thường; `[pause N]` từ 0.1 đến 60 giây, phần lẻ dùng dấu chấm hoặc phẩy; tag phải đóng trên cùng dòng, không lồng nhau, dài tối đa 200 ký tự. Ngoặc khác như `[note]`, `{x}` là chữ thường.
  - Khoảng nghỉ: `[pause N]` thay cho nghỉ câu, nghỉ lượt và nghỉ đầu cuối ở chỗ đó, không cộng thêm; nhiều tag liền nhau thì cộng lại. Tổng trong một câu tối đa 2 phút (âm thanh một câu nằm trọn trong bộ nhớ), vượt thì tag vượt bị báo lỗi; trong hội thoại, muốn nghỉ lâu hơn thì đặt ở lượt riêng. Nghe thử một câu hay một lượt thì bỏ `[pause N]` ở hai đầu. Lượt hay câu chỉ có `[pause N]` hoặc dấu câu vẫn được giữ và ghép vào bài, nhưng không có nút ▶; cả bài như vậy thì nút Tạo âm thanh bị tắt.
  - Câu dài quá 400 ký tự được cắt theo độ dài chữ hiện ra, `[pause N]` tính một ký tự, nên đổi N không dời chỗ cắt. Chữ đọc của tag luôn tách khỏi tag bên cạnh; riêng `{say:cat|dog}s` nối với chữ cái dính liền thành "dogs".
  - Bài dài hơn 2.000 ký tự được đo lại ở isolate khác sau khi ngừng gõ 0,25 giây. Đo trên máy dev với bài 5.000 từ có 500 tag: mỗi phím từ 74 ms xuống tối đa 4 ms trên main isolate. Nghe thử lượt dài cũng được tách và chuẩn hoá ở isolate khác. Vì số liệu trên màn có thể chậm hơn chữ, nút Tạo âm thanh lưu xong thì kiểm lại chữ trong máy (`checkLesson`): không có gì để đọc, tag sai, quá 5.000 từ. Chưa đo trên máy thật (`before_release`, cùng nợ gõ mượt của US-12).
  - Đánh vần: Kokoro đọc liền các chữ cách nhau dấu phẩy, không có khoảng lặng nào, nên mỗi chữ cái là một lần đọc riêng (có cache riêng), cắt im lặng thừa rồi chèn đúng 0,3 giây. Đo bằng Whisper `base.en` trên 48 chữ cái: giọng Heart nghe đúng 46, Emma 33. Con số của Emma thấp, cần người nghe thật trước khi phát hành.
  - Tuỳ chọn nằm trong Cài đặt bài nghe, lưu theo bài: gộp chữ lặp khi đánh vần (mặc định bật, journey 2), gộp số lặp (mặc định tắt, journey 3), số 0 đọc "oh" (mặc định bật). Mockup không vẽ phần này.
  - Bài đã tạo trước bản này mà có tag được đánh dấu tạo lại đúng lượt có tag (schema v11, không đổi bảng). Câu không có tag giữ khoá cache cũ.
  - Việc cho US-34: chữ của transcript lấy từ `transcriptText`; `timeline.json` đã lưu sẵn dạng này.
  - Góp ý ngoài phạm vi, thuộc US-25: rời màn nghe đúng lúc trình phát còn đang nạp thì `just_audio` ném `PlayerInterruptedException` từ `setAndroidAudioAttributes` mà không ai bắt. Bài vẫn dừng đúng, nhưng lỗi sẽ hiện trong báo cáo lỗi.
- [ ] [US-28](stories/US-28.md) Lặp lại bài, câu dẫn, beep (3 SP, Should)
  - Đã có đủ 4 AC trên máy ảo Android: nhóm "Cấu trúc bài thi" trong Cài đặt bài nghe (số lần phát 1–3, thời gian đọc câu hỏi 0–120 giây, beep, ba câu dẫn sửa được, giọng người dẫn), nhãn "Lần 1", "Lần 2" trên thanh tua. Còn nợ (`before_release`): nghe bằng tai thứ tự các phần, độ to của beep và giọng người dẫn trên máy Android thật; toàn bộ story trên iPhone.
  - Mặc định là tắt, nên bài và cài đặt có từ trước giữ nguyên, không phải tạo lại. Bật lên lần đầu: phát 2 lần, 30 giây, có beep. Không đổi schema: tất cả nằm trong JSON cài đặt của bài và của "mặc định cho bài mới".
  - Quy tắc nghỉ (`Pauses`, `TimelineBuilder`): nghỉ đầu, cuối bài nằm ở hai đầu tệp, ngoài beep; giữa hai phần dùng nghỉ giữa lượt; `[pause N]` ở mép một phần thay cho nghỉ lượt ở đó. Thời gian đọc câu hỏi thay cho mọi khoảng nghỉ ở chỗ của nó, kể cả `[pause N]`, để im lặng đúng N giây. Tắt phần nào thì khoảng nghỉ của phần đó cũng mất.
  - Câu mẫu: câu giới thiệu theo loại bài và số nhân vật; câu báo thời gian theo đúng số giây đang chọn cho tới khi giáo viên tự sửa. Vì vậy đổi số giây mà còn dùng câu mẫu thì phải đọc lại đúng câu đó, và thêm hay xoá nhân vật thì phải đọc lại câu giới thiệu. Đổi số lần phát, beep, hoặc bỏ câu dẫn thì chỉ ghép lại.
  - Câu báo thời gian do giáo viên tự viết: app không đọc hiểu và không sửa ký tự nào. Dưới ô luôn có dòng "Sau câu này máy im lặng N giây. Hãy kiểm lại thời gian trong câu bạn tự viết.", không chặn tạo. Nút "Dùng câu mẫu" hoặc gõ lại đúng câu mẫu thì câu lại đi theo thanh trượt. Đã thử tự đổi số trong câu tự viết qua năm vòng review và bỏ, vì không đủ chắc để khỏi sửa nhầm chữ của giáo viên; đừng thêm lại.
  - Giọng người dẫn: chưa chọn thì app chọn giọng không trùng nhân vật; đã chọn mà nhân vật lấy mất giọng đó, hoặc đổi gói, thì lấy giọng gần nhất còn trống. Giọng của nhân vật không bao giờ đổi vì người dẫn.
  - `timeline.json` lên phiên bản 2: mỗi câu có loại (`part`) và lần phát (`play`), beep và thời gian đọc câu hỏi nằm trong `sounds`. Bản 1 vẫn đọc được. Việc cho US-34: dùng `Timeline.transcript`, mỗi câu một dòng dù bài phát mấy lần, câu dẫn phân biệt bằng `part`.
  - Việc cho US-30: beep được tạo sẵn ở mức RMS -18 dBFS, còn giọng đọc chưa chuẩn hoá nên hiện có thể lệch nhau vài dB; khi chuẩn hoá thì đừng đổi mức của beep.
  - Đã sửa góp ý review US-27: giới hạn tổng khoảng nghỉ hai phút nay tính theo cùng ranh giới đoạn ở màn soạn và lúc kiểm trước khi tạo.
- [ ] [US-29](stories/US-29.md) Từ điển phát âm tuỳ chỉnh (3 SP, Should)
  - Từ điển khớp trên chữ gốc rồi điền cách đọc sau bước chuẩn hoá, nên "A4", "Mr." vẫn khớp và cách đọc không bị thay tiếp. Không áp trong tag. Mục dài nhất thắng; sở hữu cách "Nguyen's" có khớp, số nhiều "Nguyens" thì không vì AC yêu cầu nguyên từ.
  - "N câu cần tạo lại" chỉ đếm câu của bài đã có âm thanh, kể cả câu dẫn, và chỉ khi cách đọc của câu thật sự đổi. Sửa về như cũ thì dấu cần tạo lại tự mất. Bài nhớ các mục từ điển nó đã dùng lúc tạo.
  - Nghe thử trong Cài đặt dùng giọng đầu tiên của gói đang dùng; trong màn soạn dùng giọng của người đọc.
  - Từ điển chứa tối đa 5.000 từ, để file export luôn import lại được.
  - CSV có ba cột: Từ gốc, Đọc thành, Phân biệt hoa thường. File Windows-1258 chưa nhận ra được, giống import hội thoại (US-19).
  - Việc cho import hội thoại (US-19): dòng CSV có dấu nháy kép không đóng, hoặc còn chữ sau nháy đóng, vẫn bị gộp với các dòng sau mà không báo. Từ điển đã báo đúng dòng, làm theo `_strictRows` trong `dictionary_csv.dart`.
  - Còn nợ trước phát hành: máy thật, và menu chọn chữ trên iOS (menu của hệ thống từ iOS 16) kiểm trên Mac.
- [ ] [US-30](stories/US-30.md) Chuẩn hoá âm lượng khi ghép (3 SP, Should)

### Sprint 6 · Xuất file & chia sẻ (tuần 13–14, 16 SP)

Mục tiêu: giáo viên mang được bài nghe ra khỏi app, để phát trên loa lớp, USB, Zalo hay Google Drive, kèm transcript.

- [ ] [US-31](stories/US-31.md) Encoder native M4A và WAV (5 SP, Must)
- [ ] [US-32](stories/US-32.md) Encoder MP3 (LAME) (3 SP, Must)
- [ ] [US-33](stories/US-33.md) Màn Xuất file và chia sẻ (3 SP, Must)
  - Từ review US-20: xoay màn hình khi đang chép thì `SaveFileActivity.kt` (dòng 94, 113–116) để lại activity trong suốt chặn chạm tới khi bấm Back. Sửa trước khi dùng cho tệp audio lớn (US-33, US-35).
  - Từ review US-20: `lib/core/device/share_sheet.dart:17` chưa truyền `sharePositionOrigin`; kiểm lại trên iPad.
- [ ] [US-34](stories/US-34.md) Xuất transcript (3 SP, Should)
- [ ] [US-35](stories/US-35.md) Lịch sử file đã xuất (2 SP, Could)

### Sprint 7 · Hoàn thiện & phát hành (tuần 15–16, 22 SP)

Mục tiêu: app chạy ổn định trên máy yếu, giấy tờ license đầy đủ, có bản beta để giáo viên thật dùng thử, sau đó lên store.

- [ ] [US-36](stories/US-36.md) Cài đặt chung của app (2 SP, Should)
  - Từ US-26: nhịp đọc mặc định của bài mới nằm trong bảng `app_settings` (`AppSettingsRepository`, `lessonDefaultsProvider`); `ProjectRepository.create` tự áp cho mọi cách tạo bài. Màn Cài đặt chung chỉ cần đọc và ghi qua đó; các mục khác thêm khoá mới vào cùng bảng.
- [ ] [US-37](stories/US-37.md) Fallback TTS hệ điều hành và phát hiện máy yếu (5 SP, Should)
- [ ] [US-38](stories/US-38.md) Nhân bản, đổi tên, xoá project (2 SP, Should)
  - Từ US-23: chưa màn nào gọi xoá bài. Khi thêm nút xoá, gọi `RenderQueue.cancel` rồi xoá thư mục trong `project_audio/` của bài (`ProjectAudioStore.delete`) ngay, để trả chỗ mà không chờ lần tạo sau.
- [ ] [US-39](stories/US-39.md) Tối ưu hiệu năng và dung lượng (3 SP, Must)
  - Từ US-08: engine TTS không nhả model theo `didHaveMemoryPressure`, vì Flutter trên Android gửi tín hiệu này mỗi lần bấm Home (`TRIM_MEMORY_UI_HIDDEN`), có lúc trước cả `hidden`. Đã thử trên máy ảo: 3 lần bấm Home làm nạp lại model 3 lần. Muốn nhả khi thiếu bộ nhớ thật thì phải chuyển level của `onTrimMemory` từ native sang.
  - Từ review US-10: `lib/core/models/model_transfer.dart:280`, sau khi quá hạn, lệnh `forNoTasks` còn chờ có thể mở 4G trong khoảnh khắc trước khi `forAllTasks` được áp dụng.
  - Đã sửa (ghi ở US-07): `test/core/models/model_download_service_test.dart` chập chờn khi máy bận. Nguyên nhân nằm ở mã, không phải ở test.
  - Từ review PR 18 (US-07), chưa sửa: `lib/core/models/model_download_service.dart:171` và `:245`. Đổi gói mà lệnh huỷ tác vụ cũ ném lỗi thì gói mới không bắt đầu tải, thẻ của nó đứng ở "đang chờ" và không có nút Tải (`lib/features/voice_packs/manage_voice_packs_screen.dart:470`). Chỉ thoát được bằng cách tải gói kia hoặc mở lại app.
- [ ] [US-40](stories/US-40.md) Màn Giới thiệu, giấy phép mã nguồn mở, điều khoản (2 SP, Must)
- [ ] [US-41](stories/US-41.md) QA regression và beta test (5 SP, Must)
  - Gate 2: crash-free ≥ 99,5% trong tuần beta, ≥ 5 giáo viên phản hồi, 0 bug P0/P1. Chưa đạt thì không phát hành.
- [ ] [US-42](stories/US-42.md) Store listing và phát hành (3 SP, Must)

## Phase 2 · AI tạo câu hỏi trắc nghiệm (sau MVP, chưa có story chi tiết)

Viết story chi tiết sau khi US-43 có kết quả. Không làm khi chủ dự án chưa yêu cầu.

- [ ] US-43 Spike: Gemma 4 E2B qua `flutter_gemma` trên máy Android tầm trung; so với Apple Foundation Models / Gemini Nano (5 SP)
- [ ] US-44 Gói AI tải tuỳ chọn và phát hiện model có sẵn của hệ điều hành (5 SP)
- [ ] US-45 Sinh câu hỏi từ transcript: JSON schema, chọn trình độ và dạng câu hỏi, validator (8 SP)
- [ ] US-46 Màn duyệt, sửa câu hỏi và nút "Báo cáo câu hỏi này" (chính sách AI-Generated Content của Google Play) (5 SP)
- [ ] US-47 Xuất bộ câu hỏi sang 1001 bộ đề (định dạng JSON/Excel chung) (3 SP)
- [ ] US-48 Tài liệu test an toàn cho tính năng AI (2 SP)

## Câu hỏi mở

Không chặn việc code; dùng phương án đề xuất và ghi chú dưới story khi gặp.

1. **License espeak-ng (GPL-3.0)** khi bán app closed-source: dùng kèm điều kiện, thay G2P, hay mở mã nguồn phần liên quan? Quyết ở US-02: thay G2P, app không chứa espeak-ng.
2. **Mô hình giá:** mua một lần, freemium hay giới hạn số bài/tháng? Chặn phát hành (US-42).
3. **Hỗ trợ .doc / .xls cũ:** MVP không hỗ trợ (US-15). Xem lại sau beta nếu giáo viên phản hồi nhiều.
4. **Nơi host model:** Hugging Face hay CDN riêng; `manifest.json` đặt ở đâu (US-07).
5. **Crashlytics** trong beta: chỉ thu dữ liệu crash, cần ghi rõ trong chính sách quyền riêng tư (US-40, US-41).
