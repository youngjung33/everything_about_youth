import 'package:shared_preferences/shared_preferences.dart';

/// 마지막으로 가져온 로컬 카탈로그 JSON. 다음 수집이 실패하면 이 값을 쓴다.
class CatalogCache {
  CatalogCache(this._prefs, this.key);

  final SharedPreferences _prefs; // _prefs
  final String key; // key

  /// 수집 실패 때 캐시를 유지하는 최대 기간.
  static const maxAge = Duration(days: 7);

  String? read() => _prefs.getString(key);

  Future<void> write(String json) => _prefs.setString(key, json);

  /// [savedAt] 이 없거나 [maxAge] 를 넘기면 오래된 캐시로 본다.
  static bool isFresh(String? savedAt, DateTime now) {
    if (savedAt == null || savedAt.isEmpty) return false;
    final parsed = DateTime.tryParse(savedAt);
    if (parsed == null) return false;
    return now.toUtc().difference(parsed.toUtc()) <= maxAge;
  }
}
