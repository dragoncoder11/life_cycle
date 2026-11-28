
import 'dart:async';
import 'dart:convert';

import 'package:bloc/bloc.dart';
import 'package:dio/dio.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:life_cycle/core/helper/app_constants.dart';

import 'package:life_cycle/features/prayer/data/models/prayer_times_model.dart';
import 'package:life_cycle/features/prayer/data/repos/prayer_repo_implementation.dart';
import 'package:life_cycle/features/prayer/data/services/location_service.dart';
import 'package:life_cycle/features/prayer/data/services/prayer_service.dart';
import 'package:life_cycle/features/prayer/data/services/adhan_service.dart';
import 'package:life_cycle/features/prayer/data/services/alarm_permission_service.dart';

part 'prayer_state.dart';

class PrayerCubit extends Cubit<PrayerState> {
  PrayerCubit() : super(PrayerInitial()) {
    prayerRepoImplementation = PrayerRepoImplementation(
      prayerService: PrayerService(dio: Dio()),
    );
  }

  final LocationService locationService = LocationService();
  final AdhanService adhanService = AdhanService();

  late final PrayerRepoImplementation prayerRepoImplementation;

  Timer? _timer;

  PrayerTimesModel? _currentPrayerTimes;
  PrayerTimesModel? _tomorrowPrayerTimes;

  double? _latitude;
  double? _longitude;

  bool _isFetching = false;

  // Hive cache
  static const String _cacheBoxName = 'prayer_cache';
  static const String _prayerTimesKey = 'prayer_times';
  static const String _cacheDateKey = 'cache_date';
  static const String _latitudeKey = 'latitude';
  static const String _longitudeKey = 'longitude';

  String? _loadedForDay;

  Future<Box<String>> get _cacheBox async {
    if (Hive.isBoxOpen(_cacheBoxName)) {
      return Hive.box<String>(_cacheBoxName);
    }

    return Hive.openBox<String>(_cacheBoxName);
  }

  String _dateKey(DateTime date) {
    return '${date.year}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  String _formatApiDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.year}';
  }

  Map<String, String> _convertPrayerTimes(
    PrayerTimesModel prayerTimes,
  ) {
    return {
      'fajr': prayerTimes.fajrTime,
      'dhuhr': prayerTimes.dhuhrTime,
      'asr': prayerTimes.asrTime,
      'maghrib': prayerTimes.maghribTime,
      'isha': prayerTimes.ishaTime,
    };
  }

  // تحميل مواقيت الصلاة المحفوظة لليوم الحالي.
  Future<PrayerTimesModel?> _loadCachedPrayerTimes() async {
    try {
      final box = await _cacheBox;

      final savedDate = box.get(_cacheDateKey);
      final today = _dateKey(DateTime.now());

      if (savedDate != today) return null;

      final savedTimes = box.get(_prayerTimesKey);

      if (savedTimes == null || savedTimes.isEmpty) {
        return null;
      }

      final decoded = jsonDecode(savedTimes) as Map<String, dynamic>;

      final prayerTimes = PrayerTimesModel.fromCacheJson(decoded);

      _loadedForDay = today;
      _currentPrayerTimes = prayerTimes;

      print('PRAYER CACHE: Loaded successfully');

      return prayerTimes;
    } catch (e) {
      print('PRAYER CACHE LOAD ERROR: $e');
      return null;
    }
  }

  // حفظ مواقيت الصلاة في Hive.
  Future<void> _savePrayerTimes(
    PrayerTimesModel prayerTimes,
  ) async {
    try {
      final box = await _cacheBox;

      final today = _dateKey(DateTime.now());

      await box.put(
        _prayerTimesKey,
        jsonEncode(prayerTimes.toCacheJson()),
      );

      await box.put(_cacheDateKey, today);

      _loadedForDay = today;

      print('PRAYER CACHE: Saved successfully');
    } catch (e) {
      print('PRAYER CACHE SAVE ERROR: $e');
    }
  }

  // قراءة الموقع المحفوظ، ولو مش موجود نطلب الموقع.
  Future<void> _ensureCoordinates() async {
    final box = await _cacheBox;

    final savedLatitude = box.get(_latitudeKey);
    final savedLongitude = box.get(_longitudeKey);

    if (savedLatitude != null && savedLongitude != null) {
      final latitude = double.tryParse(savedLatitude);
      final longitude = double.tryParse(savedLongitude);

      if (latitude != null && longitude != null) {
        _latitude = latitude;
        _longitude = longitude;

        return;
      }
    }

    // أول مرة فقط نحتاج نجيب الموقع.
    final position = await locationService.getCurrentLocation();

    if (isClosed) return;

    _latitude = position.latitude;
    _longitude = position.longitude;

    await box.put(_latitudeKey, _latitude.toString());
    await box.put(_longitudeKey, _longitude.toString());
  }

  // جلب المواقيت.
  // لو فيه Cache، هيظهر فورًا وبعدها يحصل تحديث في الخلفية.
  Future<void> getPrayerTimes() async {
    if (isClosed || _isFetching) return;

    _isFetching = true;

    final today = _dateKey(DateTime.now());

    try {
      final cachedPrayerTimes = await _loadCachedPrayerTimes();

      if (isClosed) return;

      if (cachedPrayerTimes != null) {
        // عرض البيانات المحفوظة فورًا بدون Loading.
        _updateNextPrayer(cachedPrayerTimes);
        _startTimer();
      } else {
        // Loading يظهر فقط لو مفيش بيانات محفوظة لليوم.
        emit(PrayerLoading());
      }

      // استخدام الإحداثيات المحفوظة بدل طلب الموقع كل مرة.
      await _ensureCoordinates();

      if (isClosed) return;

      // تحديث المواقيت من الإنترنت في الخلفية.
      await _fetchPrayerTimes(
        DateTime.now(),
        showFailure: cachedPrayerTimes == null,
      );
    } catch (e) {
      print('GET PRAYER TIMES ERROR: $e');

      if (isClosed) return;

      // لا نخفي البيانات القديمة لو عندنا مواقيت صالحة لليوم.
      if (_loadedForDay != today) {
        emit(
          PrayerFailure(
            errMessage: e.toString(),
          ),
        );
      }
    } finally {
      _isFetching = false;
    }
  }

  // جلب مواقيت يوم معين من API.
  Future<void> _fetchPrayerTimes(
    DateTime date, {
    bool showFailure = true,
  }) async {
    if (_latitude == null || _longitude == null || isClosed) return;

    try {
      final result = await prayerRepoImplementation.getPrayerTimes(
        date: _formatApiDate(date),
        latitude: _latitude!,
        longitude: _longitude!,
      );

      if (isClosed) return;

      await result.fold<Future<void>>(
        (failure) async {
          print('PRAYER API ERROR: $failure');

          if (showFailure && _loadedForDay != _dateKey(DateTime.now())) {
            emit(
              PrayerFailure(
                errMessage: failure,
              ),
            );
          }
        },
        (prayerTimes) async {
          if (isClosed) return;

          _currentPrayerTimes = prayerTimes;

          // حفظ البيانات الجديدة.
          await _savePrayerTimes(prayerTimes);

          if (isClosed) return;

          // عرض البيانات الجديدة.
          _updateNextPrayer(prayerTimes);
          _startTimer();

          // تحديث مواعيد الأذان بعد نجاح جلب المواقيت.
          await refreshAdhanSchedule();
        },
      );
    } catch (e) {
      print('FETCH PRAYER TIMES ERROR: $e');

      if (!isClosed &&
          showFailure &&
          _loadedForDay != _dateKey(DateTime.now())) {
        emit(
          PrayerFailure(
            errMessage: e.toString(),
          ),
        );
      }
    }
  }

  // قراءة إعدادات الأذان من Hive.
  Map<String, bool> _getPrayerSettings() {
    final settingsBox = Hive.box<bool>(kPrayerSettingsBox);

    return {
      'fajrEnabled':
          settingsBox.get('fajrEnabled', defaultValue: true) ?? true,
      'dhuhrEnabled':
          settingsBox.get('dhuhrEnabled', defaultValue: true) ?? true,
      'asrEnabled':
          settingsBox.get('asrEnabled', defaultValue: true) ?? true,
      'maghribEnabled':
          settingsBox.get('maghribEnabled', defaultValue: true) ?? true,
      'ishaEnabled':
          settingsBox.get('ishaEnabled', defaultValue: true) ?? true,
    };
  }

  // تحديث جدولة الأذان.
  Future<void> refreshAdhanSchedule() async {
    if (_currentPrayerTimes == null ||
        _latitude == null ||
        _longitude == null ||
        isClosed) {
      return;
    }

    try {
      final hasPermission =
          await AlarmPermissionService.requestExactAlarmPermission();

      if (!hasPermission || isClosed) {
        print('ADHAN: Exact alarm permission is not granted');
        return;
      }

      final tomorrow = DateTime.now().add(
        const Duration(days: 1),
      );

      final result = await prayerRepoImplementation.getPrayerTimes(
        date: _formatApiDate(tomorrow),
        latitude: _latitude!,
        longitude: _longitude!,
      );

      if (isClosed) return;

      await result.fold<Future<void>>(
        (failure) async {
          _tomorrowPrayerTimes = null;

          await adhanService.scheduleTodayOnly(
            todayPrayerTimes: _convertPrayerTimes(_currentPrayerTimes!),
            settings: _getPrayerSettings(),
          );
        },
        (tomorrowPrayerTimes) async {
          _tomorrowPrayerTimes = tomorrowPrayerTimes;

          await adhanService.scheduleAllPrayers(
            todayPrayerTimes: _convertPrayerTimes(_currentPrayerTimes!),
            tomorrowPrayerTimes: _convertPrayerTimes(_tomorrowPrayerTimes!),
            settings: _getPrayerSettings(),
          );
        },
      );
    } catch (e) {
      print('ADHAN SCHEDULE ERROR: $e');

      if (isClosed || _currentPrayerTimes == null) return;

      try {
        await adhanService.scheduleTodayOnly(
          todayPrayerTimes: _convertPrayerTimes(_currentPrayerTimes!),
          settings: _getPrayerSettings(),
        );
      } catch (error) {
        print('TODAY ADHAN ERROR: $error');
      }
    }
  }

  // تحديد الصلاة القادمة.
  void _updateNextPrayer(PrayerTimesModel prayerTimes) {
    final now = DateTime.now();

    final prayers = {
      'Fajr': prayerTimes.fajrTime,
      'Dhuhr': prayerTimes.dhuhrTime,
      'Asr': prayerTimes.asrTime,
      'Maghrib': prayerTimes.maghribTime,
      'Isha': prayerTimes.ishaTime,
    };

    String? nextPrayer;
    DateTime? nextPrayerTime;

    for (final entry in prayers.entries) {
      final parts = entry.value.split(':');

      if (parts.length < 2) continue;

      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);

      if (hour == null || minute == null) continue;

      final prayerDate = DateTime(
        now.year,
        now.month,
        now.day,
        hour,
        minute,
      );

      if (prayerDate.isAfter(now)) {
        nextPrayer = entry.key;
        nextPrayerTime = prayerDate;
        break;
      }
    }

    // لو كل صلوات اليوم انتهت، الصلاة القادمة فجر الغد.
    if (nextPrayer == null) {
      final parts = prayerTimes.fajrTime.split(':');

      final hour = int.tryParse(parts[0]) ?? 5;
      final minute = int.tryParse(parts[1]) ?? 0;

      nextPrayer = 'Fajr';

      nextPrayerTime = DateTime(
        now.year,
        now.month,
        now.day + 1,
        hour,
        minute,
      );
    }

    if (!isClosed) {
      emit(
        PrayerLoaded(
          prayerTimes: prayerTimes,
          nextPrayer: nextPrayer,
          nextPrayerTime: nextPrayerTime,
        ),
      );
    }
  }

  // تحديث الصلاة القادمة كل 30 ثانية.
  void _startTimer() {
    _timer?.cancel();

    _timer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (isClosed || _currentPrayerTimes == null) return;

        // لو اليوم اتغير، نجيب مواقيت اليوم الجديد.
        if (_loadedForDay != _dateKey(DateTime.now())) {
          getPrayerTimes();
          return;
        }

        _updateNextPrayer(_currentPrayerTimes!);
      },
    );
  }

  Future<void> retry() async {
    await getPrayerTimes();
  }

  @override
  Future<void> close() {
    _timer?.cancel();

    return super.close();
  }
}
