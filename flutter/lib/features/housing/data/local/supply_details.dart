import '../../../../core/local/board_text.dart';

/// 상세 페이지 표에서 읽은 주택형 한 줄.
class BoardUnit {
  const BoardUnit({this.name, this.area, this.households, this.deposit, this.rent});

  final String? name; // 주택형
  final double? area; // 전용면적(㎡)
  final int? households; // 이번 공급 세대수
  final int? deposit; // 보증금·분양가(원)
  final int? rent; // 월임대료(원)

  Map<String, Object?> toJson() => {
    if (name != null) 'n': name,
    if (area != null) 'a': area,
    if (households != null) 'h': households,
    if (deposit != null) 'd': deposit,
    if (rent != null) 'r': rent,
  };

  static BoardUnit? fromJson(Object? raw) {
    if (raw is! Map) return null;
    int? i(Object? v) => v is num ? v.toInt() : null;
    return BoardUnit(
      name: raw['n'] is String ? raw['n'] as String : null,
      area: raw['a'] is num ? (raw['a'] as num).toDouble() : null,
      households: i(raw['h']),
      deposit: i(raw['d']),
      rent: i(raw['r']),
    );
  }
}

/// 상세 페이지의 공급 정보 요약.
class SupplyDetails {
  const SupplyDetails({this.units = const [], this.households, this.addresses = const [], this.regionText = ''});

  final List<BoardUnit> units; // 주택형
  final int? households; // 공급 세대수
  final List<String> addresses; // 소재지
  final String regionText; // 지역을 찾을 공급정보 구간

  Iterable<double> get _areas => units.map((u) => u.area).whereType<double>();
  double? get minArea => _areas.isEmpty ? null : _areas.reduce((a, b) => a < b ? a : b);
  double? get maxArea => _areas.isEmpty ? null : _areas.reduce((a, b) => a > b ? a : b);
  int? get minDeposit => _min(units.map((u) => u.deposit));
  int? get minRent => _min(units.map((u) => u.rent));
}

int? _min(Iterable<int?> values) {
  int? out;
  for (final v in values) {
    if (v != null && (out == null || v < out)) out = v;
  }
  return out;
}

int? _int(String cell) {
  final m = RegExp(r'^(\d[\d,]*)\s*(?:세대|호|원)?$').firstMatch(cell.trim());
  final n = m == null ? null : int.tryParse(m.group(1)!.replaceAll(',', ''));
  return n == null || n <= 0 ? null : n;
}

double? _area(String cell) {
  final n = double.tryParse(cell.replaceAll(RegExp(r'㎡|m²|m2'), '').trim());
  return n == null || n < 8 || n > 300 ? null : n;
}

List<String> _cells(String row) => [
  for (final m in RegExp(r'<t[hd][^>]*>([\s\S]*?)</t[hd]>', caseSensitive: false).allMatches(row)) htmlToPlain(m.group(1)!),
];

/// LH·GH 상세의 주택형 표에서 이번 공급 세대수와 금액을 읽는다.
SupplyDetails parseSupplyTables(String html, {String? text}) {
  final units = <BoardUnit>[];
  for (final table in RegExp(r'<table[\s\S]*?</table>', caseSensitive: false).allMatches(html)) {
    final t = table.group(0)!;
    if (!t.contains('금회')) continue;
    final rows = [for (final r in RegExp(r'<tr[^>]*>([\s\S]*?)</tr>', caseSensitive: false).allMatches(t)) _cells(r.group(1)!)];
    if (rows.length < 2) continue;
    final head = [for (final h in rows.first) h.replaceAll(' ', '')];
    final count = head.indexWhere((h) => h.contains('금회'));
    if (count < 0) continue;
    final area = head.indexWhere((h) => h.contains('전용'));
    final deposit = head.indexWhere((h) => h.contains('보증금') || h.contains('분양가'));
    final rent = head.indexWhere((h) => h.contains('임대료'));
    int? money(List<String> row, int i) {
      if (i < 0) return null;
      final v = _int(row[i]);
      if (v == null) return null;
      final won = head[i].contains('천원') ? v * 1000 : head[i].contains('만원') ? v * 10000 : v;
      return won >= 10000 ? won : null;
    }

    for (final row in rows.skip(1)) {
      if (row.length != head.length || RegExp(r'^(합계|소계|계|총계)$').hasMatch(row.first.replaceAll(' ', ''))) continue;
      final unit = BoardUnit(
        name: row.first,
        area: area < 0 ? null : _area(row[area]),
        households: _int(row[count]),
        deposit: money(row, deposit),
        rent: money(row, rent),
      );
      if (unit.households != null || unit.area != null) units.add(unit);
    }
  }
  final body = text ?? htmlToPlain(html);
  var total = units.fold<int>(0, (sum, u) => sum + (u.households ?? 0));
  if (total == 0) {
    for (final m in RegExp(r'공급호수\s*(?:당첨자수\s*)?모집인원\s*(?:신청건수\s*)?합계\s*(\d[\d,]*)').allMatches(body)) {
      final v = _int(m.group(1)!) ?? 0;
      if (v > total) total = v;
    }
  }
  if (total == 0) {
    final m = RegExp(r'모집인원\s*합계\s*(\d[\d,]*)').firstMatch(body);
    total = m == null ? 0 : _int(m.group(1)!) ?? 0;
  }
  final addresses = [
    for (final m in RegExp(r'소재지\s*[:：]?\s*([가-힣]+(?:시|도)\s+[가-힣0-9A-Za-z ,·~\-()]{2,90}?)(?=\s*(?:전용면적|총\s*세대수|모집호수|$))').allMatches(body)) m.group(1)!.trim(),
  ];
  final from = body.indexOf('공급정보');
  var region = '';
  if (from >= 0) {
    final rest = body.substring(from);
    final stop = RegExp(r'공급일정|접수처|신청자격|기타사항').firstMatch(rest);
    region = rest.substring(0, stop?.start ?? rest.length.clamp(0, 6000));
  }
  return SupplyDetails(units: units, households: total > 0 ? total : null, addresses: addresses, regionText: region);
}

/// 청약홈 상세에서 소재지·공급규모·전용면적을 읽는다.
SupplyDetails parseApplyhomeDetail(String text) {
  final address = RegExp(r'공급위치\s*[:：]?\s*(.{4,100}?)\s*공급규모').firstMatch(text)?.group(1);
  final count = RegExp(r'공급규모\s*[:：]?\s*(\d[\d,]*)\s*(?:세대|실|호)').firstMatch(text)?.group(1);
  final units = <BoardUnit>[];
  final seen = <String>{};
  for (final m in RegExp(r'(?<![\d.])(\d{3}\.\d{2,4})([A-Za-z][A-Za-z0-9-]*)?(?![\d])').allMatches(text)) {
    final area = _area(m.group(1)!);
    if (area == null || !seen.add(m.group(0)!)) continue;
    units.add(BoardUnit(name: m.group(0), area: area));
  }
  return SupplyDetails(units: units, households: count == null ? null : _int(count), addresses: [?address]);
}

/// 목록 유형과 제목으로 공급유형을 정한다. 서버 분류와 같은 규칙이다.
String classifySupply(String category, String title, {bool sale = false}) {
  final c = category.replaceAll(' ', '');
  final t = title.replaceAll(' ', '');
  if (RegExp(r'이익공유|지분적립').hasMatch(c)) return 'public_sale';
  if (sale || (c.contains('분양') && !c.contains('임대'))) {
    return c.contains('신혼희망') || t.contains('신혼희망타운') ? 'newlywed_hope_town' : 'public_sale';
  }
  var type = parseSupplyType(c);
  if (type == 'other' && RegExp(r'집주인임대|다가구임대|매입').hasMatch(c)) type = 'purchase_rental';
  if (type == 'other') type = parseSupplyType(t);
  if (type == 'other' && RegExp(r'집주인임대|든든전세').hasMatch(t)) type = 'purchase_rental';
  return refineSupplyType(type, t);
}

final _otherGroups = RegExp(r'신혼|고령|다자녀|일반');

/// 매입임대·기타 공고의 제목이 청년 전용이면 청년매입임대로 본다.
String refineSupplyType(String type, String title) {
  final t = title.replaceAll(RegExp(r'\s+'), '');
  if (type == 'youth_purchase_rental') return t.contains('청년') && _otherGroups.hasMatch(t) ? 'purchase_rental' : type;
  if ((type == 'purchase_rental' || type == 'other') && isYouthOnlyTitle(t)) return 'youth_purchase_rental';
  return type;
}

/// 제목이 청년만 대상으로 하면 true.
bool isYouthOnlyTitle(String title) =>
    title.contains('청년') && !_otherGroups.hasMatch(title.replaceAll(RegExp(r'\s+'), ''));
