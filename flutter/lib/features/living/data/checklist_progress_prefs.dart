import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/security/field_cipher.dart';
import '../domain/checklist_progress.dart';
import '../domain/repositories/checklist_progress_store.dart';

/// 체크리스트 진행을 이 기기에 암호화해서 둔다.
class ChecklistProgressPrefs implements ChecklistProgressStore {
  ChecklistProgressPrefs(this._prefs, this._cipher);

  final SharedPreferences _prefs; // 기기 저장소
  final FieldCipher _cipher; // 암호화

  static const storageKey = 'eay.livingChecklist.v1';
  static const cipherContext = 'living.checklist';

  Map<String, ChecklistProgress> _current = const {};
  bool _loaded = false;
  int _writes = 0;
  Future<void> _tail = Future.value();

  @override
  Map<String, ChecklistProgress> get current => _current;

  @override
  bool get isLoaded => _loaded;

  @override
  Future<Map<String, ChecklistProgress>> load() async {
    final writesBefore = _writes;
    final read = await _read();
    if (_writes != writesBefore) return _current;
    _current = read;
    _loaded = true;
    return _current;
  }

  Future<Map<String, ChecklistProgress>> _read() async {
    final raw = _prefs.getString(storageKey);
    if (raw == null) return const {};
    final plain = await _cipher.decrypt(raw, context: cipherContext);
    if (plain == null) {
      await _prefs.remove(storageKey);
      return const {};
    }
    return parseChecklistProgress(plain);
  }

  /// 쓰기는 한 번에 하나씩. 겹치면 앞선 체크가 사라진다.
  @override
  Future<void> put(String guideId, ChecklistProgress? progress) {
    if (guideId.isEmpty) return Future.error(ArgumentError.value(guideId, 'guideId', '가이드 id 가 비어 있습니다.'));
    final run = _tail.then((_) => _put(guideId, progress));
    _tail = run.catchError((Object _) {});
    return run;
  }

  Future<void> _put(String guideId, ChecklistProgress? progress) async {
    _writes++;
    final base = _loaded ? _current : await _read();
    _current = withChecklistProgress(base, guideId, progress);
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

/// 메모리에만 둔다. 테스트용.
class MemoryChecklistProgressStore implements ChecklistProgressStore {
  MemoryChecklistProgressStore([Map<String, ChecklistProgress> initial = const {}])
    : _current = Map.unmodifiable(initial);

  Map<String, ChecklistProgress> _current;

  @override
  Map<String, ChecklistProgress> get current => _current;

  @override
  bool get isLoaded => true;

  @override
  Future<Map<String, ChecklistProgress>> load() async => _current;

  @override
  Future<void> put(String guideId, ChecklistProgress? progress) async {
    if (guideId.isEmpty) throw ArgumentError.value(guideId, 'guideId', '가이드 id 가 비어 있습니다.');
    _current = withChecklistProgress(_current, guideId, progress);
  }
}

/// 저장 JSON 을 읽는다. 깨진 항목은 버리고, 깨진 JSON 이면 빈 맵.
Map<String, ChecklistProgress> parseChecklistProgress(String json) {
  try {
    final decoded = jsonDecode(json);
    if (decoded is! Map) return const {};
    final out = <String, ChecklistProgress>{};
    for (final entry in decoded.entries) {
      final progress = ChecklistProgress.fromJson(entry.value);
      if (entry.key is String && (entry.key as String).isNotEmpty && progress != null) {
        out[entry.key as String] = progress;
      }
    }
    return Map.unmodifiable(_capped(out));
  } on FormatException {
    return const {};
  }
}

/// [guideId] 기록을 바꾼 새 맵.
Map<String, ChecklistProgress> withChecklistProgress(
  Map<String, ChecklistProgress> current,
  String guideId,
  ChecklistProgress? progress,
) {
  final next = {...current};
  if (progress == null || progress.isEmpty) {
    next.remove(guideId);
  } else {
    next[guideId] = progress;
  }
  return Map.unmodifiable(_capped(next, keep: guideId));
}

Map<String, ChecklistProgress> _capped(Map<String, ChecklistProgress> all, {String? keep}) {
  if (all.length <= ChecklistProgressStore.maxCount) return all;
  final leastFirst = all.keys.where((id) => id != keep).toList()
    ..sort((a, b) => all[a]!.doneCount.compareTo(all[b]!.doneCount));
  final drop = leastFirst.take(all.length - ChecklistProgressStore.maxCount).toSet();
  return {
    for (final e in all.entries)
      if (!drop.contains(e.key)) e.key: e.value,
  };
}
