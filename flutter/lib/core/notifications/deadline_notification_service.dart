import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_route.dart';

/// 관심 항목의 접수·마감을 기기 로컬 알림으로 예약한다. (서버 푸시는 2차, 웹은 no-op)
abstract interface class DeadlineNotificationService {
  Future<void> initialize({void Function(String payload)? onOpenNotice});

  Future<bool> requestPermission();

  /// 한 섹션이 예약한 알림만 지운다.
  Future<void> cancelScope(String scope);

  /// [scope] 의 관심 항목을 현재 목록으로 다시 맞춘다. 초기화 전이면 예외.
  Future<void> syncSavedNotices(String scope, Iterable<SavedNoticeReminderTarget> targets);
}

/// 마감 알림을 걸 항목 한 건.
/// [applied] 면 접수 알림 대신 [resultDate] 결과 발표 알림만 건다.
@immutable
class SavedNoticeReminderTarget {
  const SavedNoticeReminderTarget({
    required this.id,
    required this.title,
    this.applicationStart,
    this.applicationEnd,
    this.applied = false,
    this.resultDate,
    this.deadlineLeadDays = 1,
  });

  final String id; // 항목 식별자
  final String title; // 알림 본문
  final String? applicationStart; // 접수 시작일
  final String? applicationEnd; // 접수 마감일
  final bool applied; // 이미 신청함
  final String? resultDate; // 결과 발표 예정일
  final int deadlineLeadDays; // 마감 N일 전 알림 (1 또는 3)
}

/// 플러그인 호출. 테스트는 이 포트를 가짜로 바꾼다.
abstract class DeadlineAlarmBackend {
  Future<void> prepare({
    required String channelId,
    required String channelName,
    required String channelDescription,
    required void Function(String? payload) onResponse,
  });

  Future<bool> requestPermission();

  Future<void> cancel(int id);

  Future<void> cancelAll();

  Future<void> schedule({
    required int id,
    required tz.TZDateTime at,
    required String title,
    required String body,
    required String payload,
    required String channelId,
    required String channelName,
  });
}

/// flutter_local_notifications 구현.
class PluginDeadlineAlarmBackend implements DeadlineAlarmBackend {
  PluginDeadlineAlarmBackend([FlutterLocalNotificationsPlugin? plugin]) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin; // 플랫폼 플러그인

  @override
  Future<void> prepare({
    required String channelId,
    required String channelName,
    required String channelDescription,
    required void Function(String? payload) onResponse,
  }) async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwin = DarwinInitializationSettings();
    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: darwin, macOS: darwin),
      onDidReceiveNotificationResponse: (response) => onResponse(response.payload),
    );
    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(
      AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.defaultImportance,
      ),
    );
  }

  @override
  Future<bool> requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, badge: false, sound: true) ?? false;
    }
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      final mac = _plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>();
      return await mac?.requestPermissions(alert: true, badge: false, sound: true) ?? false;
    }
    return true;
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<void> schedule({
    required int id,
    required tz.TZDateTime at,
    required String title,
    required String body,
    required String payload,
    required String channelId,
    required String channelName,
  }) {
    return _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: at,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(channelId, channelName),
        iOS: const DarwinNotificationDetails(),
        macOS: const DarwinNotificationDetails(),
      ),
      payload: payload,
    );
  }
}

/// 모바일·데스크톱. 웹은 [NoopDeadlineNotificationService].
class LocalDeadlineNotificationService implements DeadlineNotificationService {
  LocalDeadlineNotificationService({DeadlineAlarmBackend? backend, SharedPreferences? preferences})
    : _backend = backend ?? PluginDeadlineAlarmBackend(),
      _preferences = preferences;

  final DeadlineAlarmBackend _backend; // 예약·취소 구현
  final SharedPreferences? _preferences; // 섹션별 예약 id. 없으면 메모리만

  static const channelId = 'saved_deadlines';
  static const channelName = '관심 항목 접수·마감';
  static const channelDescription = '관심으로 저장한 공고·정책·제도·채용·생활 안내의 접수 시작과 마감, 신청한 항목의 결과 발표일을 알려 줍니다.';

  var _initialized = false;
  final _memoryIds = <String, Set<int>>{};

  @override
  Future<void> initialize({void Function(String payload)? onOpenNotice}) async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
    await _backend.prepare(
      channelId: channelId,
      channelName: channelName,
      channelDescription: channelDescription,
      onResponse: (payload) {
        if (payload != null && payload.isNotEmpty) onOpenNotice?.call(payload);
      },
    );
    // 기동 때 예약을 비우지 않는다. 섹션 sync 가 새 알림을 건 뒤 빠진 id 만 지운다.
    _initialized = true;
  }

  @override
  Future<bool> requestPermission() => _backend.requestPermission();

  @override
  Future<void> cancelScope(String scope) async {
    _requireScope(scope);
    _requireReady();
    await _cancelIds(_idsFor(scope));
    _memoryIds[scope] = {};
    await _writeIds(scope, {});
  }

  @override
  Future<void> syncSavedNotices(String scope, Iterable<SavedNoticeReminderTarget> targets) async {
    _requireScope(scope);
    _requireReady();
    final previous = _idsFor(scope);
    final now = tz.TZDateTime.now(tz.local);
    final next = <int>{};
    for (final item in targets) {
      if (item.id.isEmpty) continue;
      if (item.applied) {
        await _scheduleResult(scope, item, now, next);
        continue;
      }
      await _scheduleStart(scope, item, now, next);
      await _scheduleDeadline(scope, item, now, next);
    }
    // 새 예약이 올라간 뒤에만 빠지는 id 를 지운다. 중간에 죽어도 방금 건 알림은 남는다.
    await _cancelIds(previous.difference(next));
    _memoryIds[scope] = next;
    await _writeIds(scope, next);
  }

  Future<void> _scheduleStart(String scope, SavedNoticeReminderTarget item, tz.TZDateTime now, Set<int> next) async {
    final start = _parseDate(item.applicationStart);
    if (start == null) return;
    final at = _morningKst(start);
    if (!at.isAfter(now)) return;
    await _schedule(
      scope: scope,
      item: item,
      slot: 0,
      at: at,
      title: '접수가 시작됩니다',
      next: next,
    );
  }

  Future<void> _scheduleResult(String scope, SavedNoticeReminderTarget item, tz.TZDateTime now, Set<int> next) async {
    final day = _parseDate(item.resultDate);
    if (day == null) return;
    final at = _morningKst(day);
    if (!at.isAfter(now)) return;
    await _schedule(scope: scope, item: item, slot: 3, at: at, title: '오늘 결과가 발표됩니다', next: next);
  }

  Future<void> _scheduleDeadline(String scope, SavedNoticeReminderTarget item, tz.TZDateTime now, Set<int> next) async {
    final end = _parseDate(item.applicationEnd);
    if (end == null) return;
    final endMorning = _morningKst(end);
    final lead = item.deadlineLeadDays == 3 ? 3 : 1;
    final leadMorning = endMorning.subtract(Duration(days: lead));
    if (leadMorning.isAfter(now) && leadMorning.isBefore(endMorning)) {
      await _schedule(
        scope: scope,
        item: item,
        slot: 1,
        at: leadMorning,
        title: lead == 1 ? '접수 마감이 하루 남았습니다' : '접수 마감이 $lead일 남았습니다',
        next: next,
      );
    }
    if (endMorning.isAfter(now)) {
      await _schedule(
        scope: scope,
        item: item,
        slot: 2,
        at: endMorning,
        title: '오늘 접수가 마감됩니다',
        next: next,
      );
    }
  }

  Future<void> _schedule({
    required String scope,
    required SavedNoticeReminderTarget item,
    required int slot,
    required tz.TZDateTime at,
    required String title,
    required Set<int> next,
  }) async {
    final id = reminderNotificationId(scope, item.id, slot);
    next.add(id);
    await _backend.schedule(
      id: id,
      at: at,
      title: title,
      body: item.title,
      payload: encodeReminderPayload(scope, item.id),
      channelId: channelId,
      channelName: channelName,
    );
  }

  Set<int> _idsFor(String scope) {
    final memory = _memoryIds[scope] ?? {};
    final stored = _readIds(scope);
    return {...memory, ...stored};
  }

  Future<void> _cancelIds(Set<int> ids) async {
    for (final id in ids) {
      await _backend.cancel(id);
    }
  }

  Set<int> _readIds(String scope) {
    final raw = _preferences?.getStringList(_prefsKey(scope));
    if (raw == null) return {};
    return {for (final value in raw) int.tryParse(value) ?? -1}..remove(-1);
  }

  Future<void> _writeIds(String scope, Set<int> ids) async {
    final prefs = _preferences;
    if (prefs == null) return;
    await prefs.setStringList(_prefsKey(scope), [for (final id in ids) '$id']);
  }

  String _prefsKey(String scope) => 'deadlineNotifications.ids.$scope';

  void _requireScope(String scope) {
    if (scope.trim().isEmpty) {
      throw ArgumentError.value(scope, 'scope', '섹션 scope 가 비어 있습니다.');
    }
  }

  void _requireReady() {
    if (!_initialized) {
      throw StateError('알림 서비스가 초기화되지 않았습니다.');
    }
  }

  tz.TZDateTime? _parseDate(String? isoDate) {
    if (isoDate == null || isoDate.length < 10) return null;
    final y = int.tryParse(isoDate.substring(0, 4));
    final m = int.tryParse(isoDate.substring(5, 7));
    final d = int.tryParse(isoDate.substring(8, 10));
    if (y == null || m == null || d == null) return null;
    return tz.TZDateTime(tz.local, y, m, d);
  }

  tz.TZDateTime _morningKst(tz.TZDateTime day) => tz.TZDateTime(tz.local, day.year, day.month, day.day, 9);
}

/// 웹 등 알림 미지원 환경. 호출은 받고 예약은 하지 않는다.
/// 권한 창이 없으므로 거절로 보지 않는다. 관심 스위치가 꺼지지 않게 한다.
class NoopDeadlineNotificationService implements DeadlineNotificationService {
  @override
  Future<void> initialize({void Function(String payload)? onOpenNotice}) async {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> cancelScope(String scope) async {}

  @override
  Future<void> syncSavedNotices(String scope, Iterable<SavedNoticeReminderTarget> targets) async {}
}
