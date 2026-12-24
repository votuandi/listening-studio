/// Văn bản đo và 10 câu mẫu của US-01. Nội dung tự viết, không lấy từ đề thi.
library;

import 'models.dart';

enum SampleKind { plain, numbers, spelling, british }

class Sample {
  const Sample(
    this.id,
    this.kind,
    this.display, {
    String? spoken,
    this.accent = Accent.us,
  }) : spoken = spoken ?? display;

  final String id;
  final SampleKind kind;

  /// Bản gốc để hiển thị.
  final String display;

  /// Bản đưa vào TTS. Chuẩn hoá bằng tay vì TextPrep chưa có (US-16).
  final String spoken;
  final Accent accent;
}

/// Đoạn đúng 100 từ để đo RTF, đọc từng câu như pipeline của app. Đưa cả đoạn
/// vào một lần gọi làm Kitten vượt giới hạn token và sập tiến trình.
const passageSentences = [
  'The town library will open a new reading room next month.',
  'It has large windows, quiet corners and enough space for a class of forty.',
  'People can borrow books, use the computers and join a free lesson in the '
      'evening.',
  'On the first day, a local writer will talk about his latest story and sign '
      'books for everyone.',
  'The library is also looking for volunteers who enjoy working with children.',
  'If you would like to help, please speak to the manager at the front desk.',
  'She will explain the work and give you a short form to complete.',
  'Thank you.',
];

const samples = [
  Sample(
    '01-plain',
    SampleKind.plain,
    'Good morning, everyone. Please open your books and listen carefully.',
  ),
  Sample(
    '02-plain',
    SampleKind.plain,
    'Could you tell me how to get to the railway station from here?',
  ),
  Sample(
    '03-plain',
    SampleKind.plain,
    'I was going to call you, but my phone ran out of battery.',
  ),
  Sample(
    '04-plain',
    SampleKind.plain,
    'What a beautiful view! We should take a picture before sunset.',
  ),
  Sample(
    '05-plain',
    SampleKind.plain,
    'Although the weather was terrible, the match went ahead as planned, and '
        'hundreds of people came to watch.',
  ),
  Sample(
    '06-numbers',
    SampleKind.numbers,
    'The train leaves at 7:45 a.m. and the ticket costs \$12.50.',
    spoken:
        'The train leaves at seven forty five a m and the ticket costs twelve '
        'dollars and fifty cents.',
  ),
  Sample(
    '07-numbers',
    SampleKind.numbers,
    'Call 0123 456 789 before 15 March to book a room for 230 people.',
    spoken:
        'Call oh one two three, four five six, seven eight nine, before the '
        'fifteenth of March to book a room for two hundred and thirty people.',
  ),
  Sample(
    '08-spelling',
    SampleKind.spelling,
    'My surname is Parker, that is P-A-R-K-E-R.',
    spoken: 'My surname is Parker, that is P, A, R, K, E, R.',
  ),
  Sample(
    '09-british',
    SampleKind.british,
    'I can\'t find my timetable. Shall we ask at the ground floor desk after '
        'half past four?',
    accent: Accent.uk,
  ),
  Sample(
    '10-british',
    SampleKind.british,
    'The new car park is rather far, so take the lift and walk along the path '
        'by the garden.',
    accent: Accent.uk,
  ),
];

final _word = RegExp(r"[A-Za-z0-9]+(?:'[A-Za-z]+)*");

List<String> wordsOf(String text) => [
  for (final m in _word.allMatches(text)) m[0]!.toLowerCase(),
];

/// Từ không có trong [lexicon]; sherpa-onnx sẽ bỏ qua chúng khi đọc.
List<String> wordsOutside(Set<String> lexicon, String text) => [
  for (final w in {...wordsOf(text)})
    if (!lexicon.contains(w)) w,
];

/// Lấy cột từ của tệp từ điển sherpa-onnx (`word phones` hoặc `word || phones`).
Set<String> lexiconWords(Iterable<String> lines) => {
  for (final line in lines)
    if (line.isNotEmpty && !line.startsWith('#')) line.split(' ').first,
};
