import 'package:everything_about_youth/core/notifications/deadline_notification_service.dart';
import 'package:everything_about_youth/core/notifications/reminder_sync_outcome.dart';
import 'package:everything_about_youth/features/housing/domain/notice.dart';
import 'package:everything_about_youth/features/housing/domain/repositories/saved_notice_reminder_prefs_store.dart';
import 'package:everything_about_youth/features/housing/presentation/saved_notice_reminder_logic.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fixtures.dart';

class FakeReminderPrefs implements SavedNoticeReminderPrefsStore {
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

SavedNoticeList _list(List<String> ids) => SavedNoticeList(
  items: [for (final id in ids) NoticeSummary.fromJson(summaryJson(id: id))],
  total: ids.length,
  today: '2026-10-13',
);

void main() {
  test('알림이 꺼져 있으면 그 섹션만 취소하고 sync 하지 않는다', () async {
    final prefs = FakeReminderPrefs(enabled: false);
    final service = RecordingNotificationService();
    await applySavedNoticeReminders(prefs: prefs, service: service, list: _list(['n1']));
    expect(service.cancelledScopes, [housingReminderScope]);
    expect(service.permissionCalls, 0);
    expect(service.lastScope, isNull);
    expect(service.lastTargets, isEmpty);
  });

  test('권한을 거절하면 스위치를 끄고 그 섹션 알림을 지운다', () async {
    final prefs = FakeReminderPrefs();
    final service = RecordingNotificationService()..allowPermission = false;
    final outcome = await applySavedNoticeReminders(prefs: prefs, service: service, list: _list(['n1']));
    expect(outcome, ReminderSyncOutcome.denied);
    expect(prefs.enabled, isFalse);
    expect(service.permissionCalls, 1);
    expect(service.cancelledScopes, [housingReminderScope]);
    expect(service.lastScope, isNull);
  });

  test('켜져 있으면 권한을 요청하고 대상을 sync 한다', () async {
    final service = RecordingNotificationService();
    await applySavedNoticeReminders(
      prefs: FakeReminderPrefs(),
      service: service,
      list: _list(['a', 'b']),
    );
    expect(service.cancelledScopes, isEmpty);
    expect(service.lastScope, housingReminderScope);
    expect(service.permissionCalls, 1);
    expect(service.lastTargets, hasLength(2));
    expect(service.lastTargets.first.id, 'a');
    expect(service.lastTargets.first.applicationStart, '2026-10-01');
    expect(service.lastTargets.first.applicationEnd, '2026-10-16');
  });

  test('관심 공고가 비어 있으면 빈 targets 로 sync 한다', () async {
    final service = RecordingNotificationService();
    await applySavedNoticeReminders(
      prefs: FakeReminderPrefs(),
      service: service,
      list: const SavedNoticeList(items: [], total: 0, today: ''),
    );
    expect(service.lastTargets, isEmpty);
    expect(service.permissionCalls, 1);
  });
}
