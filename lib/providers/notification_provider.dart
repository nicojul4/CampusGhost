import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../enums/user_role.dart';
import '../models/notification_model.dart';
import '../services/local_campus_store.dart';
import '../services/local_notification_service.dart';
import 'auth_provider.dart';
import 'firebase_provider.dart';
import 'report_provider.dart';
import 'user_role_provider.dart';

final notificationsProvider =
    NotifierProvider<NotificationsNotifier, List<CampusNotification>>(
        NotificationsNotifier.new);

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final list = ref.watch(notificationsProvider);
  return list.where((n) => !n.isRead).length;
});

class NotificationsNotifier extends Notifier<List<CampusNotification>> {
  static const _storageKeyPrefix = 'campus_ghost_local_notifications_';
  static const _fallbackStorage = FlutterSecureStorage();

  LocalCampusStore? _store;
  StreamSubscription<void>? _storeSub;
  String _userId = 'guest_user';
  UserRole _role = UserRole.student;
  int _restoreGeneration = 0;
  bool _initialRestoreDone = false;

  @override
  List<CampusNotification> build() {
    _store = _resolveStore();
    _userId = _resolveUserId();
    _role = _resolveRole();
    _initialRestoreDone = false;

    _storeSub?.cancel();
    _storeSub = _store?.changes.listen((_) {
      _restore(_userId, _role);
    });
    ref.onDispose(() {
      _storeSub?.cancel();
      _storeSub = null;
    });

    _restore(_userId, _role);

    try {
      ref.listen(authStateProvider, (previous, next) {
        next.whenData((user) => _switchUser(user?.uid ?? 'guest_user'));
      });
    } catch (_) {}

    try {
      ref.listen(userRoleProvider, (previous, next) {
        if (next != _role) {
          _role = next;
          _restore(_userId, _role);
        }
      });
    } catch (_) {}

    return const [];
  }

  LocalCampusStore? _resolveStore() {
    try {
      return ref.read(localCampusStoreProvider);
    } catch (_) {
      return null;
    }
  }

  String _resolveUserId() {
    try {
      return ref.read(activeUserIdProvider);
    } catch (_) {
      try {
        return ref.read(authStateProvider).asData?.value?.uid ??
            ref.read(firebaseAuthProvider).currentUser?.uid ??
            'guest_user';
      } catch (_) {
        return 'guest_user';
      }
    }
  }

  UserRole _resolveRole() {
    try {
      return ref.read(userRoleProvider);
    } catch (_) {
      return UserRole.student;
    }
  }

  String _keyFor(String uid) => '$_storageKeyPrefix$uid';

  void _switchUser(String uid) {
    if (uid == _userId) return;
    _userId = uid;
    _role = _resolveRole();
    _initialRestoreDone = false;
    state = const [];
    _restore(uid, _role);
  }

  Future<void> _restore(String uid, UserRole role) async {
    final generation = ++_restoreGeneration;
    try {
      final store = _store;
      List<CampusNotification> loaded;
      if (store != null) {
        final rawList = await store.readNotifications(uid);
        if (generation != _restoreGeneration || uid != _userId) return;
        loaded = _parseList(rawList);

        if (role == UserRole.technician) {
          final roleRaw = await store.readRoleNotifications(role.toClaimValue());
          final seenIds = await store.readSeenRoleNotificationIds(uid);
          if (generation != _restoreGeneration || uid != _userId) return;

          final existingIds = loaded.map((n) => n.id).toSet();
          final newRoleItems = _parseList(roleRaw)
              .where((item) =>
                  !seenIds.contains(item.id) && !existingIds.contains(item.id))
              .toList();

          if (newRoleItems.isNotEmpty) {
            loaded = [...newRoleItems, ...loaded];
            final updatedSeen = {...seenIds, ...newRoleItems.map((n) => n.id)};
            await store.saveSeenRoleNotificationIds(uid, updatedSeen);
            await store.saveNotifications(
              uid,
              loaded.map((n) => n.toJson()).toList(),
            );
          }
        }
      } else {
        final raw = await _fallbackStorage.read(key: _keyFor(uid));
        if (generation != _restoreGeneration ||
            uid != _userId ||
            state.isNotEmpty) {
          return;
        }
        if (raw == null || raw.isEmpty) {
          _initialRestoreDone = true;
          return;
        }
        final decoded = jsonDecode(raw) as List<dynamic>;
        loaded = _parseList(
          decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
        );
      }

      if (generation != _restoreGeneration || uid != _userId) return;

      final previousIds = state.map((n) => n.id).toSet();
      final newlyArrived = _initialRestoreDone
          ? loaded
              .where((n) => !n.isRead && !previousIds.contains(n.id))
              .toList()
          : const <CampusNotification>[];

      state = loaded;
      _initialRestoreDone = true;

      if (!kIsWeb && newlyArrived.isNotEmpty) {
        for (final item in newlyArrived) {
          LocalNotificationService.instance.show(
            title: item.title,
            body: item.message,
            id: item.id.hashCode,
          );
        }
      }
    } catch (_) {}
  }

  List<CampusNotification> _parseList(List<Map<String, dynamic>> rawList) {
    final items = <CampusNotification>[];
    for (final item in rawList) {
      try {
        items.add(CampusNotification.fromJson(item));
      } catch (_) {}
    }
    return items;
  }

  Future<void> _persist() async {
    final uid = _userId;
    final encoded = state.map((item) => item.toJson()).toList();
    try {
      final store = _store;
      if (store != null) {
        await store.saveNotifications(uid, encoded);
      } else {
        await _fallbackStorage.write(
          key: _keyFor(uid),
          value: jsonEncode(encoded),
        );
      }
    } catch (_) {}
  }

  void markAllAsRead() {
    state = [
      for (final item in state) item.copyWith(isRead: true),
    ];
    _persist();
  }

  void markAsRead(String id) {
    state = [
      for (final item in state)
        if (item.id == id) item.copyWith(isRead: true) else item,
    ];
    _persist();
  }

  void clearAll() {
    state = const [];
    _persist();
  }

  void addWelcomeNotification(String userName) {
    if (state.any((n) => n.id == 'notif-welcome')) return;
    final welcome = CampusNotification(
      id: 'notif-welcome',
      title: 'Selamat Datang, $userName!',
      message: 'Pantau dan laporkan kondisi fasilitas kampus dengan mudah.',
      category: 'Kampus',
      createdAt: DateTime.now(),
      isRead: false,
      type: CampusNotificationType.info,
    );
    state = [welcome, ...state];
    _persist();
  }

  void addNotification({
    String? id,
    required String title,
    required String message,
    required String category,
    CampusNotificationType type = CampusNotificationType.info,
  }) {
    final effectiveId = id ?? 'notif_${DateTime.now().millisecondsSinceEpoch}';
    if (state.any((n) => n.id == effectiveId)) return;

    final newItem = CampusNotification(
      id: effectiveId,
      title: title,
      message: message,
      category: category,
      createdAt: DateTime.now(),
      isRead: false,
      type: type,
    );
    state = [newItem, ...state];
    _persist();
    if (!kIsWeb) {
      LocalNotificationService.instance.show(
        title: title,
        body: message,
        id: newItem.id.hashCode,
      );
    }
  }

  /// Mengirim notifikasi ke akun pengguna tertentu (misalnya mahasiswa pelapor)
  /// dan menyimpannya secara persisten di LocalCampusStore.
  Future<void> addNotificationForUser({
    required String targetUserId,
    String? id,
    required String title,
    required String message,
    required String category,
    CampusNotificationType type = CampusNotificationType.info,
  }) async {
    final effectiveId = id ?? 'notif_${DateTime.now().millisecondsSinceEpoch}';
    if (targetUserId == _userId) {
      addNotification(
        id: effectiveId,
        title: title,
        message: message,
        category: category,
        type: type,
      );
      return;
    }

    final newItem = CampusNotification(
      id: effectiveId,
      title: title,
      message: message,
      category: category,
      createdAt: DateTime.now(),
      isRead: false,
      type: type,
    );

    final store = _store;
    if (store != null) {
      await store.appendUserNotification(targetUserId, newItem.toJson());
    } else {
      try {
        final raw = await _fallbackStorage.read(key: _keyFor(targetUserId));
        final list = raw != null && raw.isNotEmpty
            ? (jsonDecode(raw) as List<dynamic>)
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList()
            : <Map<String, dynamic>>[];
        if (!list.any((item) => item['id'] == effectiveId)) {
          await _fallbackStorage.write(
            key: _keyFor(targetUserId),
            value: jsonEncode([newItem.toJson(), ...list]),
          );
        }
      } catch (_) {}
    }
  }

  /// Mengirim notifikasi ke seluruh akun dengan peran tertentu (misalnya Teknisi GA).
  Future<void> addNotificationForRole({
    required UserRole targetRole,
    String? id,
    required String title,
    required String message,
    required String category,
    CampusNotificationType type = CampusNotificationType.info,
  }) async {
    final effectiveId = id ?? 'notif_${DateTime.now().millisecondsSinceEpoch}';
    final newItem = CampusNotification(
      id: effectiveId,
      title: title,
      message: message,
      category: category,
      createdAt: DateTime.now(),
      isRead: false,
      type: type,
    );

    final store = _store;
    if (store != null) {
      await store.appendRoleNotification(
        targetRole.toClaimValue(),
        newItem.toJson(),
      );
    } else if (_role == targetRole) {
      addNotification(
        id: effectiveId,
        title: title,
        message: message,
        category: category,
        type: type,
      );
    }
  }

  /// Mengirim notifikasi konfirmasi ke mahasiswa pelapor sekaligus meneruskan
  /// notifikasi laporan baru ke akun Teknisi GA.
  Future<void> notifyReportCreated({
    required String reportId,
    required String locationId,
    required String category,
    String? description,
    String? reporterName,
    bool isQuickReport = false,
  }) async {
    addNotification(
      id: 'notif_created_$reportId',
      title: isQuickReport
          ? 'Laporan Tambahan: $category'
          : 'Laporan Baru: $category di $locationId',
      message: isQuickReport
          ? 'Dukungan laporan Anda di $locationId berhasil ditambahkan.'
          : 'Laporan kendala fasilitas Anda berhasil dicatat dan diteruskan ke tim teknisi/GA kampus.',
      category: category,
      type: CampusNotificationType.info,
    );

    final cleanReporter =
        (reporterName != null && reporterName.trim().isNotEmpty)
            ? reporterName.trim()
            : 'Mahasiswa';
    final trimmedDesc = description?.trim() ?? '';
    final descSuffix = trimmedDesc.isNotEmpty ? ': "$trimmedDesc"' : '.';

    await addNotificationForRole(
      targetRole: UserRole.technician,
      id: 'notif_new_report_$reportId',
      title: 'Laporan Baru dari $cleanReporter',
      message: '$cleanReporter melaporkan $category di $locationId$descSuffix',
      category: category,
      type: CampusNotificationType.info,
    );
  }
}
