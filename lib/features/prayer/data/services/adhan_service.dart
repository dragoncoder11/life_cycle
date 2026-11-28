
import 'package:alarm/alarm.dart';
import 'package:alarm/model/alarm_settings.dart';
import 'package:alarm/model/notification_settings.dart';

class AdhanService {
  AdhanService();

  // IDs الخاصة بالصلوات
  static const int fajrId = 1;
  static const int dhuhrId = 2;
  static const int asrId = 3;
  static const int maghribId = 4;
  static const int ishaId = 5;

  static const int tomorrowOffset = 5;
  static const int testAlarmId = 99;

  // Audio assets
  static const String adhanSound = 'assets/audio/adhan.mp3';
  static const String fajrSound = 'assets/audio/fajr_adhan.mp3';

  // أسماء الصلوات والـ IDs
  static const Map<String, int> prayerIds = {
    'fajr': fajrId,
    'dhuhr': dhuhrId,
    'asr': asrId,
    'maghrib': maghribId,
    'isha': ishaId,
  };

  // إلغاء جميع مواعيد الأذان
  Future<void> cancelAllAdhans() async {
    for (int id = 1; id <= 10; id++) {
      await Alarm.stop(id);
    }

    await Alarm.stop(testAlarmId);
  }

  // إلغاء أذان صلاة معينة
  Future<void> cancelAdhan(String prayerKey) async {
    final id = prayerIds[prayerKey.toLowerCase()];

    if (id == null) return;

    await Alarm.stop(id);
    await Alarm.stop(id + tomorrowOffset);
  }

  // جدولة صلوات اليوم وبكرة
  Future<void> scheduleAllPrayers({
    required Map<String, String> todayPrayerTimes,
    required Map<String, String> tomorrowPrayerTimes,
    required Map<String, bool> settings,
  }) async {
    await cancelAllAdhans();

    await _scheduleDay(
      prayerTimes: todayPrayerTimes,
      settings: settings,
      dayOffset: 0,
    );

    await _scheduleDay(
      prayerTimes: tomorrowPrayerTimes,
      settings: settings,
      dayOffset: tomorrowOffset,
    );
  }

  // جدولة صلوات اليوم فقط
  Future<void> scheduleTodayOnly({
    required Map<String, String> todayPrayerTimes,
    required Map<String, bool> settings,
  }) async {
    await cancelAllAdhans();

    await _scheduleDay(
      prayerTimes: todayPrayerTimes,
      settings: settings,
      dayOffset: 0,
    );
  }

  // جدولة صلوات يوم معين
  Future<void> _scheduleDay({
    required Map<String, String> prayerTimes,
    required Map<String, bool> settings,
    required int dayOffset,
  }) async {
    for (final entry in prayerIds.entries) {
      final prayerKey = entry.key;
      final prayerId = entry.value + dayOffset;

      // التحقق من إعدادات الصلاة
      final isEnabled =
          settings['${prayerKey}Enabled'] ?? true;

      if (!isEnabled) continue;

      // الحصول على وقت الصلاة
      final prayerTime = prayerTimes[prayerKey];

      if (prayerTime == null || prayerTime.isEmpty) {
        continue;
      }

      // تحويل الوقت إلى DateTime
      final scheduledDate = _getPrayerDateTime(
        prayerTime,
        dayOffset,
      );

      if (scheduledDate == null) continue;

      // جدولة الأذان
      await _scheduleAdhan(
        id: prayerId,
        prayerKey: prayerKey,
        prayerTime: scheduledDate,
      );
    }
  }

  // تحويل وقت الصلاة إلى DateTime
  DateTime? _getPrayerDateTime(
    String time,
    int dayOffset,
  ) {
    try {
      // إزالة أي معلومات إضافية بعد الوقت مثل (EET)
      final normalizedTime = time.trim().split(' ').first;

      final parts = normalizedTime.split(':');

      if (parts.length < 2) return null;

      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);

      if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
        return null;
      }

      final now = DateTime.now();

      final prayerDate = DateTime(
        now.year,
        now.month,
        now.day + dayOffset,
        hour,
        minute,
      );

      // عدم جدولة صلاة وقتها عدى
      if (!prayerDate.isAfter(now)) return null;

      return prayerDate;
    } catch (e) {
      print('INVALID PRAYER TIME: $time');
      print(e);

      return null;
    }
  }

  // جدولة أذان واحد
  Future<void> _scheduleAdhan({
    required int id,
    required String prayerKey,
    required DateTime prayerTime,
  }) async {
    final isFajr = prayerKey == 'fajr';

    final alarmSettings = AlarmSettings(
      id: id,
      dateTime: prayerTime,
      assetAudioPath: isFajr ? fajrSound : adhanSound,
      loopAudio: false,
      vibrate: false,
      warningNotificationOnKill: false,
      androidFullScreenIntent: false,
      notificationSettings: NotificationSettings(
        title: 'حان الآن موعد ${_getPrayerName(prayerKey)}',
        body: 'حان وقت الصلاة',
        stopButton: 'إيقاف',
        icon: 'notification_small_logo',
      ),
    );

    await Alarm.set(
      alarmSettings: alarmSettings,
    );

    print(
      'ADHAN SCHEDULED: $prayerKey at $prayerTime',
    );
  }

  // اسم الصلاة بالعربي
  String _getPrayerName(String prayerKey) {
    switch (prayerKey) {
      case 'fajr':
        return 'صلاة الفجر';

      case 'dhuhr':
        return 'صلاة الظهر';

      case 'asr':
        return 'صلاة العصر';

      case 'maghrib':
        return 'صلاة المغرب';

      case 'isha':
        return 'صلاة العشاء';

      default:
        return 'الصلاة';
    }
  }

  // اختبار الأذان بعد دقيقة
  Future<void> testAdhan() async {
    await Alarm.stop(testAlarmId);

    final testTime = DateTime.now().add(
      const Duration(minutes: 1),
    );

    final alarmSettings = AlarmSettings(
      id: testAlarmId,
      dateTime: testTime,
      assetAudioPath: adhanSound,
      loopAudio: false,
      vibrate: false,
      warningNotificationOnKill: false,
      androidFullScreenIntent: false,
      notificationSettings: const NotificationSettings(
        title: 'اختبار الأذان',
        body: 'هذا اختبار لصوت الأذان',
        stopButton: 'إيقاف',
        icon: 'notification_small_logo',
      ),
    );

    await Alarm.set(
      alarmSettings: alarmSettings,
    );

    print('TEST ADHAN SCHEDULED: $testTime');
  }
}
