import 'package:everything_about_youth/core/notifications/deadline_notification_service.dart';
import 'package:everything_about_youth/core/notifications/reminder_sync_outcome.dart';
import 'package:everything_about_youth/features/jobs/domain/job_posting.dart';
import 'package:everything_about_youth/features/jobs/domain/repositories/saved_posting_reminder_prefs_store.dart';
import 'package:everything_about_youth/features/jobs/presentation/saved_posting_reminder_logic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/jobs_fixtures.dart';

class FakeReminderPrefs implements SavedPostingReminderPrefsStore {
  FakeReminderPrefs({this.enabled = true, this.deadlineLeadDays = 1});

  @override
  bool enabled;

  @override
  int deadlineLeadDays;

  @override
  Future<void> setEnabled(bool value) async {
    enabled = value;
  }

  @override
  Future<void> setDeadlineLeadDays(int days) async {
    deadlineLeadDays = days;
  }
}

class RecordingNotificationService implements DeadlineNotificationService {
  final cancelledScopes = <String>[];
  String? lastScope;
  var permissionCalls = 0;
  var allowPermission = true;
  List<SavedNoticeReminderTarget> lastTargets = const [];

  @override
  Future<void> cancelScope(String scope) async => cancelledScopes.add(scope);

  @override
  Future<void> initialize({void Function(String payload)? onOpenNotice}) async {}

  @override
  Future<bool> requestPermission() async {
    permissionCalls++;
    return allowPermission;
  }

  @override
  Future<void> syncSavedNotices(String scope, Iterable<SavedNoticeReminderTarget> targets) async {
    lastScope = scope;
    lastTargets = [...targets];
  }
}

SavedPostingList _list(List<String> ids) => SavedPostingList(
  items: [for (final id in ids) PostingSummary.fromJson(postingSummaryJson(id: id))],
  total: ids.length,
  today: '2026-10-13',
);

void main() {
  test('알림이 꺼져 있으면 그 섹션만 취소하고 sync 하지 않는다', () async {
    final prefs = FakeReminderPrefs(enabled: false);
    final service = RecordingNotificationService();
    await applySavedPostingReminders(prefs: prefs, service: service, list: _list(['b1']));
    expect(service.cancelledScopes, [jobsReminderScope]);
    expect(service.permissionCalls, 0);
    expect(service.lastScope, isNull);
    expect(service.lastTargets, isEmpty);
  });

  test('권한을 거절하면 스위치를 끄고 그 섹션 알림을 지운다', () async {
    final prefs = FakeReminderPrefs();
    final service = RecordingNotificationService()..allowPermission = false;
    final outcome = await applySavedPostingReminders(prefs: prefs, service: service, list: _list(['b1']));
    expect(outcome, ReminderSyncOutcome.denied);
    expect(prefs.enabled, isFalse);
    expect(service.permissionCalls, 1);
    expect(service.cancelledScopes, [jobsReminderScope]);
    expect(service.lastScope, isNull);
  });

  test('켜져 있으면 권한을 요청하고 대상을 sync 한다', () async {
    final service = RecordingNotificationService();
    await applySavedPostingReminders(
      prefs: FakeReminderPrefs(),
      service: service,
      list: _list(['a', 'b']),
    );
    expect(service.cancelledScopes, isEmpty);
    expect(service.lastScope, jobsReminderScope);
    expect(service.permissionCalls, 1);
    expect(service.lastTargets, hasLength(2));
    expect(service.lastTargets.first.id, 'a');
    expect(service.lastTargets.first.applicationStart, '2026-10-01');
    expect(service.lastTargets.first.applicationEnd, '2026-10-20');
  });

  test('관심 정책이 비어 있으면 빈 targets 로 sync 한다', () async {
    final service = RecordingNotificationService();
    await applySavedPostingReminders(
      prefs: FakeReminderPrefs(),
      service: service,
      list: const SavedPostingList(items: [], total: 0, today: ''),
    );
    expect(service.lastTargets, isEmpty);
    expect(service.permissionCalls, 1);
  });
}
