import 'dart:convert';

import 'package:meta/meta.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../security/field_cipher.dart';

/// 최근 본 항목 한 줄. 제목은 상세를 열 때 같이 남긴다.
@immutable
class RecentViewEntry {
  const RecentViewEntry({required this.id, required this.title});

  final String id; // 항목 id
  final String title; // 목록·홈에 보여줄 제목

  Map<String, Object> toJson() => {'id': id, 'title': title};

  /// 형식이 아니면 null.
  static RecentViewEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final title = json['title'];
    if (id is! String || id.isEmpty || title is! String || title.trim().isEmpty) return null;
    return RecentViewEntry(id: id, title: title.trim());
  }

  @override
  bool operator ==(Object other) => other is RecentViewEntry && other.id == id && other.title == title;

  @override
  int get hashCode => Object.hash(id, title);
}

/// 서비스별 최근 본 목록 포트. 맨 앞이 가장 최근.
abstract interface class RecentViewsStore {
  /// 상한. 넘치면 오래된 것부터 버린다.
  static const maxCount = 10;

  List<RecentViewEntry> get current;
  bool get isLoaded;

  /// 저장된 목록을 읽는다. 없거나 읽을 수 없으면 빈 목록. 던지지 않는다.
  Future<List<RecentViewEntry>> load();

  /// [id] 를 맨 앞으로 올린다. 제목은 최신으로 바꾼다.
  Future<void> touch(String id, String title);
}

/// [entry] 를 맨 앞에 둔 새 목록. 같은 id 는 한 번만, 상한을 넘으면 뒤에서 자른다.
List<RecentViewEntry> withRecentView(List<RecentViewEntry> current, RecentViewEntry entry) {
  final next = [entry, ...current.where((e) => e.id != entry.id)];
  if (next.length <= RecentViewsStore.maxCount) return List.unmodifiable(next);
  return List.unmodifiable(next.take(RecentViewsStore.maxCount));
}

/// 저장 JSON 을 읽는다. 깨진 항목은 버리고, 깨진 JSON 이면 빈 목록.
List<RecentViewEntry> parseRecentViews(String json) {
  try {
    final decoded = jsonDecode(json);
    if (decoded is! List) return const [];
    final out = <RecentViewEntry>[];
    final seen = <String>{};
    for (final item in decoded) {
      final entry = RecentViewEntry.fromJson(item);
      if (entry == null || seen.contains(entry.id)) continue;
      seen.add(entry.id);
      out.add(entry);
      if (out.length >= RecentViewsStore.maxCount) break;
    }
    return List.unmodifiable(out);
  } on FormatException {
    return const [];
  }
}

/// 기기 저장소에 암호화해서 둔다. 서비스마다 [storageKey]·[cipherContext] 가 다르다.
class PrefsRecentViewsStore implements RecentViewsStore {
  PrefsRecentViewsStore(this._prefs, this._cipher, {required this.storageKey, required this.cipherContext});

  final SharedPreferences _prefs; // 기기 저장소
  final FieldCipher _cipher; // 암호화
  final String storageKey; // 저장 키
  final String cipherContext; // 암호문 용도 문자열

  List<RecentViewEntry> _current = const [];
  bool _loaded = false;
  int _writes = 0;

  @override
  List<RecentViewEntry> get current => _current;

  @override
  bool get isLoaded => _loaded;

  @override
  Future<List<RecentViewEntry>> load() async {
    final writesBefore = _writes;
    final read = await _read();
    if (_writes != writesBefore) return _current;
    _current = read;
    _loaded = true;
    return _current;
  }

  Future<List<RecentViewEntry>> _read() async {
    final raw = _prefs.getString(storageKey);
    if (raw == null) return const [];
    final plain = await _cipher.decrypt(raw, context: cipherContext);
    if (plain == null) {
      await _prefs.remove(storageKey);
      return const [];
    }
    return parseRecentViews(plain);
  }

  Future<void> _tail = Future.value();

  @override
  Future<void> touch(String id, String title) {
    if (id.isEmpty) return Future.error(ArgumentError.value(id, 'id', '항목 id 가 비어 있습니다.'));
    final trimmed = title.trim();
    if (trimmed.isEmpty) return Future.error(ArgumentError.value(title, 'title', '제목이 비어 있습니다.'));
    final run = _tail.then((_) => _touch(id, trimmed));
    _tail = run.catchError((Object _) {});
    return run;
  }

  Future<void> _touch(String id, String title) async {
    _writes++;
    final base = _loaded ? _current : await _read();
    _current = withRecentView(base, RecentViewEntry(id: id, title: title));
    _loaded = true;
    await _prefs.setString(
      storageKey,
      await _cipher.encrypt(jsonEncode([for (final e in _current) e.toJson()]), context: cipherContext),
    );
  }
}

/// 메모리에만 둔다. 테스트와 저장소가 필요 없는 조립에서 쓴다.
class MemoryRecentViewsStore implements RecentViewsStore {
  MemoryRecentViewsStore([List<RecentViewEntry> initial = const []]) : _current = List.unmodifiable(initial);

  List<RecentViewEntry> _current;

  @override
  List<RecentViewEntry> get current => _current;

  @override
  bool get isLoaded => true;

  @override
  Future<List<RecentViewEntry>> load() async => _current;

  @override
  Future<void> touch(String id, String title) async {
    if (id.isEmpty) throw ArgumentError.value(id, 'id', '항목 id 가 비어 있습니다.');
    final trimmed = title.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(title, 'title', '제목이 비어 있습니다.');
    _current = withRecentView(_current, RecentViewEntry(id: id, title: trimmed));
  }
}
