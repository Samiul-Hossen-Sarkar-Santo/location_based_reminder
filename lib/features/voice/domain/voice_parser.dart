/// What a spoken (or typed) sentence asked for.
class VoiceCommand {
  const VoiceCommand({required this.title, this.when, this.heard = ''});

  /// What to remember, with time words removed.
  final String title;

  /// When, if a time or day was mentioned.
  final DateTime? when;

  /// The original text.
  final String heard;
}

/// Understands simple English and Bangla reminder phrases, e.g.
/// "call mom tomorrow at 6 pm", "in 20 minutes take medicine",
/// "কাল সকাল ৯টায় ওষুধ খেতে হবে", "সাড়ে ৫টায় মিটিং", "২ ঘণ্টা পরে রান্না".
///
/// Only a day → 9:00 that day. Only a time that already passed today →
/// tomorrow. Nothing recognised → [VoiceCommand.when] is null.
class VoiceParser {
  const VoiceParser();

  static const _bnDigits = '০১২৩৪৫৬৭৮৯';

  // Longest first so "এগারো" wins over "এক" etc.
  static const _bnNumberWords = <String, int>{
    'এগারো': 11, 'এগার': 11, 'বারো': 12, 'বার': 12, 'দশ': 10, 'নয়': 9,
    'আট': 8, 'সাত': 7, 'ছয়': 6, 'ছ': 6, 'পাঁচ': 5, 'পাচ': 5, 'চার': 4,
    'তিন': 3, 'দুই': 2, 'দু': 2, 'এক': 1,
  };

  static const _enWeekdays = {
    'monday': 1, 'tuesday': 2, 'wednesday': 3, 'thursday': 4, 'friday': 5, 'saturday': 6, 'sunday': 7,
  };
  static const _bnWeekdays = {
    'সোমবার': 1, 'মঙ্গলবার': 2, 'বুধবার': 3, 'বৃহস্পতিবার': 4, 'বিষ্যুদবার': 4,
    'শুক্রবার': 5, 'শনিবার': 6, 'রবিবার': 7, 'রোববার': 7,
  };

  static const _fillers = <String>[
    'remind me to', 'remind me', 'reminder to', 'reminder', 'i need to', 'i have to', "don't forget to",
    'মনে করিয়ে দিও', 'মনে করিয়ে দিবে', 'মনে করিয়ে দাও', 'মনে করিয়ে দেবে', 'মনে করাবে', 'মনে করিয়ে',
    'রিমাইন্ডার', 'আমাকে',
  ];

  VoiceCommand parse(String input, DateTime now) {
    var text = ' ${_normalize(input)} ';
    int? dayOffset;
    int? weekday;
    int? hour;
    int? minute;
    Duration? after;
    String? period; // morning | noon | afternoon | evening | night

    String take(RegExp re, void Function(Match m) onMatch) {
      final m = re.firstMatch(text);
      if (m != null) {
        onMatch(m);
        text = text.replaceRange(m.start, m.end, ' ');
      }
      return text;
    }

    // ---- "in 20 minutes" / "২০ মিনিট পরে"
    take(RegExp(r'\bin (\d+) (minute|min|hour|hr|day|week)s?\b'), (m) {
      after = _unit(int.parse(m[1]!), m[2]!);
    });
    take(RegExp(r'(\d+) ?(মিনিট|ঘণ্টা|ঘন্টা|দিন|সপ্তাহ) ?(পরে|পর)'), (m) {
      after = _unit(int.parse(m[1]!), m[2]!);
    });

    // ---- parts of the day
    take(RegExp(r'\b(?:in the )?(morning|afternoon|evening|night)\b|সকাল(?:ে)?|ভোর(?:ে)?|দুপুর(?:ে)?|বিকাল(?:ে)?|বিকেল(?:ে)?|সন্ধ্যা(?:য়)?|রাত(?:ে)?'), (m) {
      final w = m[0]!;
      period = switch (w) {
        _ when w.contains('morning') || w.startsWith('সকাল') || w.startsWith('ভোর') => 'morning',
        _ when w.startsWith('দুপুর') => 'noon',
        _ when w.contains('afternoon') || w.startsWith('বিকাল') || w.startsWith('বিকেল') => 'afternoon',
        _ when w.contains('evening') || w.startsWith('সন্ধ্যা') => 'evening',
        _ => 'night',
      };
    });

    // ---- days
    take(RegExp(r'\bday after tomorrow\b|পরশু'), (_) => dayOffset = 2);
    take(RegExp(r'\btomorrow\b|আগামীকাল|(?<![\u0980-\u09FF])কাল(?:কে)?(?![\u0980-\u09FF])'), (_) => dayOffset = 1);
    take(RegExp(r'\btoday\b|\btonight\b|আজকে|আজ'), (m) {
      dayOffset = 0;
      if (m[0] == 'tonight') period = 'night';
    });
    for (final e in _enWeekdays.entries) {
      take(RegExp('\\b(?:on |next )?${e.key}\\b'), (_) => weekday = e.value);
    }
    for (final e in _bnWeekdays.entries) {
      take(RegExp('${e.key}(?:ে)?'), (_) => weekday = e.value);
    }

    // ---- clock times
    take(RegExp(r'\b(?:at )?(\d{1,2})(?:[:.](\d{2}))? ?(am|pm)\b'), (m) {
      hour = int.parse(m[1]!) % 12 + (m[3] == 'pm' ? 12 : 0);
      minute = int.parse(m[2] ?? '0');
      period = null; // explicit am/pm wins
    });
    if (hour == null) {
      take(RegExp(r'(সাড়ে|পৌনে|সোয়া)? ?(\d{1,2})(?:[:.](\d{2}))? ?(?:টায়|টার|টা|টে)'), (m) {
        var h = int.parse(m[2]!);
        var min = int.parse(m[3] ?? '0');
        final q = m[1];
        if (q == 'সাড়ে') min = 30;
        if (q == 'সোয়া') min = 15;
        if (q == 'পৌনে') {
          h = h - 1 == 0 ? 12 : h - 1;
          min = 45;
        }
        hour = h;
        minute = min;
      });
    }
    if (hour == null) {
      take(RegExp(r"\bat (\d{1,2})(?:[:.](\d{2}))?\b(?: ?o'?clock)?"), (m) {
        hour = int.parse(m[1]!);
        minute = int.parse(m[2] ?? '0');
      });
    }

    // Apply the part of day to a 1–12 hour.
    if (hour != null && period != null && hour! <= 12) {
      final h = hour!;
      hour = switch (period) {
        'morning' => h == 12 ? 0 : h,
        'noon' => h < 5 || h == 12 ? (h == 12 ? 12 : h + 12) : h,
        'afternoon' || 'evening' => h < 12 ? h + 12 : h,
        _ => h == 12 ? 0 : (h >= 6 ? h + 12 : h), // night: 9 → 21, 2 → 2
      };
    }
    // Only a part of the day: pick a sensible hour.
    if (hour == null && period != null) {
      hour = const {'morning': 9, 'noon': 13, 'afternoon': 16, 'evening': 19, 'night': 21}[period];
      minute = 0;
    }

    DateTime? when;
    if (after != null) {
      when = now.add(after!);
    } else if (hour != null || dayOffset != null || weekday != null) {
      var day = DateTime(now.year, now.month, now.day);
      if (weekday != null) {
        var diff = (weekday! - now.weekday) % 7;
        if (diff == 0) diff = 7;
        day = day.add(Duration(days: diff));
      } else if (dayOffset != null) {
        day = DateTime(day.year, day.month, day.day + dayOffset!);
      }
      when = DateTime(day.year, day.month, day.day, hour ?? 9, minute ?? 0);
      if (dayOffset == null && weekday == null && !when.isAfter(now)) {
        when = DateTime(day.year, day.month, day.day + 1, hour ?? 9, minute ?? 0);
      }
    }

    return VoiceCommand(title: _cleanTitle(text), when: when, heard: input.trim());
  }

  Duration _unit(int v, String unit) {
    if (unit.startsWith('min') || unit == 'মিনিট') return Duration(minutes: v);
    if (unit.startsWith('h') || unit.startsWith('ঘণ্ট') || unit.startsWith('ঘন্ট')) return Duration(hours: v);
    if (unit.startsWith('week') || unit == 'সপ্তাহ') return Duration(days: 7 * v);
    return Duration(days: v);
  }

  /// Lower-case, ASCII digits, "p.m." → "pm", Bangla number words → digits
  /// when they precede "টা"/time units.
  String _normalize(String s) {
    // Speech engines emit য়/ড়/ঢ় either as one code point or as letter +
    // nukta; use the two-code-point form everywhere (as in this file).
    var t = s
        .replaceAll('য়', 'য়')
        .replaceAll('ড়', 'ড়')
        .replaceAll('ঢ়', 'ঢ়')
        .toLowerCase();
    t = t.replaceAllMapped(RegExp('[$_bnDigits]'), (m) => '${_bnDigits.indexOf(m[0]!)}');
    t = t.replaceAll(RegExp(r'\bp\.\s?m\.?'), 'pm').replaceAll(RegExp(r'\ba\.\s?m\.?'), 'am');
    for (final e in _bnNumberWords.entries) {
      t = t.replaceAllMapped(
        RegExp('${RegExp.escape(e.key)}(?= ?(টা|মিনিট|ঘণ্টা|ঘন্টা|দিন|সপ্তাহ))'),
        (_) => '${e.value}',
      );
    }
    return t.replaceAll(RegExp(r'\s+'), ' ');
  }

  String _cleanTitle(String text) {
    var t = text;
    for (final f in _fillers) {
      t = t.replaceAll(f, ' ');
    }
    // Leftover connectors at the edges.
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    t = t.replaceAll(RegExp(r'^(to|that|at|on|and|যে|এ|তে|য়)\s+'), '');
    t = t.replaceAll(RegExp(r'\s+(at|on|by|to|and|যে|এ|তে)$'), '');
    t = t.replaceAll(RegExp(r'^[\s,.।!?-]+|[\s,.।!?-]+$'), '');
    if (t.isEmpty) return '';
    return t[0].toUpperCase() + t.substring(1);
  }
}
