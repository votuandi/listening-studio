// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Vietnamese (`vi`).
class AppLocalizationsVi extends AppLocalizations {
  AppLocalizationsVi([String locale = 'vi']) : super(locale);

  @override
  String get navLibrary => 'Thư viện';

  @override
  String get navVoices => 'Giọng đọc';

  @override
  String get navSettings => 'Cài đặt';

  @override
  String get libraryGreeting => 'Chào mừng bạn,';

  @override
  String get libraryTitle => 'Thư viện bài nghe';

  @override
  String get libraryEmptyTitle => 'Chưa có bài nghe nào';

  @override
  String get libraryEmptyMessage => 'Tạo đoạn văn hoặc hội thoại đầu tiên.';

  @override
  String get voicesTitle => 'Giọng đọc';

  @override
  String get voicesEmptyTitle => 'Chưa có giọng đọc nào';

  @override
  String get voicesEmptyMessage =>
      'Các giọng đọc sẽ hiện ở đây sau khi bạn tải gói giọng.';

  @override
  String get settingsTitle => 'Cài đặt';

  @override
  String get actionCancel => 'Huỷ';

  @override
  String get actionClose => 'Đóng';

  @override
  String get actionSave => 'Lưu';

  @override
  String get actionRetry => 'Thử lại';

  @override
  String get devComponentsOpen => 'Xem component';

  @override
  String get devComponentsTitle => 'Component dùng chung';

  @override
  String get devButtonVariants => 'Kiểu nút';

  @override
  String get devButtonSizes => 'Cỡ nút';

  @override
  String get devTextFields => 'Ô nhập';

  @override
  String get devOverlays => 'Bảng trượt, hộp thoại, thông báo';

  @override
  String get devEmptyState => 'Trạng thái rỗng';

  @override
  String get devVariantPrimary => 'Nút chính';

  @override
  String get devVariantSecondary => 'Nút phụ nổi bật';

  @override
  String get devVariantSuccess => 'Nút thành công';

  @override
  String get devVariantDanger => 'Nút nguy hiểm';

  @override
  String get devVariantOutline => 'Nút viền';

  @override
  String get devVariantSoft => 'Nút nền nhạt';

  @override
  String get devVariantGhost => 'Nút chữ';

  @override
  String get devButtonDisabled => 'Nút bị tắt';

  @override
  String get devSizeLarge => 'Cỡ lớn';

  @override
  String get devSizeRegular => 'Cỡ thường';

  @override
  String get devSizeMedium => 'Cỡ vừa';

  @override
  String get devSizeSmall => 'Cỡ nhỏ';

  @override
  String get devFieldNormal => 'Ô thường';

  @override
  String get devFieldError => 'Ô có lỗi';

  @override
  String get devFieldDisabled => 'Ô bị tắt';

  @override
  String get devFieldMultiline => 'Ô nhiều dòng';

  @override
  String get devFieldHint => 'Nhập nội dung';

  @override
  String get devFieldHelper => 'Dòng giải thích dưới ô';

  @override
  String get devFieldErrorText => 'Không được để trống';

  @override
  String get devOpenSheet => 'Mở bảng trượt';

  @override
  String get devOpenConfirm => 'Mở hộp thoại xác nhận';

  @override
  String get devOpenDestructive => 'Mở hộp thoại xoá';

  @override
  String get devOpenToast => 'Hiện thông báo';

  @override
  String get devOpenToastAction => 'Hiện thông báo có nút';

  @override
  String get devSampleTitle => 'Tiêu đề mẫu';

  @override
  String get devSampleMessage => 'Nội dung mẫu để xem chữ, màu và khoảng cách.';

  @override
  String get devSampleConfirm => 'Đồng ý';

  @override
  String get devSampleToast => 'Đây là thông báo mẫu';

  @override
  String get devDatabaseOpen => 'Xem database';

  @override
  String get devDatabaseTitle => 'Database';

  @override
  String devDatabaseRows(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString bản ghi';
  }

  @override
  String get devDatabaseSeed => 'Seed dữ liệu mẫu';

  @override
  String get devDatabaseSeeded => 'Đã thêm 1 đoạn văn và 1 hội thoại';

  @override
  String get devDatabaseSeedFailed => 'Không thêm được dữ liệu mẫu';

  @override
  String get devDatabaseErrorTitle => 'Không đọc được database';

  @override
  String get devDatabaseErrorMessage => 'Thử lại hoặc cài lại bản dev.';

  @override
  String get onboardingSkip => 'Bỏ qua';

  @override
  String get onboardingNext => 'Tiếp tục';

  @override
  String onboardingStep(int step, int total) {
    return 'Bước $step trên $total';
  }

  @override
  String get onboardingCreateTitle => 'Tạo bài nghe tiếng Anh trong 1 phút';

  @override
  String get onboardingCreateMessage =>
      'Gõ hoặc import đoạn văn, hội thoại 2–4 người. App đọc bằng giọng AI chạy ngay trên máy, không cần mạng.';

  @override
  String get onboardingExamTitle => 'Đúng cấu trúc đề thi của bạn';

  @override
  String get onboardingExamMessage =>
      'Chỉnh tốc độ, khoảng nghỉ và số lần phát, rồi xuất file âm thanh kèm transcript để dùng trên lớp.';

  @override
  String get onboardingSampleLineA => 'Good morning! How can I help you?';

  @override
  String get onboardingSampleLineB => 'I\'d like to book a room, please.';

  @override
  String get onboardingSampleRepeat => 'Phát 2 lần';

  @override
  String get onboardingSamplePause => 'Nghỉ 5 giây giữa các câu';

  @override
  String get onboardingSampleExport => 'MP3 và transcript';

  @override
  String get voicesDownload => 'Tải giọng đọc';

  @override
  String voicesSubtitle(String pack, int count) {
    return 'Gói $pack · $count giọng · offline';
  }

  @override
  String get voicesSampleLabel => 'Câu thử';

  @override
  String get voicesSampleText =>
      'Hello, I\'m Emma. Welcome to today\'s listening lesson.';

  @override
  String get voicesFilterAll => 'Tất cả';

  @override
  String get voicesFilterUs => 'Mỹ';

  @override
  String get voicesFilterUk => 'Anh';

  @override
  String get voicesFemale => 'Nữ';

  @override
  String get voicesMale => 'Nam';

  @override
  String get voicesFavorites => 'Yêu thích';

  @override
  String get voicesGroupUk => 'Anh-Anh (UK)';

  @override
  String get voicesGroupUs => 'Anh-Mỹ (US)';

  @override
  String get voicesAccentUk => 'Anh-Anh';

  @override
  String get voicesAccentUs => 'Anh-Mỹ';

  @override
  String voicesVoiceDetail(String gender, String accent) {
    return '$gender · $accent';
  }

  @override
  String get voicesNoMatch => 'Không có giọng nào khớp bộ lọc';

  @override
  String voicesFavorite(String name) {
    return 'Yêu thích $name';
  }

  @override
  String voicesPlay(String name) {
    return 'Nghe $name';
  }

  @override
  String voicesStop(String name) {
    return 'Dừng $name';
  }

  @override
  String get voicesPlayFailed => 'Không phát được giọng đọc, thử lại';

  @override
  String get previewNoPack =>
      'Chưa có giọng đọc. Hãy tải gói giọng ở tab Giọng đọc.';

  @override
  String get previewNoVoice => 'Chưa gán xong giọng, thử lại sau giây lát';

  @override
  String previewPlayTurn(int number) {
    return 'Nghe lượt $number';
  }

  @override
  String previewStopTurn(int number) {
    return 'Dừng lượt $number';
  }

  @override
  String previewPlaySentence(int number) {
    return 'Nghe câu $number';
  }

  @override
  String previewStopSentence(int number) {
    return 'Dừng câu $number';
  }

  @override
  String get voicePackTitle => 'Chọn gói giọng đọc';

  @override
  String get voicePackSubtitle => 'Có thể đổi sau trong Cài đặt';

  @override
  String get voicePackSubtitleOnboarding =>
      'Bước 3/3 · có thể đổi sau trong Cài đặt';

  @override
  String get voicePackStandard => 'Chuẩn';

  @override
  String get voicePackStandardMessage =>
      'Giọng tự nhiên, rõ chữ. Hợp cho đề thi Cambridge, IELTS.';

  @override
  String get voicePackLight => 'Nhẹ';

  @override
  String get voicePackLightMessage => 'Tải nhanh, chạy mượt trên máy RAM thấp.';

  @override
  String voicePackSize(int size) {
    return '~$size MB';
  }

  @override
  String voicePackVoices(int count) {
    return '$count giọng';
  }

  @override
  String get voicePackAccentUs => 'Mỹ';

  @override
  String get voicePackAccentBoth => 'Mỹ + Anh';

  @override
  String get voicePackRecommended => 'Đề xuất cho máy của bạn';

  @override
  String get voicePackPlaySample => 'Nghe mẫu';

  @override
  String get voicePackStopSample => 'Dừng';

  @override
  String get voicePackSampleFailed => 'Không phát được câu mẫu';

  @override
  String get voicePackWifiTitle => 'Đang dùng Wi-Fi.';

  @override
  String get voicePackMobileTitle => 'Đang dùng dữ liệu di động.';

  @override
  String get voicePackOfflineTitle => 'Chưa có mạng.';

  @override
  String get voicePackNetworkMessage =>
      'Gói giọng chỉ tải một lần, sau đó app chạy hoàn toàn offline.';

  @override
  String voicePackDownload(String pack, int size) {
    return 'Tải gói $pack · $size MB';
  }

  @override
  String get voicePackLater => 'Để sau';

  @override
  String voicePackMobileDialogTitle(int size) {
    return 'Tải khoảng ${size}MB qua 4G?';
  }

  @override
  String get voicePackMobileDialogMessage =>
      'Bạn đang dùng dữ liệu di động. Có thể chờ Wi-Fi để tải miễn phí.';

  @override
  String get voicePackMobileDialogWait => 'Chờ Wi-Fi';

  @override
  String get voicePackMobileDialogNow => 'Tải ngay';

  @override
  String get voicePackMissing => 'Chưa có giọng đọc';

  @override
  String get voicePackMissingAction => 'Tải ngay';

  @override
  String voicePackQueued(String pack) {
    return 'Đang chờ tải gói $pack';
  }

  @override
  String voicePackQueuedWifi(String pack) {
    return 'Chờ Wi-Fi để tải gói $pack';
  }

  @override
  String voicePackDownloading(int percent) {
    return 'Đang tải giọng đọc $percent%';
  }

  @override
  String voicePackQueuedNetwork(String pack) {
    return 'Chờ mạng để tải gói $pack';
  }

  @override
  String voicePackDownloadedSize(String pack, int received, int total) {
    return 'Gói $pack · $received / $total MB';
  }

  @override
  String voicePackDownloadName(String pack) {
    return 'Gói $pack';
  }

  @override
  String voicePackMinutesLeft(int minutes) {
    return 'còn khoảng $minutes phút';
  }

  @override
  String get voicePackLessThanMinuteLeft => 'còn dưới 1 phút';

  @override
  String get voicePackNeedsWifi => 'cần Wi-Fi';

  @override
  String get voicePackPausedNetwork => 'Tạm dừng – chờ mạng';

  @override
  String get voicePackPaused => 'Đã tạm dừng tải';

  @override
  String get voicePackPause => 'Tạm dừng tải';

  @override
  String get voicePackResume => 'Tải tiếp';

  @override
  String get voicePackInstalling => 'Đang cài giọng đọc';

  @override
  String get voicePackRetry => 'Thử lại';

  @override
  String get voicePackCorrupted => 'File tải về bị hỏng, thử lại';

  @override
  String voicePackNotEnoughSpace(int size, String pack) {
    return 'Máy thiếu chỗ. Cần thêm $size MB trống để tải gói $pack.';
  }

  @override
  String get voicePackConnectionFailed =>
      'Chưa tải được giọng đọc. Kiểm tra mạng rồi thử lại.';

  @override
  String get voicePackNotConfigured =>
      'Bản app này chưa có nơi tải giọng đọc. Hãy cập nhật app.';

  @override
  String get voicePackInstallFailed => 'Không cài được giọng đọc, thử lại';

  @override
  String voicePackReady(int count) {
    return 'Đã sẵn sàng $count giọng đọc';
  }

  @override
  String get voicePackNotification => 'Listening Studio đang tải giọng đọc';

  @override
  String get libraryEmptyDownloadingMessage =>
      'Tạo bài nghe đầu tiên. Bạn có thể soạn đoạn văn hoặc hội thoại ngay trong lúc giọng đọc đang tải.';

  @override
  String get devOpenChoice => 'Mở hộp thoại hai lựa chọn';

  @override
  String get devSampleSecondary => 'Lựa chọn khác';

  @override
  String get devTextPrepOpen => 'Thử chuẩn hoá văn bản';

  @override
  String get devTextPrepInput => 'Văn bản tiếng Anh';

  @override
  String devTextPrepPlay(int index) {
    return 'Nghe câu $index';
  }

  @override
  String get devTtsOpen => 'Thử giọng đọc';

  @override
  String get devTtsTitle => 'Thử giọng đọc';

  @override
  String get devTtsText => 'Câu tiếng Anh';

  @override
  String get devTtsVoice => 'Giọng';

  @override
  String get devTtsSpeak => 'Đọc';

  @override
  String get devTtsSpeaking => 'Đang tạo…';

  @override
  String devTtsMetrics(int elapsed, int duration, String rtf) {
    return 'Tạo trong $elapsed ms, dài $duration ms, RTF $rtf';
  }

  @override
  String get devTtsPlayFailed => 'Đã tạo xong nhưng không phát được';

  @override
  String devTtsStress(int count) {
    return 'Stress test $count câu';
  }

  @override
  String devTtsStressProgress(int done, int count) {
    return 'Đã tạo $done/$count câu';
  }

  @override
  String devTtsStressDone(int count) {
    return 'Đã tạo đủ $count câu';
  }

  @override
  String devTtsCancelled(int index, int count) {
    return 'Đã huỷ ở câu $index/$count';
  }

  @override
  String devTtsRow(int index) {
    return 'Câu $index';
  }

  @override
  String get ttsNothingToRead => 'Chưa có chữ nào để đọc';

  @override
  String ttsUnreadableWords(String words) {
    return 'Chưa đọc được: $words';
  }

  @override
  String ttsUnknownWords(String words) {
    return 'Từ lạ, hãy nghe lại: $words';
  }

  @override
  String get ttsTextTooLong => 'Câu quá dài, hãy tách thành nhiều câu';

  @override
  String get ttsVoiceUnavailable => 'Chưa cài gói có giọng này';

  @override
  String get ttsCancelled => 'Đã huỷ';

  @override
  String get ttsFailed => 'Không tạo được giọng đọc, thử lại';

  @override
  String get packsTitle => 'Gói giọng đọc';

  @override
  String get packsSubtitle => 'Tải, cập nhật hoặc xoá model';

  @override
  String get packsStorageTitle => 'Dung lượng app đang dùng';

  @override
  String packsSizeMb(int size) {
    final intl.NumberFormat sizeNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString MB';
  }

  @override
  String packsStorageVoices(int size) {
    final intl.NumberFormat sizeNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String sizeString = sizeNumberFormat.format(size);

    return 'Giọng đọc $sizeString MB';
  }

  @override
  String packsStorageCache(int size) {
    final intl.NumberFormat sizeNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String sizeString = sizeNumberFormat.format(size);

    return 'Cache audio $sizeString MB';
  }

  @override
  String get packsDefault => 'Mặc định';

  @override
  String get packsNotInstalled => 'Chưa tải';

  @override
  String packsVersion(String version) {
    return 'Bản $version';
  }

  @override
  String get packsDownload => 'Tải';

  @override
  String get packsSetDefault => 'Đặt làm mặc định';

  @override
  String packsSetDefaultDialogTitle(String pack) {
    return 'Đặt gói $pack làm mặc định?';
  }

  @override
  String packsSetDefaultDialogMessage(String from, String to) {
    return 'Bài nghe đã gán giọng của gói $from sẽ được đọc bằng giọng tương đương của gói $to. Giọng đã gán vẫn được giữ: đổi lại gói $from là về đúng giọng cũ.';
  }

  @override
  String get packsSetDefaultConfirm => 'Đổi gói';

  @override
  String packsUpdateAvailable(String version) {
    return 'Có bản mới $version';
  }

  @override
  String get packsUpdate => 'Cập nhật';

  @override
  String get packsDelete => 'Xoá gói';

  @override
  String packsDeleteDialogTitle(String pack) {
    return 'Xoá gói $pack?';
  }

  @override
  String get packsDeleteMessage => 'Muốn dùng lại gói này thì phải tải lại.';

  @override
  String packsDeleteDefaultMessage(String other, String pack) {
    return 'Đây là gói mặc định. App sẽ chuyển sang gói $other, bài nghe đã gán giọng của gói $pack được đọc bằng giọng tương đương. Giọng đã gán vẫn được giữ cho khi bạn dùng lại gói $pack.';
  }

  @override
  String get packsDeleteLastMessage =>
      'Đây là gói duy nhất trên máy. Chưa tải lại thì không nghe thử và không tạo bài nghe được. Nếu bạn cài gói khác, bài nghe được đọc bằng giọng tương đương; giọng đã gán vẫn được giữ.';

  @override
  String get packsDeleteFailed => 'Không xoá được gói, thử lại';

  @override
  String get cacheClear => 'Xoá cache audio';

  @override
  String cacheClearSize(int size) {
    final intl.NumberFormat sizeNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String sizeString = sizeNumberFormat.format(size);

    return 'Xoá cache audio ($sizeString MB)';
  }

  @override
  String get cacheClearDialogTitle => 'Xoá cache audio?';

  @override
  String get cacheClearDialogMessage =>
      'Các câu đã tạo phải tạo lại khi bạn mở bài nghe. Bài nghe và file đã lưu ra máy vẫn giữ nguyên.';

  @override
  String get cacheClearConfirm => 'Xoá';

  @override
  String get cacheClearFailed => 'Không xoá được cache audio, thử lại';

  @override
  String get libraryCreateFirst => 'Tạo bài nghe đầu tiên';

  @override
  String libraryDefaultTitle(String date, int number) {
    return 'Bài nghe $date – $number';
  }

  @override
  String get libraryCreateFailed => 'Không tạo được bài nghe, thử lại';

  @override
  String get libraryErrorTitle => 'Không mở được thư viện';

  @override
  String get libraryErrorMessage =>
      'Không đọc được dữ liệu trên máy. Hãy thử lại.';

  @override
  String get librarySearchHint => 'Tìm bài nghe…';

  @override
  String get librarySearchClear => 'Xoá từ khoá';

  @override
  String get libraryFilterAll => 'Tất cả';

  @override
  String get projectTypePassage => 'Đoạn văn';

  @override
  String get projectTypeDialogue => 'Hội thoại';

  @override
  String libraryCount(int count) {
    return '$count bài nghe';
  }

  @override
  String librarySortLabel(String order) {
    return 'Sắp xếp: $order';
  }

  @override
  String get librarySortEdited => 'Mới sửa';

  @override
  String get librarySortTitle => 'Tên A–Z';

  @override
  String get librarySortCreated => 'Mới tạo';

  @override
  String get libraryNoMatch => 'Không có bài nghe nào khớp';

  @override
  String libraryPassageDetail(int words, String duration) {
    return 'Đoạn văn · $words từ · ~$duration';
  }

  @override
  String libraryDialogueDetail(int characters, String duration) {
    return 'Hội thoại · $characters nhân vật · ~$duration';
  }

  @override
  String get libraryEditedNow => 'Sửa vừa xong';

  @override
  String libraryEditedMinutes(int minutes) {
    return 'Sửa $minutes phút trước';
  }

  @override
  String libraryEditedHours(int hours) {
    return 'Sửa $hours giờ trước';
  }

  @override
  String get libraryEditedYesterday => 'Sửa hôm qua';

  @override
  String libraryEditedOn(String date) {
    return 'Sửa $date';
  }

  @override
  String get audioStatusNotCreated => 'Chưa tạo audio';

  @override
  String get audioStatusReady => 'Đã tạo';

  @override
  String libraryPlay(String title) {
    return 'Nghe $title';
  }

  @override
  String get audioStatusStale => 'Cần tạo lại';

  @override
  String get newProjectTitle => 'Tạo bài nghe mới';

  @override
  String get newProjectSubtitle => 'Chọn loại bài nghe';

  @override
  String get newProjectPassageDescription =>
      'Một người đọc. Gõ tay hoặc import .txt, .docx';

  @override
  String get newProjectDialogueDescription =>
      '2–4 nhân vật. Thêm từng lượt hoặc import Excel';

  @override
  String get editorPassageTitle => 'Soạn đoạn văn';

  @override
  String get editorDialogueTitle => 'Soạn hội thoại';

  @override
  String get editorTitleLabel => 'Tiêu đề';

  @override
  String get editorTitleEmpty => 'Tiêu đề không được để trống';

  @override
  String get editorTitleNotSaved => 'Chưa lưu được tiêu đề, hãy sửa lại';

  @override
  String get characterAdd => 'Nhân vật';

  @override
  String get characterAddTooltip => 'Thêm nhân vật';

  @override
  String get characterRename => 'Đổi tên';

  @override
  String get characterDelete => 'Xoá';

  @override
  String characterDeleteMinimum(int min) {
    return 'Hội thoại cần ít nhất $min nhân vật';
  }

  @override
  String get characterRenameTitle => 'Đổi tên nhân vật';

  @override
  String get characterNameLabel => 'Tên nhân vật';

  @override
  String characterNameLength(int count, int max) {
    return '$count/$max ký tự';
  }

  @override
  String get characterNameEmpty => 'Tên không được để trống';

  @override
  String characterNameTooLong(int max) {
    return 'Tên dài tối đa $max ký tự';
  }

  @override
  String get characterNameDuplicate => 'Đã có nhân vật tên này';

  @override
  String characterDeleteTitle(String name) {
    return 'Xoá nhân vật $name?';
  }

  @override
  String characterDeleteTurns(String name, int count) {
    return '$name đang có $count lượt thoại. Chuyển các lượt này cho:';
  }

  @override
  String characterDeleteTurnsToo(int count) {
    return 'Xoá luôn $count lượt';
  }

  @override
  String characterDeleteNoTurns(String name) {
    return '$name chưa có lượt thoại nào.';
  }

  @override
  String get characterNotSaved => 'Chưa lưu được thay đổi, hãy thử lại';

  @override
  String dialogueTurnNumber(int number) {
    return '#$number';
  }

  @override
  String get devDialogue => 'Nhân vật và lượt thoại';

  @override
  String get dialogueEmpty =>
      'Chưa có lượt thoại nào. Gõ lời thoại ở ô bên dưới rồi bấm Thêm.';

  @override
  String dialogueTurnCount(int count) {
    return '$count lượt';
  }

  @override
  String get dialogueNextTurn => 'Lượt tiếp theo:';

  @override
  String dialogueEditTurn(int number) {
    return 'Sửa lượt $number:';
  }

  @override
  String get dialogueSpeaker => 'Chọn người nói';

  @override
  String get dialogueLineLabel => 'Lời thoại';

  @override
  String get dialogueLineHint => 'Nhập lời thoại…';

  @override
  String get dialogueLineEmpty => 'Lời thoại không được để trống';

  @override
  String get dialogueAdd => 'Thêm lượt thoại';

  @override
  String get dialogueEditDone => 'Sửa xong';

  @override
  String dialogueMove(int number) {
    return 'Kéo để đổi thứ tự lượt $number';
  }

  @override
  String get dialogueDelete => 'Xoá lượt';

  @override
  String get dialogueDeleted => 'Đã xoá';

  @override
  String get dialogueNotSaved => 'Chưa lưu được lượt thoại, hãy thử lại';

  @override
  String get editorBodyLabel => 'Nội dung đoạn văn';

  @override
  String get editorBodyHint =>
      'Gõ hoặc dán đoạn văn tiếng Anh. Để một dòng trống giữa hai đoạn.';

  @override
  String editorSentenceCount(int paragraphs, int sentences) {
    return '$paragraphs đoạn · $sentences câu';
  }

  @override
  String editorWordCount(int words) {
    final intl.NumberFormat wordsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String wordsString = wordsNumberFormat.format(words);

    return '$wordsString từ';
  }

  @override
  String editorDuration(String duration) {
    return '~$duration';
  }

  @override
  String editorTooLong(int max, int excess) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);
    final intl.NumberFormat excessNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String excessString = excessNumberFormat.format(excess);

    return 'Mỗi bài tối đa $maxString từ. Hãy bớt $excessString từ để tạo được âm thanh.';
  }

  @override
  String get editorSaved => 'Đã tự lưu';

  @override
  String get editorSaving => 'Đang lưu…';

  @override
  String get editorNotSaved => 'Chưa lưu được nội dung';

  @override
  String get editorLeaveMessage =>
      'Máy có thể đã hết chỗ trống. Nếu rời đi, phần vừa sửa có thể bị mất.';

  @override
  String get editorLeave => 'Vẫn rời đi';

  @override
  String get editorUndo => 'Hoàn tác';

  @override
  String get editorRedo => 'Làm lại';

  @override
  String get editorMenu => 'Lựa chọn khác';

  @override
  String get editorCreateAudio => 'Tạo âm thanh';

  @override
  String get editorCreateEmpty => 'Hãy nhập nội dung trước khi tạo âm thanh';

  @override
  String get sentencePreviewTitle => 'Xem trước dạng câu';

  @override
  String sentencePreviewSpoken(String spoken) {
    return 'Đọc là: $spoken';
  }

  @override
  String sentencePreviewParagraph(int number) {
    return 'Đoạn $number';
  }

  @override
  String get editorErrorTitle => 'Không mở được bài nghe';

  @override
  String get editorMissingTitle => 'Bài nghe không còn';

  @override
  String get editorMissingMessage => 'Bài này đã bị xoá khỏi thư viện.';

  @override
  String get importFile => 'Import file';

  @override
  String get importReading => 'Đang đọc file…';

  @override
  String importDone(int words) {
    final intl.NumberFormat wordsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String wordsString = wordsNumberFormat.format(words);

    return 'Đã import $wordsString từ';
  }

  @override
  String get importChoiceTitle => 'Bài đang có nội dung';

  @override
  String importChoiceMessage(String name, int words) {
    final intl.NumberFormat wordsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String wordsString = wordsNumberFormat.format(words);

    return 'File $name có $wordsString từ. Bạn muốn đưa vào thế nào?';
  }

  @override
  String get importAppend => 'Chèn vào cuối';

  @override
  String get importReplace => 'Thay thế nội dung';

  @override
  String importTooLarge(int megabytes) {
    return 'File lớn hơn $megabytes MB nên không import được. Hãy chia thành file nhỏ hơn.';
  }

  @override
  String importTooLong(int words, int max) {
    final intl.NumberFormat wordsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String wordsString = wordsNumberFormat.format(words);
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'File có $wordsString từ, mỗi bài tối đa $maxString từ. Hãy chia thành nhiều file.';
  }

  @override
  String get importEmpty => 'File này không có chữ nào';

  @override
  String get importUnreadable => 'Không đọc được file này';

  @override
  String get importPasswordProtected =>
      'File này được đặt mật khẩu. Hãy bỏ mật khẩu rồi thử lại.';

  @override
  String get importDocTitle => 'Chưa hỗ trợ file .doc';

  @override
  String get importDocMessage =>
      'Định dạng .doc cũ chưa được hỗ trợ. Mở file trong Word/WPS → Lưu thành → .docx rồi import lại.';

  @override
  String get importXlsTitle => 'Chưa hỗ trợ file .xls';

  @override
  String get importXlsMessage =>
      'Định dạng .xls cũ chưa được hỗ trợ. Mở file trong Excel/WPS → Lưu thành → .xlsx hoặc .csv rồi import lại.';

  @override
  String get importGuideOpen => 'Xem hướng dẫn';

  @override
  String get importGuideDocTitle => 'Chuyển file .doc sang .docx';

  @override
  String get importGuideXlsTitle => 'Chuyển file .xls sang .xlsx hoặc .csv';

  @override
  String get importGuideDocStep1 => 'Mở file trong Word hoặc WPS.';

  @override
  String get importGuideXlsStep1 => 'Mở file trong Excel hoặc WPS.';

  @override
  String get importGuideStep2 => 'Chọn Tệp → Lưu thành (File → Save As).';

  @override
  String get importGuideDocStep3 =>
      'Chọn loại tệp .docx, bấm Lưu rồi import lại file mới.';

  @override
  String get importGuideXlsStep3 =>
      'Chọn loại tệp .xlsx hoặc .csv, bấm Lưu rồi import lại file mới.';

  @override
  String get importGuideDocSample => 'de-thi.doc';

  @override
  String get importGuideXlsSample => 'de-thi.xls';

  @override
  String get importGuideSave => 'Lưu';

  @override
  String get importGuideSaveAs => 'Lưu thành';

  @override
  String get importGuideFileType => 'Loại tệp';

  @override
  String importTooManyRows(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'File có hơn $maxString dòng nên không import được. Hãy chia thành nhiều file.';
  }

  @override
  String get importSpreadsheet => 'Import Excel/CSV';

  @override
  String importDialogueChoiceMessage(String name) {
    return 'Bạn muốn đưa lời thoại trong file $name vào thế nào?';
  }

  @override
  String importDialogueDone(int turns) {
    final intl.NumberFormat turnsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String turnsString = turnsNumberFormat.format(turns);

    return 'Đã import $turnsString lượt';
  }

  @override
  String get importPreviewTitle => 'Xem trước import';

  @override
  String importPreviewSource(String name, String sheet) {
    return '$name · $sheet';
  }

  @override
  String get importPreviewTurns => 'lượt hợp lệ';

  @override
  String get importPreviewCharacters => 'nhân vật';

  @override
  String get importPreviewSkipped => 'dòng bỏ qua';

  @override
  String get importPreviewHeader => 'Dòng đầu là tiêu đề';

  @override
  String get importPreviewSheet => 'Sheet';

  @override
  String importPreviewRows(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Xem trước $countString dòng';
  }

  @override
  String importPreviewRowNumber(int number) {
    return 'Dòng $number';
  }

  @override
  String importPreviewSubmit(int turns) {
    final intl.NumberFormat turnsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String turnsString = turnsNumberFormat.format(turns);

    return 'Import $turnsString lượt';
  }

  @override
  String get importRowEmptyLine => 'lời thoại trống, dòng này sẽ bị bỏ qua';

  @override
  String get importRowBlank => 'Dòng trống, sẽ bị bỏ qua';

  @override
  String get importRowNoSpeaker =>
      'Chưa có tên nhân vật, dòng này sẽ bị bỏ qua';

  @override
  String get importRowRemoved => 'đã bỏ nhân vật, dòng này sẽ bị bỏ qua';

  @override
  String get importNamesTitle => 'Nhân vật tìm thấy';

  @override
  String get importNamesHint => 'Chọn các tên cùng một người rồi bấm Gộp.';

  @override
  String importNamesTooMany(int max, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Tối đa $max nhân vật. Đang có $countString tên, hãy gộp hoặc bỏ bớt.';
  }

  @override
  String importNamesTooLong(int max) {
    return 'Tên nhân vật dài tối đa $max ký tự. Hãy sửa file, hoặc gộp hay bỏ tên quá dài. Cột A phải là tên nhân vật, cột B là lời thoại.';
  }

  @override
  String importNamesTurns(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString lượt';
  }

  @override
  String importNamesInProject(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Đang có trong bài · $countString lượt trong file';
  }

  @override
  String importNamesMore(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'và $countString tên khác';
  }

  @override
  String get importNamesMerge => 'Gộp';

  @override
  String get importNamesRemove => 'Bỏ';

  @override
  String get importNamesReset => 'Đặt lại';

  @override
  String get importNoTurns =>
      'Không có lời thoại nào. Cột A phải là tên nhân vật, cột B là lời thoại.';

  @override
  String get newProjectFromFile => 'hoặc bắt đầu từ file';

  @override
  String get newProjectPassageFile => '.docx / .txt';

  @override
  String get newProjectDialogueFile => '.xlsx / .csv';

  @override
  String get templateDownload => 'Tải file mẫu';

  @override
  String get templateDownloadHint => 'File Excel có sẵn ví dụ và hướng dẫn';

  @override
  String get templateFailed =>
      'Không tạo được file mẫu. Hãy kiểm tra dung lượng trống rồi thử lại.';

  @override
  String get templateSheet => 'Hội thoại';

  @override
  String get templateSpeaker => 'Nhân vật';

  @override
  String get templateLine => 'Lời thoại';

  @override
  String get templateGuideSheet => 'Hướng dẫn';

  @override
  String templateGuide(
    int minCharacters,
    int maxCharacters,
    int maxName,
    int maxWords,
    String spell,
    String digits,
    String say,
  ) {
    final intl.NumberFormat maxWordsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String maxWordsString = maxWordsNumberFormat.format(maxWords);

    return 'Cách điền file hội thoại\n1. Mở sheet “Hội thoại”. Mỗi dòng là một lượt thoại.\n2. Cột A là tên nhân vật, cột B là lời thoại. Giữ nguyên dòng tiêu đề.\n3. Xoá 6 dòng ví dụ rồi nhập bài của bạn.\n4. Mỗi bài có $minCharacters–$maxCharacters nhân vật, tên dài tối đa $maxName ký tự.\n5. Để trống ô tên nếu người ở dòng trên nói tiếp.\n6. Dòng không có lời thoại sẽ bị bỏ qua.\n7. Mỗi bài tối đa $maxWordsString từ.\n8. Lời thoại dùng được tag [pause 3], $spell, $digits và $say.\n9. Lưu file dạng .xlsx, gửi vào điện thoại, rồi trong app mở bài hội thoại và chọn ⋮ → Import Excel/CSV.';
  }

  @override
  String get castVoicesTitle => 'Nhân vật & giọng';

  @override
  String get castVoicesOpen => 'Nhân vật và giọng';

  @override
  String castVoicesSubtitle(String title, int count) {
    return '$title · $count nhân vật';
  }

  @override
  String get castVoicesAccent => 'Accent cho cả bài';

  @override
  String get castVoicesMixed => 'Trộn';

  @override
  String get castVoicesEach => 'Giọng từng nhân vật';

  @override
  String get castVoicesHint => 'App tự gán xen kẽ nữ/nam, không trùng giọng.';

  @override
  String castVoicesOneAccent(String pack) {
    return 'Gói $pack chỉ có giọng Mỹ.';
  }

  @override
  String castVoicesNotEnough(String pack, String accent) {
    return 'Gói $pack không đủ giọng $accent khác nhau nên có người giữ giọng khác vùng.';
  }

  @override
  String get castVoicesNarrator => 'Người đọc';

  @override
  String castVoicesNarratorVoice(String voice) {
    return 'Người đọc: $voice';
  }

  @override
  String castVoicesChange(String name) {
    return 'Đổi giọng của $name';
  }

  @override
  String castVoicesAssigned(String voice, String pack) {
    return 'Đã gán $voice (gói $pack)';
  }

  @override
  String get castVoicesNone => 'Chưa có giọng';

  @override
  String get castVoicesDone => 'Xong';

  @override
  String voicePickerTitle(String name) {
    return 'Chọn giọng cho $name';
  }

  @override
  String voicePickerFirstLine(String name) {
    return 'Nghe thử bằng câu đầu tiên của $name';
  }

  @override
  String get voicePickerPassageLine => 'Nghe thử bằng câu đầu tiên của bài';

  @override
  String get voicePickerSample => 'Chưa có lời để đọc, nghe thử bằng câu mẫu';

  @override
  String voicePickerChoose(String voice) {
    return 'Chọn $voice';
  }

  @override
  String voicePickerTaken(String name) {
    return 'Đang dùng cho $name';
  }

  @override
  String get renderTitle => 'Đang tạo bài nghe';

  @override
  String renderSubtitle(String title, String accent, String speed) {
    return '$title · $accent · ${speed}x';
  }

  @override
  String renderSentenceCount(int current, int total) {
    return 'Câu $current/$total';
  }

  @override
  String renderPercentLabel(int percent) {
    return 'Đã tạo $percent phần trăm';
  }

  @override
  String get renderEstimating => 'Đang ước tính thời gian còn lại';

  @override
  String renderMinutesLeft(int minutes) {
    return 'Còn khoảng $minutes phút';
  }

  @override
  String get renderLessThanMinuteLeft => 'Còn chưa đến 1 phút';

  @override
  String renderRegenerating(int count) {
    return 'Tạo lại $count câu';
  }

  @override
  String renderReading(String name) {
    return 'Đang đọc · $name';
  }

  @override
  String get renderStagePreparing => 'Chuẩn hoá văn bản';

  @override
  String get renderStageReading => 'Sinh giọng đọc từng câu';

  @override
  String get renderStageSaving => 'Ghép các câu và lưu bài';

  @override
  String renderStageDone(String stage) {
    return '$stage, đã xong';
  }

  @override
  String get renderBackgroundHint =>
      'Bạn có thể khoá màn hình. App vẫn tạo tiếp và báo khi xong.';

  @override
  String get renderBackgroundHintIos =>
      'Rời app quá 30 giây thì việc tạo tạm dừng, mở lại app sẽ chạy tiếp.';

  @override
  String get renderWaitingTitle => 'Đang chờ tới lượt';

  @override
  String get renderWaitingMessage =>
      'Bài khác đang được tạo. Bài này sẽ tự bắt đầu ngay sau đó.';

  @override
  String get renderStop => 'Dừng tạo';

  @override
  String get renderStopTitle => 'Dừng tạo bài nghe?';

  @override
  String renderStopMessage(int done, int total) {
    return 'Phần đã tạo ($done/$total câu) được giữ lại. Lần sau chỉ tạo tiếp phần còn thiếu.';
  }

  @override
  String get renderStopConfirm => 'Dừng';

  @override
  String get renderStopCancel => 'Tiếp tục tạo';

  @override
  String get renderFailedTitle => 'Chưa tạo được bài nghe';

  @override
  String renderFailedPassageSentence(int number, int paragraph) {
    return 'Câu $number (đoạn $paragraph) không đọc được, đã thử lại một lần.';
  }

  @override
  String renderFailedTurnSentence(int number, int turn) {
    return 'Câu $number (lượt $turn) không đọc được, đã thử lại một lần.';
  }

  @override
  String renderQuote(String text) {
    return '“$text”';
  }

  @override
  String get renderFailedNoVoice =>
      'Gói giọng đọc chưa có trên máy hoặc vừa bị xoá. Hãy chọn gói giọng rồi tạo lại.';

  @override
  String get renderFailedSpace =>
      'Máy không đủ chỗ để lưu bài nghe. Hãy dọn bớt rồi thử lại, bài nghe cũ vẫn còn.';

  @override
  String get renderFailedSave =>
      'Không lưu được bài nghe. Hãy thử lại, bài nghe cũ vẫn còn.';

  @override
  String get renderBackToEditor => 'Quay lại sửa bài';

  @override
  String renderNotification(String title, int percent) {
    return 'Đang tạo: $title – $percent%';
  }

  @override
  String renderDoneNotice(String title) {
    return 'Đã tạo xong: $title';
  }

  @override
  String renderFailedNotice(String title) {
    return 'Chưa tạo được: $title';
  }

  @override
  String get renderOpen => 'Mở';

  @override
  String get renderView => 'Xem';

  @override
  String playerPassageDetail(String duration) {
    return 'Đoạn văn · $duration';
  }

  @override
  String playerDialogueDetail(int characters, String duration) {
    return '$characters nhân vật · $duration';
  }

  @override
  String get playerPlay => 'Phát';

  @override
  String get playerPause => 'Tạm dừng';

  @override
  String get playerBack => 'Lùi 5 giây';

  @override
  String get playerForward => 'Tới 5 giây';

  @override
  String get playerSeek => 'Vị trí trong bài';

  @override
  String playerSpeed(String speed) {
    return '${speed}x';
  }

  @override
  String playerSpeedLabel(String speed) {
    return 'Tốc độ nghe ${speed}x';
  }

  @override
  String get playerTranscript => 'Transcript';

  @override
  String playerSpeaker(String name) {
    return '$name: ';
  }

  @override
  String get playerDeletedSpeaker => 'Nhân vật đã xoá';

  @override
  String get playerNotificationChannel => 'Phát bài nghe';

  @override
  String get playerFailed => 'Không phát được bài nghe, thử lại';

  @override
  String get playerMissingTitle => 'Chưa có bài nghe';

  @override
  String get playerMissingMessage => 'Mở bài ở màn soạn rồi bấm Tạo âm thanh.';

  @override
  String get playerUnknownWords => 'Từ lạ, hãy nghe lại:';

  @override
  String playerUnknownSentence(int number, String words) {
    return 'Câu $number: $words';
  }

  @override
  String get devVariantDangerOutline => 'Dừng';

  @override
  String get audioStatusNeedsMix => 'Chỉ cần ghép lại';

  @override
  String get lessonSettingsTitle => 'Cài đặt bài nghe';

  @override
  String lessonSettingsDuration(String duration) {
    return 'Thời lượng ước tính: $duration';
  }

  @override
  String get lessonPresetA2 => 'A2 chậm';

  @override
  String get lessonPresetB1 => 'B1 chuẩn';

  @override
  String get lessonPresetB2 => 'B2+ tự nhiên';

  @override
  String get lessonSpeed => 'Tốc độ đọc';

  @override
  String lessonSpeedValue(String speed) {
    return '${speed}x';
  }

  @override
  String get lessonSentencePause => 'Nghỉ giữa các câu';

  @override
  String get lessonTurnPause => 'Nghỉ giữa các lượt';

  @override
  String get lessonParagraphPause => 'Nghỉ giữa các đoạn';

  @override
  String get lessonEdgePause => 'Nghỉ đầu và cuối bài';

  @override
  String lessonPauseValue(String seconds) {
    return '$seconds s';
  }

  @override
  String lessonPauseLabel(String seconds) {
    return '$seconds giây';
  }

  @override
  String get lessonCharacterSpeeds => 'Tốc độ riêng từng nhân vật';

  @override
  String get lessonCharacterSpeedsHint =>
      'Lệch tối đa 0.15x so với tốc độ đọc của bài.';

  @override
  String get lessonSpeedCommon => 'Tốc độ chung';

  @override
  String lessonSpeedSlower(String speed) {
    return 'Chậm hơn ${speed}x';
  }

  @override
  String lessonSpeedFaster(String speed) {
    return 'Nhanh hơn ${speed}x';
  }

  @override
  String lessonSlowDown(String name) {
    return 'Cho $name đọc chậm lại';
  }

  @override
  String lessonSpeedUp(String name) {
    return 'Cho $name đọc nhanh lên';
  }

  @override
  String get lessonAudioReady => 'Âm thanh đã tạo vẫn khớp';

  @override
  String get lessonAudioNeedsMix => 'Chỉ cần ghép lại, không phải đọc lại';

  @override
  String get lessonAudioStale => 'Cần tạo lại âm thanh';

  @override
  String get lessonSetDefault => 'Đặt làm mặc định cho bài mới';

  @override
  String get lessonIsDefault => 'Đang là mặc định cho bài mới';

  @override
  String get lessonDefaultNotSaved => 'Không đặt được mặc định, thử lại';

  @override
  String get lessonSettingsApply => 'Áp dụng';

  @override
  String get lessonSettingsNotSaved => 'Chưa lưu được cài đặt bài nghe';

  @override
  String get tagPause => 'Nghỉ';

  @override
  String get tagPauseHint => 'Chèn khoảng nghỉ [pause 2]';

  @override
  String get tagSpell => 'Đánh vần';

  @override
  String tagSpellHint(String example) {
    return 'Đọc từng chữ cái, ví dụ $example';
  }

  @override
  String get tagDigits => 'Đọc số';

  @override
  String tagDigitsHint(String example) {
    return 'Đọc từng chữ số, ví dụ $example';
  }

  @override
  String get tagSay => 'Đọc khác';

  @override
  String tagSayHint(String example) {
    return 'Hiện một chữ, đọc chữ khác, ví dụ $example';
  }

  @override
  String get tagCannotWrap =>
      'Hãy chọn chữ trên một dòng và không chứa tag khác';

  @override
  String get tagProblemUnclosedPause =>
      'Tag thiếu dấu ] ở cuối, ví dụ [pause 3]';

  @override
  String tagProblemUnclosed(String brace) {
    return 'Tag thiếu dấu $brace ở cuối. Tag phải đóng trên cùng một dòng.';
  }

  @override
  String get tagProblemNested => 'Không đặt tag này trong tag khác được';

  @override
  String tagProblemColon(String example) {
    return 'Tag thiếu dấu hai chấm. Viết đúng là $example';
  }

  @override
  String get tagProblemEmpty => 'Tag chưa có chữ để đọc';

  @override
  String tagProblemTooLong(int max) {
    return 'Tag dài quá $max ký tự. Hãy chia thành nhiều tag.';
  }

  @override
  String get tagProblemPauseSeconds =>
      'Ghi số giây muốn nghỉ, ví dụ [pause 3] hoặc [pause 1.5]';

  @override
  String tagProblemPauseTotal(int max) {
    return 'Các khoảng nghỉ trong một câu cộng lại tối đa $max giây';
  }

  @override
  String tagProblemPauseRange(int max) {
    return 'Khoảng nghỉ phải từ 0.1 đến $max giây';
  }

  @override
  String get tagProblemSpell => 'Chỉ đánh vần được chữ cái Latinh và chữ số';

  @override
  String get tagProblemDigits =>
      'Tag đọc số chỉ nhận chữ số, khoảng trắng và dấu + - . , ( )';

  @override
  String tagProblemSay(String example) {
    return 'Viết chữ hiển thị, dấu |, rồi chữ để đọc, ví dụ $example';
  }

  @override
  String editorTagProblems(int count) {
    return 'Có $count lỗi tag – xem';
  }

  @override
  String renderFailedTags(int count) {
    return 'Bài có $count lỗi tag. Sửa các tag gạch chân đỏ rồi tạo lại.';
  }

  @override
  String ttsTagProblems(int count) {
    return 'Có $count lỗi tag, hãy sửa rồi nghe lại';
  }

  @override
  String get lessonTags => 'Cách đọc tag';

  @override
  String get lessonDoubleLetters => 'Gộp chữ cái lặp khi đánh vần';

  @override
  String get lessonDoubleLettersHint =>
      'WALLACE đọc là W, A, double L, A, C, E';

  @override
  String get lessonDoubleDigits => 'Gộp chữ số lặp khi đọc số';

  @override
  String get lessonDoubleDigitsHint => '077 đọc là oh, double seven';

  @override
  String get lessonDoubleDigitsZeroHint => '077 đọc là zero, double seven';

  @override
  String get lessonZeroAsOh => 'Đọc số 0 là “oh”';

  @override
  String get lessonZeroAsOhHint => 'Tắt thì đọc là “zero”';

  @override
  String get announcer => 'Người dẫn';

  @override
  String get examTitle => 'Cấu trúc bài thi';

  @override
  String get examHint => 'Beep, câu dẫn, thời gian đọc câu hỏi và phát lại';

  @override
  String get examPlays => 'Số lần phát';

  @override
  String examPlaysValue(int plays) {
    return '$plays lần';
  }

  @override
  String get examPlaysLess => 'Bớt một lần phát';

  @override
  String get examPlaysMore => 'Thêm một lần phát';

  @override
  String get examQuestionTime => 'Thời gian đọc câu hỏi';

  @override
  String examQuestionTimeValue(int seconds) {
    return '$seconds giây';
  }

  @override
  String get examBeep => 'Beep đầu và cuối bài';

  @override
  String get examVoice => 'Giọng người dẫn';

  @override
  String get examIntro => 'Câu giới thiệu';

  @override
  String get examQuestion => 'Câu báo thời gian đọc câu hỏi';

  @override
  String get examAgain => 'Câu báo nghe lại';

  @override
  String get examEmptyHint => 'Để trống thì bỏ câu này';

  @override
  String get examUseTemplate => 'Dùng câu mẫu';

  @override
  String get examVoiceLine => 'Nghe thử bằng câu dẫn của bài';

  @override
  String get renderFailedIntro =>
      'Câu giới thiệu không đọc được, đã thử lại một lần.';

  @override
  String get renderFailedQuestion =>
      'Câu báo thời gian đọc câu hỏi không đọc được, đã thử lại một lần.';

  @override
  String get renderFailedAgain =>
      'Câu báo nghe lại không đọc được, đã thử lại một lần.';

  @override
  String playerPassagePlaysDetail(int plays, String duration) {
    return 'Đoạn văn · phát $plays lần · $duration';
  }

  @override
  String playerDialoguePlaysDetail(int characters, int plays, String duration) {
    return '$characters nhân vật · phát $plays lần · $duration';
  }

  @override
  String playerPlayNumber(int number) {
    return 'Lần $number';
  }

  @override
  String playerPlayNumberLabel(int number, String time) {
    return 'Lần $number, bắt đầu ở $time';
  }

  @override
  String playerSeekValue(String time, int number) {
    return '$time, lần $number';
  }

  @override
  String playerUnknownAnnouncement(String words) {
    return 'Câu dẫn: $words';
  }

  @override
  String examOwnQuestion(int seconds) {
    return 'Sau câu này máy im lặng $seconds giây. Hãy kiểm lại thời gian trong câu bạn tự viết.';
  }

  @override
  String get dictionaryTitle => 'Từ điển phát âm';

  @override
  String get dictionarySubtitle => 'Sửa cách đọc tên riêng và từ khó';

  @override
  String get dictionaryScope => 'Áp dụng cho mọi bài nghe';

  @override
  String get dictionarySearch => 'Tìm từ…';

  @override
  String get dictionaryTip =>
      'Mẹo: ở màn soạn, giữ một từ rồi chọn “Sửa cách đọc” để thêm nhanh.';

  @override
  String get dictionaryAdd => 'Thêm từ';

  @override
  String dictionaryEntry(String word, String reading) {
    return '$word, đọc thành $reading';
  }

  @override
  String dictionaryPlay(String word) {
    return 'Nghe cách đọc của $word';
  }

  @override
  String dictionaryStop(String word) {
    return 'Dừng nghe $word';
  }

  @override
  String dictionaryEdit(String word) {
    return 'Sửa $word';
  }

  @override
  String get dictionaryEmptyTitle => 'Chưa có từ nào';

  @override
  String get dictionaryEmptyMessage =>
      'Thêm tên riêng hoặc từ bị đọc sai, ví dụ Nguyen đọc thành Win.';

  @override
  String get dictionaryNoMatchTitle => 'Không tìm thấy từ nào';

  @override
  String get dictionaryNoMatchMessage => 'Thử gõ ngắn hơn, hoặc thêm từ mới.';

  @override
  String get dictionaryNotLoaded => 'Không mở được từ điển';

  @override
  String get dictionaryNotLoadedMessage => 'Hãy đóng màn này rồi mở lại.';

  @override
  String get dictionaryFixReading => 'Sửa cách đọc';

  @override
  String get dictionaryAddTitle => 'Thêm cách đọc';

  @override
  String get dictionaryEditTitle => 'Sửa cách đọc';

  @override
  String get dictionaryWord => 'Từ gốc';

  @override
  String get dictionaryReading => 'Đọc thành';

  @override
  String get dictionaryReadingHint => 'Ví dụ: Win';

  @override
  String get dictionaryPlayTyped => 'Nghe thử cách đọc';

  @override
  String get dictionaryStopTyped => 'Dừng nghe thử';

  @override
  String get dictionaryPlayHint => 'Viết theo cách đọc tiếng Anh rồi nghe thử';

  @override
  String get dictionaryMatchCase => 'Phân biệt hoa thường';

  @override
  String get dictionaryMatchCaseHint => 'Bật để “US” không khớp với “us”';

  @override
  String dictionaryDuplicate(String word, String reading) {
    return 'Từ này đã có trong từ điển: $word → $reading';
  }

  @override
  String dictionaryTooLong(int max) {
    return 'Tối đa $max ký tự';
  }

  @override
  String get dictionaryUnusable =>
      'Phải có chữ hoặc số, và không có ngoặc vuông hay ngoặc nhọn';

  @override
  String get dictionaryNotSaved => 'Chưa lưu được từ điển, thử lại';

  @override
  String get dictionaryDeleteEntry => 'Xoá khỏi từ điển';

  @override
  String get dictionaryDelete => 'Xoá';

  @override
  String dictionaryDeleteTitle(String word) {
    return 'Xoá “$word”?';
  }

  @override
  String get dictionaryDeleteMessage =>
      'Các câu có từ này sẽ được đọc như bình thường khi tạo lại.';

  @override
  String dictionaryAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Đã thêm vào từ điển · $count câu cần tạo lại',
      zero: 'Đã thêm vào từ điển',
    );
    return '$_temp0';
  }

  @override
  String dictionaryUpdated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Đã sửa cách đọc · $count câu cần tạo lại',
      zero: 'Đã sửa cách đọc',
    );
    return '$_temp0';
  }

  @override
  String dictionaryDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Đã xoá khỏi từ điển · $count câu cần tạo lại',
      zero: 'Đã xoá khỏi từ điển',
    );
    return '$_temp0';
  }

  @override
  String get dictionaryFileMenu => 'Import / Export CSV';

  @override
  String get dictionaryImportCsv => 'Import từ file CSV';

  @override
  String get dictionaryExportCsv => 'Export ra file CSV';

  @override
  String get dictionaryCsvYes => 'có';

  @override
  String get dictionaryExportFailed => 'Không tạo được file CSV, thử lại';

  @override
  String get dictionaryImport => 'Import';

  @override
  String dictionaryImportTitle(int count) {
    return 'Import $count từ?';
  }

  @override
  String dictionaryImportConflicts(int count) {
    return '$count từ đã có trong từ điển với cách đọc khác.';
  }

  @override
  String get dictionaryImportKeep => 'Giữ cách đọc đang có';

  @override
  String get dictionaryImportOverwrite => 'Ghi đè bằng file';

  @override
  String dictionaryImportBroken(String lines) {
    return 'Bỏ qua dòng thiếu chữ hoặc không dùng được: $lines.';
  }

  @override
  String dictionaryImportRepeated(String lines) {
    return 'Bỏ qua dòng lặp lại từ ở phía trên: $lines.';
  }

  @override
  String get dictionaryImportNothing => 'File không có từ nào dùng được';

  @override
  String dictionaryImported(int words, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Đã import $words từ · $count câu cần tạo lại',
      zero: 'Đã import $words từ',
    );
    return '$_temp0';
  }

  @override
  String dictionaryFull(int max) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);

    return 'Từ điển đã đủ $maxString từ, hãy xoá bớt trước khi thêm';
  }

  @override
  String get dictionaryImportedNone =>
      'Mọi từ trong file đã có sẵn trong từ điển';

  @override
  String get dictionaryImportTooMany => 'File có quá nhiều từ';

  @override
  String dictionaryImportTooManyMessage(int max, int count) {
    final intl.NumberFormat maxNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String maxString = maxNumberFormat.format(max);
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Từ điển chứa tối đa $maxString từ, import file này thì thành $countString từ. Chưa có từ nào được thêm.';
  }
}
