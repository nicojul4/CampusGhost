import 'package:campus_ghost/enums/report_status.dart';
import 'package:campus_ghost/enums/user_role.dart';
import 'package:campus_ghost/models/notification_model.dart';
import 'package:campus_ghost/models/report_model.dart';
import 'package:campus_ghost/providers/firebase_provider.dart';
import 'package:campus_ghost/providers/notification_provider.dart';
import 'package:campus_ghost/providers/report_provider.dart';
import 'package:campus_ghost/providers/technician_tickets_provider.dart';
import 'package:campus_ghost/providers/user_role_provider.dart';
import 'package:campus_ghost/repositories/report_repository.dart';
import 'package:campus_ghost/services/local_campus_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySecureStorage extends Fake implements FlutterSecureStorage {
  final Map<String, String> data = {};

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      data[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      data.remove(key);
    } else {
      data[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    data.remove(key);
  }
}

class _FixedUserRoleNotifier extends UserRoleNotifier {
  _FixedUserRoleNotifier(this._role);
  final UserRole _role;

  @override
  UserRole build() => _role;
}

class _StubReportRepository extends Fake implements ReportRepository {
  @override
  Future<void> updateTicketByTechnician({
    required String reportId,
    required ReportStatus status,
    String? ownerUserId,
    String? assignedTo,
    String? technicianNote,
    DateTime? resolvedAt,
  }) async {}
}

void main() {
  group('Cross-role realtime local notifications', () {
    test(
      'student report notifies both student and GA technician, and status updates forward to student',
      () async {
        final storage = _MemorySecureStorage();
        final store = LocalCampusStore(storage, enableTimer: false);
        addTearDown(store.dispose);

        // 1. Mahasiswa membuat laporan
        final studentContainer = ProviderContainer(overrides: [
          localCampusStoreProvider.overrideWithValue(store),
          activeUserIdProvider.overrideWithValue('student_1'),
          userRoleProvider
              .overrideWith(() => _FixedUserRoleNotifier(UserRole.student)),
        ]);
        addTearDown(studentContainer.dispose);

        studentContainer.read(notificationsProvider);
        await studentContainer
            .read(notificationsProvider.notifier)
            .notifyReportCreated(
              reportId: 'rep_001',
              locationId: 'Gedung 1 - Lantai 2',
              category: 'AC',
              description: 'AC ruang kelas mati total',
              reporterName: 'Budi Mahasiswa',
            );
        await Future<void>.delayed(Duration.zero);

        final studentNotifs = studentContainer.read(notificationsProvider);
        expect(studentNotifs.length, equals(1));
        expect(studentNotifs.first.id, equals('notif_created_rep_001'));
        expect(studentNotifs.first.title, contains('Laporan Baru: AC'));

        // 2. Akun Teknisi GA login dan langsung melihat notif dari mahasiswa
        final techContainer = ProviderContainer(overrides: [
          localCampusStoreProvider.overrideWithValue(store),
          reportRepositoryProvider.overrideWithValue(_StubReportRepository()),
          activeUserIdProvider.overrideWithValue('tech_ga_1'),
          userRoleProvider
              .overrideWith(() => _FixedUserRoleNotifier(UserRole.technician)),
        ]);
        addTearDown(techContainer.dispose);

        techContainer.read(notificationsProvider);
        await Future<void>.delayed(Duration.zero);

        final techNotifs = techContainer.read(notificationsProvider);
        expect(techNotifs.length, equals(1));
        expect(techNotifs.first.id, equals('notif_new_report_rep_001'));
        expect(techNotifs.first.title, contains('Budi Mahasiswa'));
        expect(techNotifs.first.message, contains('Gedung 1 - Lantai 2'));

        // 3. Teknisi mengubah status menjadi Sedang Dikerjakan -> Selesai
        final report = ReportModel(
          id: 'rep_001',
          incidentId: 'inc_001',
          userId: 'student_1',
          locationId: 'Gedung 1 - Lantai 2',
          category: 'AC',
          description: 'AC ruang kelas mati total',
          status: ReportStatus.active,
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        );

        final techAction = techContainer.read(technicianActionProvider);
        await techAction.startWorking(report);
        await Future<void>.delayed(Duration.zero);

        final studentAfterInProgress =
            studentContainer.read(notificationsProvider);
        expect(studentAfterInProgress.length, equals(2));
        expect(
          studentAfterInProgress.first.type,
          equals(CampusNotificationType.inProgress),
        );
        expect(studentAfterInProgress.first.title, contains('Sedang Diperbaiki'));

        await techAction.resolveTicket(
          report,
          technicianNote: 'Kompresor AC sudah diganti.',
        );
        await Future<void>.delayed(Duration.zero);

        final studentAfterResolved =
            studentContainer.read(notificationsProvider);
        expect(studentAfterResolved.length, equals(3));
        expect(
          studentAfterResolved.first.type,
          equals(CampusNotificationType.resolved),
        );
        expect(studentAfterResolved.first.title, contains('Perbaikan Selesai'));
        expect(
          studentAfterResolved.first.message,
          contains('Kompresor AC sudah diganti.'),
        );
      },
    );
  });
}
