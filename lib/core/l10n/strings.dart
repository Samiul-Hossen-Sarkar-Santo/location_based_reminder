import 'package:flutter/widgets.dart';

import '../../app/app_scope.dart';
import '../../features/reminders/model/reminder.dart' show Recurrence, TriggerType;
import '../../features/location/domain/place_category.dart';

/// Supported app languages.
enum AppLanguage {
  en('en', 'English'),
  bn('bn', 'বাংলা');

  const AppLanguage(this.code, this.nativeName);
  final String code;
  final String nativeName;

  Locale get locale => Locale(code);

  static AppLanguage fromCode(String? code) =>
      values.firstWhere((l) => l.code == code, orElse: () => AppLanguage.en);
}

/// Every user-facing string, in English and Bangla.
///
/// Typed getters (rather than string keys) mean a missing translation is a
/// compile error, not a blank label. Use `S.of(context)`.
class S {
  const S(this.lang);

  final AppLanguage lang;
  bool get _bn => lang == AppLanguage.bn;

  static S of(BuildContext context) => AppScope.of(context).strings;

  String _(String en, String bn) => _bn ? bn : en;

  /// Converts ASCII digits to Bangla digits when the UI is in Bangla.
  String n(Object value) {
    final s = value.toString();
    if (!_bn) return s;
    const bnDigits = '০১২৩৪৫৬৭৮৯';
    return s.replaceAllMapped(RegExp(r'\d'), (m) => bnDigits[int.parse(m[0]!)]);
  }

  // ---- app / home --------------------------------------------------------
  String get appTitle => _('Location Based Reminder', 'লোকেশন বেসড রিমাইন্ডার');
  String get newReminder => _('New reminder', 'নতুন রিমাইন্ডার');
  String get speak => _('Speak', 'বলুন');
  String get filterAll => _('All', 'সব');
  String get filterTime => _('Time', 'সময়');
  String get filterPlaces => _('Places', 'জায়গা');
  String get filterDone => _('Done', 'সম্পন্ন');
  String get sectionDue => _('Now', 'এখন');
  String get sectionUpcoming => _('Upcoming', 'আসছে');
  String get sectionPlaces => _('Places', 'জায়গা');
  String get sectionPaused => _('Paused', 'বন্ধ');
  String get emptyTitle => _('Nothing to remember', 'মনে রাখার কিছু নেই');
  String get emptyBody => _(
        'Add a reminder for a time, or for when you arrive at or leave a place.',
        'কোনো সময়ের জন্য, বা কোথাও পৌঁছালে বা সেখান থেকে বের হলে মনে করাতে রিমাইন্ডার যোগ করুন।',
      );
  String get emptyDone => _('Finished reminders show up here.', 'শেষ করা রিমাইন্ডার এখানে দেখা যাবে।');
  String get clearDone => _('Clear all', 'সব মুছুন');
  String get swipeDone => _('Done', 'সম্পন্ন');
  String get swipeDelete => _('Delete', 'মুছুন');

  // ---- actions --------------------------------------------------------------
  String get done => _('Done', 'সম্পন্ন');
  String get markDone => _('Mark as done', 'সম্পন্ন করুন');
  String get skipNext => _('Skip next', 'পরেরটা বাদ দিন');
  String get snooze => _('Snooze', 'পরে মনে করান');
  String get edit => _('Edit', 'সম্পাদনা');
  String get copy => _('Make a copy', 'কপি করুন');
  String get delete => _('Delete', 'মুছুন');
  String get deleteReminder => _('Delete reminder', 'রিমাইন্ডার মুছুন');
  String get restore => _('Restore', 'ফিরিয়ে আনুন');
  String get undo => _('Undo', 'ফেরত');
  String get save => _('Save', 'সংরক্ষণ');
  String get cancel => _('Cancel', 'বাতিল');
  String get add => _('Add', 'যোগ করুন');
  String get active => _('Active', 'চালু');
  String deleted(String title) => _('Deleted "$title"', '"$title" মুছে ফেলা হয়েছে');
  String markedDone(String title) => _('"$title" done', '"$title" সম্পন্ন');
  String snoozedFor(int minutes) =>
      _('Snoozed for ${n(minutes)} min', '${n(minutes)} মিনিটের জন্য পিছানো হলো');

  // ---- kinds -----------------------------------------------------------------
  String get atATime => _('At a time', 'নির্দিষ্ট সময়ে');
  String get atATimeHint => _('Once, or repeating, with heads-ups before', 'একবার বা বারবার, আগে থেকে সতর্কতাসহ');
  String get atAPlace => _('At a place', 'কোনো জায়গায়');
  String get atAPlaceHint => _('When you arrive or leave', 'পৌঁছালে বা বের হলে');
  String get byVoice => _('Say it', 'মুখে বলুন');
  String get byVoiceHint => _('"Pay the bill tomorrow at 5 pm"', '"কাল বিকাল ৫টায় বিল দিতে হবে"');

  // ---- editor -------------------------------------------------------------
  String get editReminder => _('Edit reminder', 'রিমাইন্ডার সম্পাদনা');
  String get remindMeTo => _('Remind me to…', 'মনে করিয়ে দিন…');
  String get titleRequired => _('Write what to remember', 'কী মনে রাখতে হবে লিখুন');
  String get note => _('Note (optional)', 'নোট (ঐচ্ছিক)');
  String get date => _('Date', 'তারিখ');
  String get time => _('Time', 'সময়');
  String get repeat => _('Repeat', 'পুনরাবৃত্তি');
  String get repeatNever => _('Never', 'কখনো না');
  String get repeatDaily => _('Every day', 'প্রতিদিন');
  String get repeatWeekly => _('Every week', 'প্রতি সপ্তাহে');
  String get repeatMonthly => _('Every month', 'প্রতি মাসে');
  String get repeatYearly => _('Every year', 'প্রতি বছর');
  String get headsUps => _('Heads-ups before', 'আগে থেকে মনে করানো');
  String get headsUpsHint => _(
        'A notification you can swipe away, e.g. 30 and 10 days before.',
        'সরিয়ে ফেলা যায় এমন নোটিফিকেশন, যেমন ৩০ ও ১০ দিন আগে।',
      );
  String get addHeadsUp => _('Add heads-up', 'সতর্কতা যোগ করুন');
  String get custom => _('Custom', 'নিজে ঠিক করুন');
  String get howLongBefore => _('How long before?', 'কতক্ষণ আগে?');
  String get unitMinutes => _('minutes', 'মিনিট');
  String get unitHours => _('hours', 'ঘণ্টা');
  String get unitDays => _('days', 'দিন');
  String get unitWeeks => _('weeks', 'সপ্তাহ');
  String get timeInPast => _('That time has already passed', 'সময়টা পার হয়ে গেছে');

  String get place => _('Place', 'জায়গা');
  String get searchPlace => _('Search for a place', 'জায়গা খুঁজুন');
  String get searchOffline => _(
        'Search needs internet. You can still tap the map.',
        'খুঁজতে ইন্টারনেট লাগবে। ম্যাপে ট্যাপ করেও জায়গা বেছে নিতে পারেন।',
      );
  String get searchUnavailable => _(
        "Search isn't working right now. You can still tap the map.",
        'খোঁজা এখন কাজ করছে না। ম্যাপে ট্যাপ করেও জায়গা বেছে নিতে পারেন।',
      );
  String get noResults => _('No places found', 'কোনো জায়গা পাওয়া যায়নি');
  String get tapMapHint => _('Tap the map to move the pin.', 'পিন সরাতে ম্যাপে ট্যাপ করুন।');
  String get useMyLocation => _('My location', 'আমার অবস্থান');
  String get locationUnavailable => _(
        'Could not get your location. Tap the map to pick a place.',
        'আপনার অবস্থান পাওয়া যায়নি। ম্যাপে ট্যাপ করে জায়গা বেছে নিন।',
      );
  String get pickPlaceFirst => _('Choose a place on the map first', 'আগে ম্যাপে একটি জায়গা বেছে নিন');
  String get placeName => _('Place name (optional)', 'জায়গার নাম (ঐচ্ছিক)');
  String radius(int m) => _('Radius: ${n(m)} m', 'ব্যাসার্ধ: ${n(m)} মিটার');
  String get radiusLabel => _('Radius', 'ব্যাসার্ধ');
  String meters(int m) => _('${n(m)} m', '${n(m)} মি');
  String km(String km) => _('$km km', '$km কিমি');
  String get upNext => _('Up next', 'এরপর');
  String get whenArrive => _('When I arrive', 'পৌঁছালে');
  String get whenLeave => _('When I leave', 'বের হলে');
  String get arriveLeaveHint => _('Choose one or both.', 'একটি বা দুটিই বেছে নিন।');
  String get keepAfterDone => _('Every time', 'প্রতিবার');
  String get keepAfterDoneHint => _('Keep watching after it is done', 'সম্পন্ন করার পরও চালু থাকবে');
  String get onlyCertainTimes => _('Only at certain times', 'শুধু নির্দিষ্ট সময়ে');
  String get onlyCertainTimesHint => _(
        'Arriving outside these hours waits until they start.',
        'এই সময়ের বাইরে পৌঁছালে, সময় শুরু হলে মনে করাবে।',
      );
  String get from => _('From', 'শুরু');
  String get to => _('To', 'শেষ');
  String get everyDay => _('Every day', 'প্রতিদিন');
  // Conditions on repeats.
  String get repeatHourly => _('Every hour', 'প্রতি ঘণ্টায়');
  String everyN(Recurrence r, int c) => switch (r) {
        Recurrence.none => repeatNever,
        Recurrence.hourly => _('Every ${n(c)} hours', 'প্রতি ${n(c)} ঘণ্টায়'),
        Recurrence.daily => _('Every ${n(c)} days', 'প্রতি ${n(c)} দিনে'),
        Recurrence.weekly => _('Every ${n(c)} weeks', 'প্রতি ${n(c)} সপ্তাহে'),
        Recurrence.monthly => _('Every ${n(c)} months', 'প্রতি ${n(c)} মাসে'),
        Recurrence.yearly => _('Every ${n(c)} years', 'প্রতি ${n(c)} বছরে'),
      };
  String get lessOften => _('Less often', 'আরও কম ঘন ঘন');
  String get moreOften => _('More often', 'আরও ঘন ঘন');
  String get onlyCertainHoursHint => _('Counts from the start time each day.', 'প্রতিদিন শুরুর সময় থেকে গোনা হবে।');
  String get repeatEnds => _('Last day', 'শেষ দিন');
  String get repeatEndsNever => _('No end', 'শেষ নেই');
  String get repeatEndsClear => _('Remove last day', 'শেষ দিন বাদ দিন');
  String until(String date) => _('until $date', '$date পর্যন্ত');
  String get oncePerDay => _('At most once a day', 'দিনে সর্বোচ্চ একবার');
  String get neverGoesOff => _(
        'This would never go off. Check the days and the last day.',
        'এটি কখনোই মনে করাবে না। দিন ও শেষ দিন দেখে নিন।',
      );
  String get weekdaysOnly => _('Weekdays', 'কর্মদিবস');

  // ---- any place of a kind -------------------------------------------------
  String get onePlace => _('One place', 'একটি জায়গা');
  String get anyPlace => _('Any of a kind', 'যেকোনো একটি');
  String get anyPlaceHint => _(
        'Needs internet now and then. While this is on, your location is sent to Google to find places near you.',
        'মাঝে মাঝে ইন্টারনেট লাগবে। এটি চালু থাকলে, কাছের জায়গা খুঁজতে আপনার অবস্থান Google-এ পাঠানো হয়।',
      );
  String categoryName(PlaceCategory c) => switch (c) {
        PlaceCategory.grocery => _('Grocery', 'মুদি দোকান'),
        PlaceCategory.pharmacy => _('Pharmacy', 'ফার্মেসি'),
        PlaceCategory.school => _('School', 'স্কুল'),
        PlaceCategory.busStop => _('Bus stop', 'বাস স্টপ'),
        PlaceCategory.atm => _('ATM', 'এটিএম'),
        PlaceCategory.bank => _('Bank', 'ব্যাংক'),
        PlaceCategory.hospital => _('Hospital', 'হাসপাতাল'),
        PlaceCategory.fuel => _('Petrol pump', 'পেট্রোল পাম্প'),
        PlaceCategory.restaurant => _('Restaurant', 'রেস্টুরেন্ট'),
        PlaceCategory.cafe => _('Café', 'ক্যাফে'),
        PlaceCategory.mosque => _('Mosque', 'মসজিদ'),
        PlaceCategory.postOffice => _('Post office', 'ডাকঘর'),
        PlaceCategory.park => _('Park', 'পার্ক'),
      };
  String anyOf(PlaceCategory c) => _('any ${c == PlaceCategory.atm ? 'ATM' : categoryName(c).toLowerCase()}', 'যেকোনো ${categoryName(c)}');

  // ---- details / cards ----------------------------------------------------
  String get arriveAt => _('Arrive at', 'পৌঁছালে');
  String get arriveOrLeave => _('Arrive or leave', 'পৌঁছালে বা বের হলে');
  String get leave => _('Leave', 'বের হলে');
  String triggerName(TriggerType t) => switch (t) {
        TriggerType.arrive => arriveAt,
        TriggerType.leave => leave,
        TriggerType.both => arriveOrLeave,
      };
  String get dueNow => _('Due now', 'এখনই');
  String snoozedUntil(String when) => _('Snoozed until $when', '$when পর্যন্ত পিছানো');
  String get waitingForPlace => _('Waiting for you to get there', 'আপনার পৌঁছানোর অপেক্ষায়');
  String get waitingToLeave => _('Waiting for you to leave', 'আপনার বের হওয়ার অপেক্ষায়');
  String headsUpCount(int c) => _('${n(c)} heads-up${c == 1 ? '' : 's'}', '${n(c)}টি সতর্কতা');
  String completedOn(String when) => _('Done $when', 'সম্পন্ন $when');
  String metersAway(int m) => _('${n(m)} m away', '${n(m)} মি দূরে');
  String kmAway(String km) => _('$km km away', '$km কিমি দূরে');

  // ---- relative time ------------------------------------------------------
  String get today => _('Today', 'আজ');
  String get tomorrow => _('Tomorrow', 'আগামীকাল');
  String get yesterday => _('Yesterday', 'গতকাল');
  String get now => _('now', 'এখন');
  String inDuration(String d) => _('in $d', '$d পর');
  String agoDuration(String d) => _('$d ago', '$d আগে');
  String minutesShort(int v) => _('${n(v)} min', '${n(v)} মিনিট');
  String hoursShort(int v) => _('${n(v)} h', '${n(v)} ঘণ্টা');
  String daysShort(int v) => _('${n(v)} d', '${n(v)} দিন');
  String minutesLong(int v) => _('${n(v)} minute${v == 1 ? '' : 's'}', '${n(v)} মিনিট');
  String hoursLong(int v) => _('${n(v)} hour${v == 1 ? '' : 's'}', '${n(v)} ঘণ্টা');
  String daysLong(int v) => _('${n(v)} day${v == 1 ? '' : 's'}', '${n(v)} দিন');
  String weeksLong(int v) => _('${n(v)} week${v == 1 ? '' : 's'}', '${n(v)} সপ্তাহ');
  String before(String d) => _('$d before', '$d আগে');

  // ---- notifications (passed to Android) -----------------------------------
  String get notifTapHint => _('Tap to edit or mark as done', 'সম্পাদনা বা সম্পন্ন করতে ট্যাপ করুন');
  String comingIn(String d, String when) => _('Coming in $d · $when', 'আর $d বাকি · $when');
  String arrivedAt(String place) => _('You arrived at $place', 'আপনি $place-এ পৌঁছেছেন');
  String leftPlace(String place) => _('You left $place', 'আপনি $place থেকে বের হয়েছেন');
  String get yourPlace => _('your place', 'আপনার জায়গা');
  String get channelDue => _('Due reminders', 'সময় হওয়া রিমাইন্ডার');
  String get channelPre => _('Heads-up reminders', 'আগাম রিমাইন্ডার');
  String get resumeTitle => _('Place reminders paused', 'জায়গার রিমাইন্ডার থেমে আছে');
  String get resumeBody => _('Tap to start watching your places again', 'আবার চালু করতে ট্যাপ করুন');

  // ---- location status ----------------------------------------------------
  String get statusWatching => _('Watching your places', 'আপনার জায়গাগুলো দেখা হচ্ছে');
  String get statusLocationOff => _('Location is off. Tap to turn it on.', 'লোকেশন বন্ধ। চালু করতে ট্যাপ করুন।');
  String get statusPermission => _('Location permission needed. Tap to allow.', 'লোকেশনের অনুমতি দরকার। অনুমতি দিতে ট্যাপ করুন।');
  String get statusBlocked => _('Location permission blocked. Tap to open settings.', 'লোকেশনের অনুমতি বন্ধ। সেটিংস খুলতে ট্যাপ করুন।');
  String get statusUnsupported => _('Place reminders work on Android phones.', 'জায়গার রিমাইন্ডার Android ফোনে কাজ করে।');
  String get trackingNotifTitle => _('Place reminders on', 'জায়গার রিমাইন্ডার চালু');
  String get trackingNotifText => _('Watching for the places in your reminders', 'আপনার রিমাইন্ডারের জায়গাগুলো দেখা হচ্ছে');

  // ---- voice ------------------------------------------------------------------
  String get listening => _('Listening…', 'শুনছি…');
  String get tapToSpeak => _('Tap the mic and speak', 'মাইকে ট্যাপ করে বলুন');
  String get voiceExample => _(
        'Try "Call mom tomorrow at 6 pm"',
        'বলুন "কাল সন্ধ্যা ৬টায় মাকে ফোন দিতে হবে"',
      );
  String get voiceUnavailable => _(
        'Speech recognition is not available on this phone.',
        'এই ফোনে কথা চেনার সুবিধা নেই।',
      );
  String get voiceNoMic => _('Microphone permission is needed.', 'মাইক্রোফোনের অনুমতি দরকার।');
  String get voiceHeardNothing => _("Didn't catch that. Try again.", 'বোঝা যায়নি। আবার বলুন।');
  String get useThis => _('Use this', 'এটা নিন');
  String get tryAgain => _('Try again', 'আবার চেষ্টা');
  String get dictate => _('Dictate', 'বলে লিখুন');

  // ---- sharing ------------------------------------------------------------
  String get findingSharedPlace => _('Finding the shared place…', 'শেয়ার করা জায়গাটি খোঁজা হচ্ছে…');
  String get sharedPlaceNotFound => _(
        "Couldn't read the location. Pick it on the map.",
        'জায়গাটি বোঝা যায়নি। ম্যাপে বেছে নিন।',
      );

  // ---- map of reminders ---------------------------------------------------
  String get mapTitle => _('Map', 'ম্যাপ');
  String get mapOpen => _('Show places on a map', 'ম্যাপে জায়গাগুলো দেখুন');
  String get mapEmpty => _(
        'Reminders for a place show up here on a map.',
        'জায়গার রিমাইন্ডার এখানে ম্যাপে দেখা যাবে।',
      );
  String get mapExpand => _('Open the full map', 'পুরো ম্যাপ খুলুন');
  String get straightLineNote => _(
        'Distances are in a straight line, not by road.',
        'দূরত্ব সোজা পথে মাপা, রাস্তা ধরে নয়।',
      );
  String get mapShowAll => _('Show all places', 'সব জায়গা দেখুন');
  String get mapSatellite => _('Satellite view', 'স্যাটেলাইট ভিউ');
  String get mapPlain => _('Map view', 'সাধারণ ম্যাপ');
  String get mapZoomIn => _('Zoom in', 'বড় করুন');
  String get mapZoomOut => _('Zoom out', 'ছোট করুন');
  String get mapDetails => _('Details', 'বিস্তারিত');
  String get myLocationUnavailable => _('Could not get your location.', 'আপনার অবস্থান পাওয়া যায়নি।');
  String get directions => _('Directions', 'পথনির্দেশ');
  String directionsToPlace(String title) => _('Directions to $title', '$title: পথনির্দেশ');
  String get directionsFrom => _('From', 'কোথা থেকে');
  String get directionsTo => _('To', 'কোথায়');
  String get swapDirections => _('Swap start and end', 'শুরু ও শেষ অদলবদল');
  String get travelDrive => _('Drive', 'গাড়ি');
  String get travelWalk => _('Walk', 'হেঁটে');
  String get travelTransit => _('Transit', 'বাস/ট্রেন');
  String get travelCycle => _('Cycle', 'সাইকেল');
  String straightLine(String distance) => _('$distance apart in a straight line', 'সোজা পথে দূরত্ব $distance');
  String get openInMaps => _('Open in Google Maps', 'Google Maps-এ খুলুন');
  String get couldNotOpenMaps => _('Could not open Google Maps.', 'Google Maps খোলা যায়নি।');

  // ---- settings -----------------------------------------------------------
  String get settings => _('Settings', 'সেটিংস');
  String get appearance => _('Appearance', 'চেহারা');
  String get theme => _('Theme', 'থিম');
  String get themeLight => _('Light', 'হালকা');
  String get themeDark => _('Dark', 'গাঢ়');
  String get themeSystem => _('System', 'সিস্টেম');
  String get accentColor => _('Accent colour', 'রং');
  String get language => _('Language', 'ভাষা');
  String get reminders => _('Reminders', 'রিমাইন্ডার');
  String get snoozeLength => _('Snooze length', 'কতক্ষণ পিছাবে');
  String get defaultHeadsUps => _('Default heads-ups for new reminders', 'নতুন রিমাইন্ডারে আগাম সতর্কতা');
  String get none => _('None', 'নেই');
  String get defaultHeadsUpsShort => _('Default heads-ups', 'আগাম সতর্কতা');
  String get reliability => _('Reliability', 'নির্ভরযোগ্যতা');
  String get reliabilityHint => _(
        'Phones often stop apps in the background. Fix these so reminders always arrive.',
        'ফোন প্রায়ই ব্যাকগ্রাউন্ডে অ্যাপ বন্ধ করে দেয়। রিমাইন্ডার যেন সবসময় আসে, এগুলো ঠিক করুন।',
      );
  String get allGood => _('All set', 'সব ঠিক আছে');
  String get fix => _('Fix', 'ঠিক করুন');
  String get open => _('Open', 'খুলুন');
  String get checkNotifications => _('Notifications allowed', 'নোটিফিকেশন চালু');
  String get checkExactAlarms => _('Exact alarms allowed', 'সঠিক সময়ে অ্যালার্ম');
  String get checkLocation => _('Location allowed', 'লোকেশনের অনুমতি');
  String get checkLocationService => _('Location turned on', 'লোকেশন চালু');
  String get checkBattery => _('No battery restrictions', 'ব্যাটারি সীমাবদ্ধতা নেই');
  String get checkAutostart => _('Autostart (Xiaomi and others)', 'অটোস্টার্ট (শাওমি ইত্যাদি)');
  String get checkAutostartHint => _(
        'Turn on Autostart for this app so it can restart after a reboot.',
        'রিবুটের পর অ্যাপ চালু হতে অটোস্টার্ট চালু করুন।',
      );
  String get offline => _('Offline', 'অফলাইন');
  String get offlineInfo => _(
        'Reminders, alarms and place detection run on the phone. Place detection uses GPS, so it works without mobile data. The map and place search need internet.',
        'রিমাইন্ডার, অ্যালার্ম আর জায়গা শনাক্তকরণ ফোনেই চলে। জায়গা শনাক্ত করতে GPS ব্যবহার হয়, তাই মোবাইল ডেটা ছাড়াও কাজ করে। ম্যাপ আর জায়গা খুঁজতে ইন্টারনেট লাগে।',
      );
  String get gpsOnly => _('Use GPS only', 'শুধু GPS ব্যবহার করুন');
  String get gpsOnlyHint => _(
        "Don't rely on Google location services. Uses a bit more battery.",
        'গুগল লোকেশন সার্ভিসের উপর নির্ভর করবে না। একটু বেশি ব্যাটারি লাগে।',
      );
  String get backup => _('Backup', 'ব্যাকআপ');
  String get exportFile => _('Export to a file', 'ফাইলে এক্সপোর্ট করুন');
  String get exportFileHint => _(
        'Saves all reminders and settings. The file is not encrypted and includes your places.',
        'সব রিমাইন্ডার ও সেটিংস সংরক্ষণ করে। ফাইলটি এনক্রিপ্ট করা নয়, এতে আপনার জায়গাগুলোও থাকে।',
      );
  String get importFile => _('Import from a file', 'ফাইল থেকে ইমপোর্ট করুন');
  String get importFileHint => _('Brings back reminders and settings you exported.', 'এক্সপোর্ট করা রিমাইন্ডার ও সেটিংস ফিরিয়ে আনে।');
  String get importAction => _('Import', 'ইমপোর্ট');
  String _reminderCount(int c) => _('${n(c)} reminder${c == 1 ? '' : 's'}', '${n(c)}টি রিমাইন্ডার');
  String exported(int c) => _('Exported ${_reminderCount(c)} and your settings', '${_reminderCount(c)} ও সেটিংস এক্সপোর্ট হয়েছে');
  String imported(int c) => _('Imported ${_reminderCount(c)} and your settings', '${_reminderCount(c)} ও সেটিংস ইমপোর্ট হয়েছে');
  String get exportFailed => _('The file could not be saved.', 'ফাইলটি সংরক্ষণ করা যায়নি।');
  String get importFailed => _('The file could not be opened.', 'ফাইলটি খোলা যায়নি।');
  String get importNotABackup => _('This is not a file exported from this app.', 'এটি এই অ্যাপ থেকে এক্সপোর্ট করা ফাইল নয়।');
  String get importTooNew => _(
        'This file is from a newer version. Update the app first.',
        'ফাইলটি নতুন ভার্সনের। আগে অ্যাপ আপডেট করুন।',
      );
  String importConfirmTitle(int c) => _('Import ${_reminderCount(c)}?', '${_reminderCount(c)} ইমপোর্ট করবেন?');
  String get importConfirmBody => _(
        'Your settings will change to the ones in the file. Other reminders on this phone stay.',
        'আপনার সেটিংস ফাইলের মতো হয়ে যাবে। এই ফোনের অন্য রিমাইন্ডার থেকে যাবে।',
      );
  String importReplaces(int c) => _(
        '${_reminderCount(c)} already on this phone will be replaced by the version in the file.',
        'এই ফোনে থাকা ${_reminderCount(c)} ফাইলের সংস্করণ দিয়ে বদলে যাবে।',
      );
  String importSkips(int c) => _("${_reminderCount(c)} can't be read and will be skipped.", '${_reminderCount(c)} পড়া যায়নি, তাই বাদ যাবে।');
  String get about => _('About', 'সম্পর্কে');
  String get mapAttribution => _('Maps and place search by Google', 'ম্যাপ ও জায়গা খোঁজা: Google');
  String get widgetHint => _(
        'Add the Up next or Now widget to your home screen for quick add and voice add.',
        'দ্রুত যোগ করতে হোম স্ক্রিনে রিমাইন্ডার উইজেট যোগ করুন।',
      );
  String get widgetNothing => _('Nothing coming up', 'আপাতত কিছু নেই');

  // ---- support / ads -----------------------------------------------------
  String get supportApp => _('Support the app', 'অ্যাপটিকে সাপোর্ট করুন');
  String get supportAppHint => _('Watch one short ad, only if you want to', 'চাইলে একটি ছোট বিজ্ঞাপন দেখুন');
  String get supportTitle => _('Support the app', 'অ্যাপটিকে সাপোর্ট করুন');
  String get supportBody => _(
        'Reminders is free and has no ads anywhere else. If you want to help, you can watch one short video ad from Google. It is completely optional.',
        'রিমাইন্ডার বিনামূল্যে, আর অন্য কোথাও কোনো বিজ্ঞাপন নেই। সাহায্য করতে চাইলে গুগলের একটি ছোট ভিডিও বিজ্ঞাপন দেখতে পারেন। এটি সম্পূর্ণ ঐচ্ছিক।',
      );
  String get watchAd => _('Watch ad', 'বিজ্ঞাপন দেখুন');
  String get notNow => _('Not now', 'এখন না');
  String get supportThanksTitle => _('Thank you!', 'ধন্যবাদ!');
  String get supportThanksBody => _(
        'That really helps keep the app going.',
        'এতে অ্যাপটি চালিয়ে যেতে সত্যিই সাহায্য হয়।',
      );
  String supportThanksCount(int count) =>
      _('You have given ${n(count)} "Thank you"${count == 1 ? '' : 's'} so far.', 'আপনি এ পর্যন্ত ${n(count)} বার "ধন্যবাদ" দিয়েছেন।');
  String get supportUnavailable => _(
        "No ad is available right now. Please try again later.",
        'এই মুহূর্তে কোনো বিজ্ঞাপন নেই। পরে আবার চেষ্টা করুন।',
      );
  String get privacyChoices => _('Privacy choices', 'গোপনীয়তা পছন্দ');
  String get privacyChoicesHint => _('Change how ads may use your data', 'বিজ্ঞাপন আপনার ডেটা কীভাবে ব্যবহার করবে তা বদলান');
}
