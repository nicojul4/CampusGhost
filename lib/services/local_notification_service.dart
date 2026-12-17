import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class LocalNotificationService {
  LocalNotificationService._();
  static final instance = LocalNotificationService._();
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool _unavailable = false;

  Future<bool> initialize() async {
    if (_initialized) return true;
    if (_unavailable) return false;

    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      const channel = AndroidNotificationChannel(
        'campus_updates',
        'Pembaruan CampusGhost',
        description: 'Pembaruan laporan saat aplikasi sedang digunakan',
        importance: Importance.high,
      );
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(channel);
      _initialized = true;
      return true;
    } catch (_) {
      // Local notifications depend on a platform plugin, which is absent in
      // Dart VM tests and may be unavailable on unsupported platforms.
      _unavailable = true;
      return false;
    }
  }

  Future<bool> requestPermission() async {
    if (!await initialize()) return false;
    try {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          false;
    } catch (_) {
      return false;
    }
  }

  Future<void> show(
      {required String title, required String body, required int id}) async {
    if (!await initialize()) return;
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'campus_updates',
            'Pembaruan CampusGhost',
            channelDescription:
                'Pembaruan laporan saat aplikasi sedang digunakan',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {
      // Notifications are an enhancement; they must not break report flows.
    }
  }
}
