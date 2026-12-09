/// 관심 항목 로컬 알림의 scope·id·예약 번호. 코어는 서비스 모듈을 import 하지 않고 경로 문자열만 맞춘다.
library;

/// 섹션과 항목 id 를 알림 payload 로 묶는다. 줄바꿈은 구분자라 값에 넣을 수 없다.
String encodeReminderPayload(String scope, String id) {
  if (scope.isEmpty || id.isEmpty || scope.contains('\n') || id.contains('\n')) {
    throw ArgumentError('scope 와 id 는 비어 있지 않고 줄바꿈을 포함할 수 없습니다.');
  }
  return '$scope\n$id';
}

/// payload 를 scope·id 로 되돌린다. 형식이 아니면 null.
({String scope, String id})? decodeReminderPayload(String raw) {
  final separator = raw.indexOf('\n');
  if (separator <= 0 || separator >= raw.length - 1) return null;
  if (raw.indexOf('\n', separator + 1) != -1) return null;
  final scope = raw.substring(0, separator);
  final id = raw.substring(separator + 1);
  if (scope.isEmpty || id.isEmpty) return null;
  return (scope: scope, id: id);
}

/// 알림 탭이 열 상세 경로. 모르는 scope 는 null.
String? reminderLocation(String payload) {
  final parsed = decodeReminderPayload(payload);
  if (parsed == null) return null;
  final id = Uri.encodeComponent(parsed.id);
  return switch (parsed.scope) {
    'housing' => '/housing/notices/$id',
    'benefits' => '/benefits/programs/$id',
    'finance' => '/finance/schemes/$id',
    'jobs' => '/jobs/postings/$id',
    'living' => '/living/guides/$id',
    _ => null,
  };
}

/// 섹션·항목·슬롯(0 시작, 1 하루 전, 2 당일, 3 결과 발표)으로 안정적인 알림 id 를 만든다.
int reminderNotificationId(String scope, String entityId, int slot) {
  if (scope.isEmpty || entityId.isEmpty) {
    throw ArgumentError('scope 와 id 가 비어 있습니다.');
  }
  if (slot < 0 || slot > 3) {
    throw ArgumentError.value(slot, 'slot', '알림 슬롯은 0~3 만 허용합니다.');
  }
  var hash = 0x811c9dc5;
  for (final unit in '$scope\u0000$entityId\u0000$slot'.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  return hash == 0 ? 1 : hash;
}
