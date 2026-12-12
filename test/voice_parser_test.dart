import 'package:flutter_test/flutter_test.dart';
import 'package:location_based_reminder/features/voice/domain/voice_parser.dart';

void main() {
  const parser = VoiceParser();
  // Saturday 12 Dec 2026, 14:00.
  final now = DateTime(2026, 12, 12, 14, 0);

  VoiceCommand p(String s) => parser.parse(s, now);

  group('English', () {
    test('tomorrow at 6 pm', () {
      final c = p('Remind me to call mom tomorrow at 6 pm');
      expect(c.when, DateTime(2026, 12, 13, 18, 0));
      expect(c.title, 'Call mom');
    });

    test('in 20 minutes', () {
      final c = p('take medicine in 20 minutes');
      expect(c.when, now.add(const Duration(minutes: 20)));
      expect(c.title, 'Take medicine');
    });

    test('p.m. with minutes', () {
      expect(p('meeting at 5:30 p.m.').when, DateTime(2026, 12, 12, 17, 30));
    });

    test('time already passed today moves to tomorrow', () {
      expect(p('gym at 7 am').when, DateTime(2026, 12, 13, 7, 0));
    });

    test('weekday', () {
      final c = p('pay rent on monday');
      expect(c.when, DateTime(2026, 12, 14, 9, 0));
      expect(c.title, 'Pay rent');
    });

    test('tonight', () {
      expect(p('watch the match tonight').when, DateTime(2026, 12, 12, 21, 0));
    });

    test('no time', () {
      final c = p('buy milk');
      expect(c.when, isNull);
      expect(c.title, 'Buy milk');
    });
  });

  group('Bangla', () {
    test('কাল সকাল ৯টায়', () {
      final c = p('কাল সকাল ৯টায় ওষুধ খেতে হবে');
      expect(c.when, DateTime(2026, 12, 13, 9, 0));
      expect(c.title, 'ওষুধ খেতে হবে');
    });

    test('সকাল alone is not "tomorrow"', () {
      expect(p('সকাল ৮টায় হাঁটতে যাওয়া').when, DateTime(2026, 12, 13, 8, 0));
    });

    test('বিকাল ৫টায় is 17:00 today', () {
      expect(p('বিকাল ৫টায় বিল দিতে হবে').when, DateTime(2026, 12, 12, 17, 0));
    });

    test('সাড়ে and পৌনে', () {
      expect(p('সন্ধ্যা সাড়ে ৭টায় মিটিং').when, DateTime(2026, 12, 12, 19, 30));
      expect(p('রাত পৌনে ১০টায় ঘুমাতে যাও').when, DateTime(2026, 12, 12, 21, 45));
    });

    test('number words', () {
      expect(p('আজ সন্ধ্যা সাতটায় বাজার').when, DateTime(2026, 12, 12, 19, 0));
    });

    test('ঘণ্টা পরে', () {
      final c = p('২ ঘণ্টা পরে রান্না বসাতে হবে');
      expect(c.when, now.add(const Duration(hours: 2)));
      expect(c.title, 'রান্না বসাতে হবে');
    });

    test('পরশু and weekday', () {
      expect(p('পরশু ডাক্তারের কাছে যেতে হবে').when, DateTime(2026, 12, 14, 9, 0));
      expect(p('সোমবার অফিসে রিপোর্ট দিতে হবে').when, DateTime(2026, 12, 14, 9, 0));
    });

    test('single code point য় from speech engines', () {
      // "৯টায়" written with U+09DF instead of য + nukta.
      expect(p('কাল ৯টায় ক্লাস').when, DateTime(2026, 12, 13, 9, 0));
    });

    test('filler words are removed', () {
      expect(p('আমাকে কাল মনে করিয়ে দিও চাবি নিতে').title, 'চাবি নিতে');
    });
  });
}
