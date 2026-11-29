import 'package:everything_about_youth/core/notifications/deadline_notification_service.dart';
import 'package:everything_about_youth/core/notifications/reminder_route.dart';
import 'package:everything_about_youth/features/benefits/presentation/benefits_routes.dart';
import 'package:everything_about_youth/features/finance/presentation/finance_routes.dart';
import 'package:everything_about_youth/features/housing/presentation/housing_routes.dart';
import 'package:everything_about_youth/features/jobs/presentation/jobs_routes.dart';
import 'package:everything_about_youth/features/living/presentation/living_routes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

class RecordingBackend implements DeadlineAlarmBackend {
  String? channelId;
  String? channelName;
  final scheduled = <int, String>{};
  var cancelAllCalls = 0;

  @override
  Future<void> prepare({
    required String channelId,
    required String channelName,
    required String channelDescription,
    required void Function(String? payload) onResponse,
  }) async {
    this.channelId = channelId;
    this.channelName = channelName;
  }

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> cancel(int id) async {
    scheduled.remove(id);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    scheduled.clear();
  }

  @override
  Future<void> schedule({
    required int id,
    required tz.TZDateTime at,
    required String title,
    required String body,
    required String payload,
    required String channelId,
    required String channelName,
  }) async {
    scheduled[id] = payload;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('알림 경로', () {
    test('payload 에 scope 가 없으면 경로가 없다', () {
      expect(decodeReminderPayload(''), isNull);
      expect(decodeReminderPayload('housing'), isNull);
      expect(decodeReminderPayload('\nh1'), isNull);
      expect(reminderLocation('unknown\nh1'), isNull);
      expect(() => encodeReminderPayload('', 'h1'), throwsArgumentError);
      expect(() => reminderNotificationId('housing', 'h1', 3), throwsArgumentError);
    });

    test('섹션마다 상세 경로가 다르고 알림 id 도 다르다', () {
      expect(reminderLocation(encodeReminderPayload('housing', 'a/b')), HousingRoutes.notice('a/b'));
      expect(reminderLocation(encodeReminderPayload('benefits', 'a/b')), BenefitsRoutes.program('a/b'));
      expect(reminderLocation(encodeReminderPayload('finance', 'a/b')), FinanceRoutes.scheme('a/b'));
      expect(reminderLocation(encodeReminderPayload('jobs', 'a/b')), JobsRoutes.posting('a/b'));
      expect(reminderLocation(encodeReminderPayload('living', 'a/b')), LivingRoutes.guide('a/b'));
      expect(reminderNotificationId('housing', 'same', 0), isNot(reminderNotificationId('jobs', 'same', 0)));
    });
  });

  group('로컬 알림 예약', () {
    late RecordingBackend backend;
    late LocalDeadlineNotificationService service;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      backend = RecordingBackend();
      service = LocalDeadlineNotificationService(backend: backend, preferences: prefs);
    });

    test('scope 가 비어 있으면 sync 를 거절한다', () async {
      await expectLater(service.syncSavedNotices('  ', const []), throwsArgumentError);
    });

    test('초기화 전에 sync 하면 실패', () async {
      await expectLater(
        service.syncSavedNotices('jobs', const [SavedNoticeReminderTarget(id: 'j1', title: '채용')]),
        throwsA(isA<StateError>()),
      );
    });

    test('채널 이름이 임대주택이면 실패', () async {
      await service.initialize();
      expect(backend.channelId, 'saved_deadlines');
      expect(backend.channelName, isNot(contains('임대주택')));
      expect(backend.cancelAllCalls, 1);
    });

    test('지난 마감은 예약하지 않는다', () async {
      await service.initialize();
      await service.syncSavedNotices('housing', const [
        SavedNoticeReminderTarget(id: 'old', title: '지난 공고', applicationStart: '2000-01-01', applicationEnd: '2000-01-02'),
      ]);
      expect(backend.scheduled, isEmpty);
    });

    test('한 섹션을 취소해도 다른 섹션 알림은 남는다', () async {
      await service.initialize();
      const future = SavedNoticeReminderTarget(
        id: 'same',
        title: '항목',
        applicationStart: '2099-06-01',
        applicationEnd: '2099-06-20',
      );
      await service.syncSavedNotices('housing', const [future]);
      await service.syncSavedNotices('jobs', const [future]);
      expect(backend.scheduled.values.where((p) => p.startsWith('housing\n')), isNotEmpty);
      expect(backend.scheduled.values.where((p) => p.startsWith('jobs\n')), isNotEmpty);

      await service.cancelScope('jobs');
      expect(backend.scheduled.values.any((p) => p.startsWith('jobs\n')), isFalse);
      expect(backend.scheduled.values.any((p) => p.startsWith('housing\n')), isTrue);
      expect(reminderLocation(backend.scheduled.values.first), HousingRoutes.notice('same'));
    });
  });
}
