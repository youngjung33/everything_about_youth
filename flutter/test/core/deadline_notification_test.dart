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
  final scheduledAt = <int, tz.TZDateTime>{};
  final scheduledTitle = <int, String>{};
  final calls = <String>[];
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
    calls.add('cancel');
    scheduled.remove(id);
  }

  @override
  Future<void> cancelAll() async {
    calls.add('cancelAll');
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
    calls.add('schedule');
    scheduled[id] = payload;
    scheduledAt[id] = at;
    scheduledTitle[id] = title;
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
      expect(() => reminderNotificationId('housing', 'h1', 4), throwsArgumentError);
      expect(() => reminderNotificationId('housing', 'h1', -1), throwsArgumentError);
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
    });

    test('초기화가 cancelAll 로 기존 예약을 비우면 실패', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('deadlineNotifications.ids.housing', ['999']);
      backend.scheduled[999] = 'housing\nstale';
      await service.initialize();
      expect(backend.cancelAllCalls, 0);
      expect(backend.scheduled[999], 'housing\nstale');
    });

    test('sync 가 새 예약보다 먼저 기존 알림을 취소하면 실패', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('deadlineNotifications.ids.housing', ['999']);
      backend.scheduled[999] = 'housing\nstale';
      await service.initialize();
      await service.syncSavedNotices('housing', const [
        SavedNoticeReminderTarget(id: 'same', title: '항목', applicationStart: '2099-06-01', applicationEnd: '2099-06-20'),
      ]);
      final firstCancel = backend.calls.indexOf('cancel');
      final firstSchedule = backend.calls.indexOf('schedule');
      expect(backend.calls, isNot(contains('cancelAll')));
      expect(firstSchedule, greaterThanOrEqualTo(0));
      expect(firstCancel, greaterThan(firstSchedule));
      expect(backend.scheduled.containsKey(999), isFalse);
      expect(backend.scheduled.values.any((payload) => payload.startsWith('housing\n')), isTrue);
    });

    test('신청한 항목은 발표일이 없거나 지났으면 아무 알림도 걸지 않는다', () async {
      await service.initialize();
      await service.syncSavedNotices('housing', const [
        SavedNoticeReminderTarget(
          id: 'no-date',
          title: '발표일 미정',
          applicationStart: '2099-06-01',
          applicationEnd: '2099-06-20',
          applied: true,
        ),
        SavedNoticeReminderTarget(id: 'past', title: '지난 발표', applied: true, resultDate: '2000-01-01'),
        SavedNoticeReminderTarget(id: 'broken', title: '깨진 날짜', applied: true, resultDate: '2099-1'),
      ]);
      expect(backend.scheduled, isEmpty);
    });

    test('지난 마감은 예약하지 않는다', () async {
      await service.initialize();
      await service.syncSavedNotices('housing', const [
        SavedNoticeReminderTarget(id: 'old', title: '지난 공고', applicationStart: '2000-01-01', applicationEnd: '2000-01-02'),
      ]);
      expect(backend.scheduled, isEmpty);
    });

    test('마감 3일 전을 고르면 하루 전 대신 그 날에 건다', () async {
      await service.initialize();
      await service.syncSavedNotices('housing', const [
        SavedNoticeReminderTarget(
          id: 'n1',
          title: '공고',
          applicationEnd: '2099-06-20',
          deadlineLeadDays: 3,
        ),
      ]);
      final leadId = reminderNotificationId('housing', 'n1', 1);
      final dayId = reminderNotificationId('housing', 'n1', 2);
      expect(backend.scheduledTitle[leadId], '접수 마감이 3일 남았습니다');
      expect(backend.scheduledAt[leadId]?.day, 17);
      expect(backend.scheduledAt[leadId]?.month, 6);
      expect(backend.scheduledTitle[dayId], '오늘 접수가 마감됩니다');
    });

    test('신청한 항목은 접수 알림 대신 결과 발표 알림 하나만 건다', () async {
      await service.initialize();
      await service.syncSavedNotices('housing', const [
        SavedNoticeReminderTarget(
          id: 'applied',
          title: '신청한 공고',
          applicationStart: '2099-06-01',
          applicationEnd: '2099-06-20',
          applied: true,
          resultDate: '2099-07-10',
        ),
      ]);
      expect(backend.scheduled.keys, [reminderNotificationId('housing', 'applied', 3)]);
      expect(reminderLocation(backend.scheduled.values.single), HousingRoutes.notice('applied'));
    });

    test('신청을 되돌리면 결과 알림을 지우고 접수 알림을 다시 건다', () async {
      await service.initialize();
      const applied = SavedNoticeReminderTarget(
        id: 'n1',
        title: '공고',
        applicationStart: '2099-06-01',
        applicationEnd: '2099-06-20',
        applied: true,
        resultDate: '2099-07-10',
      );
      await service.syncSavedNotices('housing', const [applied]);
      await service.syncSavedNotices('housing', const [
        SavedNoticeReminderTarget(id: 'n1', title: '공고', applicationStart: '2099-06-01', applicationEnd: '2099-06-20'),
      ]);
      expect(backend.scheduled.containsKey(reminderNotificationId('housing', 'n1', 3)), isFalse);
      expect(backend.scheduled.keys.toSet(), {
        for (final slot in [0, 1, 2]) reminderNotificationId('housing', 'n1', slot),
      });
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
