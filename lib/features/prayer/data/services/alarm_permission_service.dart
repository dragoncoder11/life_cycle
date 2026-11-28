
import 'package:permission_handler/permission_handler.dart';

class AlarmPermissionService {
  AlarmPermissionService._();

  static Future<bool> requestExactAlarmPermission() async {
    final status = await Permission.scheduleExactAlarm.status;

    if (status.isGranted) {
      return true;
    }

    final result = await Permission.scheduleExactAlarm.request();

    return result.isGranted;
  }

  static Future<bool> isExactAlarmGranted() async {
    return Permission.scheduleExactAlarm.isGranted;
  }
}
