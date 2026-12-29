/// 로컬 카탈로그가 목록·판정에 쓰는 공통 값.
class LocalCatalog {
  LocalCatalog._();

  static const sidos = [
    '서울',
    '부산',
    '대구',
    '인천',
    '광주',
    '대전',
    '울산',
    '세종',
    '경기',
    '강원',
    '충북',
    '충남',
    '전북',
    '전남',
    '경북',
    '경남',
    '제주',
  ];

  static const verdicts = [
    ('eligible', '신청 가능'),
    ('check', '조건 확인 필요'),
    ('ineligible', '신청 불가'),
  ];

  static const sorts = [
    ('deadline', '마감 임박순'),
    ('latest', '최신 공고순'),
  ];

  static const urbanWorkerIncome = [
    3813363,
    5866270,
    8168429,
    8802202,
    9326985,
    9906263,
    10485541,
    11064819,
  ];

  /// KST 기준 오늘 (YYYY-MM-DD)
  static String today([DateTime? now]) {
    final kst = (now ?? DateTime.now().toUtc()).toUtc().add(const Duration(hours: 9));
    final y = kst.year.toString().padLeft(4, '0');
    final m = kst.month.toString().padLeft(2, '0');
    final d = kst.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// 날짜가 없으면 접수중으로 본다. 서버와 같다.
  static String statusOf({String? start, String? end, required String today, bool receptionClosed = false}) {
    if (receptionClosed) return 'closed';
    if (start != null && start.isNotEmpty && today.compareTo(start) < 0) return 'upcoming';
    if (end != null && end.isNotEmpty && today.compareTo(end) > 0) return 'closed';
    return 'open';
  }

  static String? dday({required String status, String? start, String? end, required String today}) {
    if (status == 'closed') return '마감';
    if (status == 'upcoming' && start != null) {
      final days = _daysBetween(today, start);
      return days == 0 ? '오늘 시작' : 'D-$days 시작';
    }
    if (end == null || end.isEmpty) return null;
    final days = _daysBetween(today, end);
    if (days == 0) return '오늘 마감';
    return 'D-$days';
  }

  static int _daysBetween(String from, String to) {
    final a = DateTime.tryParse(from);
    final b = DateTime.tryParse(to);
    if (a == null || b == null) return 0;
    return b.difference(a).inDays;
  }

  static String? googleCalendarUrl({required String title, String? end}) {
    if (end == null || end.length < 10) return null;
    final day = end.substring(0, 10).replaceAll('-', '');
    final next = DateTime.tryParse(end.substring(0, 10))?.add(const Duration(days: 1));
    if (next == null) return null;
    final nextDay =
        '${next.year.toString().padLeft(4, '0')}${next.month.toString().padLeft(2, '0')}${next.day.toString().padLeft(2, '0')}';
    final text = Uri.encodeComponent(title);
    return 'https://calendar.google.com/calendar/render?action=TEMPLATE&text=$text&dates=$day/$nextDay';
  }

  /// 로컬 모드 참고 판정. 주소만 있는 항목은 기관 페이지 확인으로 둔다.
  static ({String verdict, String label, List<String> reasons, List<String> notes}) eligibility({
    required bool hasProfile,
    required bool addressOnly,
    required bool closed,
    bool? isHomeless,
  }) {
    const notes = ['공고문이 우선합니다. 참고용입니다.'];
    if (closed) {
      return (verdict: 'ineligible', label: '신청 불가', reasons: ['접수가 마감되었습니다.'], notes: notes);
    }
    if (addressOnly) {
      return (verdict: 'check', label: '조건 확인 필요', reasons: ['기관 페이지에서 확인'], notes: notes);
    }
    if (!hasProfile) {
      return (verdict: 'check', label: '조건 확인 필요', reasons: ["'내 조건'을 입력하면 신청 가능 여부를 판정합니다."], notes: notes);
    }
    if (isHomeless == false) {
      return (verdict: 'ineligible', label: '신청 불가', reasons: ['무주택 요건을 충족하지 않습니다.'], notes: notes);
    }
    return (verdict: 'eligible', label: '신청 가능', reasons: ['입력하신 조건으로 참고 판정했습니다. 공고문을 확인하세요.'], notes: notes);
  }

  static bool regionMatches({
    required List<String> itemSidos,
    required Set<String> filterSidos,
    required String sigungu,
    List<String?> itemSigungus = const [],
  }) {
    if (filterSidos.isEmpty) return true;
    if (itemSidos.isEmpty) return true;
    if (!itemSidos.any(filterSidos.contains)) return false;
    final q = sigungu.trim();
    if (q.isEmpty) return true;
    if (itemSigungus.isEmpty) return true;
    return itemSigungus.any((s) => s == null || s.isEmpty || s == q);
  }

  static String regionLabel(List<({String sido, String? sigungu})> regions) {
    if (regions.isEmpty) return '전국';
    return regions.map((r) => r.sigungu == null || r.sigungu!.isEmpty ? r.sido : '${r.sido} ${r.sigungu}').join(', ');
  }
}
