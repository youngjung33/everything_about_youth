import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../security/field_cipher.dart';
import 'application_record.dart';

/// 서비스별 신청 기록 저장 포트. 항목 id → 기록.
abstract interface class ApplicationTrackerStore {
  /// 관심 저장 상한과 같다. 넘치면 오래 바꾼 기록부터 버린다.
  static const maxCount = 100;

  Map<String, ApplicationRecord> get current;
  bool get isLoaded;

  /// 저장된 기록을 읽는다. 없거나 읽을 수 없으면 빈 맵. 던지지 않는다.
  Future<Map<String, ApplicationRecord>> load();

  /// [record] 가 null 이면 그 항목 기록을 지운다.
  Future<void> put(String id, ApplicationRecord? record);
}

/// 기기 저장소에 암호화해서 둔다. 서비스마다 [storageKey]·[cipherContext] 가 다르다.
class PrefsApplicationTrackerStore implements ApplicationTrackerStore {
  PrefsApplicationTrackerStore(this._prefs, this._cipher, {required this.storageKey, required this.cipherContext});

  final SharedPreferences _prefs; // 기기 저장소
  final FieldCipher _cipher; // 암호화
  final String storageKey; // 저장 키
  final String cipherContext; // 암호문 용도 문자열

  Map<String, ApplicationRecord> _current = const {};
  bool _loaded = false;
  int _writes = 0;

  @override
  Map<String, ApplicationRecord> get current => _current;

  @override
  bool get isLoaded => _loaded;

  @override
  Future<Map<String, ApplicationRecord>> load() async {
    final writesBefore = _writes;
    final read = await _read();
    if (_writes != writesBefore) return _current;
    _current = read;
    _loaded = true;
    return _current;
  }

  Future<Map<String, ApplicationRecord>> _read() async {
    final raw = _prefs.getString(storageKey);
    if (raw == null) return const {};
    final plain = await _cipher.decrypt(raw, context: cipherContext);
    if (plain == null) {
      await _prefs.remove(storageKey);
      return const {};
    }
    return parseApplicationRecords(plain);
  }

  Future<void> _tail = Future.value();

  /// 쓰기는 한 번에 하나씩. 겹치면 앞선 기록이 사라진다.
  @override
  Future<void> put(String id, ApplicationRecord? record) {
    if (id.isEmpty) return Future.error(ArgumentError.value(id, 'id', '항목 id 가 비어 있습니다.'));
    final run = _tail.then((_) => _put(id, record));
    _tail = run.catchError((Object _) {});
    return run;
  }

  Future<void> _put(String id, ApplicationRecord? record) async {
    _writes++;
    // 읽기 전에 쓰면 저장된 다른 항목 기록을 덮어쓴다.
    final base = _loaded ? _current : await _read();
    _current = withApplicationRecord(base, id, record);
    _loaded = true;
    if (_current.isEmpty) {
      await _prefs.remove(storageKey);
    } else {
      await _prefs.setString(
        storageKey,
        await _cipher.encrypt(jsonEncode(_current.map((k, v) => MapEntry(k, v.toJson()))), context: cipherContext),
      );
    }
  }
}

/// 메모리에만 둔다. 테스트와 저장소가 필요 없는 조립에서 쓴다.
class MemoryApplicationTrackerStore implements ApplicationTrackerStore {
  MemoryApplicationTrackerStore([Map<String, ApplicationRecord> initial = const {}])
    : _current = Map.unmodifiable(initial);

  Map<String, ApplicationRecord> _current;

  @override
  Map<String, ApplicationRecord> get current => _current;

  @override
  bool get isLoaded => true;

  @override
  Future<Map<String, ApplicationRecord>> load() async => _current;

  @override
  Future<void> put(String id, ApplicationRecord? record) async {
    if (id.isEmpty) throw ArgumentError.value(id, 'id', '항목 id 가 비어 있습니다.');
    _current = withApplicationRecord(_current, id, record);
  }
}

/// 저장 JSON 을 읽는다. 깨진 항목은 버리고, 깨진 JSON 이면 빈 맵.
Map<String, ApplicationRecord> parseApplicationRecords(String json) {
  try {
    final decoded = jsonDecode(json);
    if (decoded is! Map) return const {};
    final out = <String, ApplicationRecord>{};
    for (final entry in decoded.entries) {
      final id = entry.key;
      final record = ApplicationRecord.fromJson(entry.value);
      if (id is String && id.isNotEmpty && record != null) out[id] = record;
    }
    return Map.unmodifiable(_capped(out));
  } on FormatException {
    return const {};
  }
}

/// [id] 기록을 바꾼 새 맵. 상한을 넘으면 마지막으로 바꾼 날이 오래된 것부터 뺀다.
Map<String, ApplicationRecord> withApplicationRecord(
  Map<String, ApplicationRecord> current,
  String id,
  ApplicationRecord? record,
) {
  final next = {...current};
  if (record == null) {
    next.remove(id);
  } else {
    next[id] = record;
  }
  return Map.unmodifiable(_capped(next, keep: id));
}

Map<String, ApplicationRecord> _capped(Map<String, ApplicationRecord> records, {String? keep}) {
  if (records.length <= ApplicationTrackerStore.maxCount) return records;
  final oldestFirst = records.keys.where((id) => id != keep).toList()
    ..sort((a, b) => records[a]!.updatedOn.compareTo(records[b]!.updatedOn));
  final drop = oldestFirst.take(records.length - ApplicationTrackerStore.maxCount).toSet();
  return {
    for (final e in records.entries)
      if (!drop.contains(e.key)) e.key: e.value,
  };
}
