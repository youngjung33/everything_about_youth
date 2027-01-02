import '../../../../core/local/board_text.dart';
import '../../../../core/local/local_catalog.dart';

const _aliases = <(String, List<String>)>[
  ('서울', ['서울특별시', '서울시', '서울']),
  ('부산', ['부산광역시', '부산시', '부산']),
  ('대구', ['대구광역시', '대구시', '대구']),
  ('인천', ['인천광역시', '인천시', '인천']),
  ('광주', ['광주광역시', '광주']),
  ('대전', ['대전광역시', '대전시', '대전']),
  ('울산', ['울산광역시', '울산시', '울산']),
  ('세종', ['세종특별자치시', '세종시', '세종']),
  ('경기', ['경기도', '경기']),
  ('강원', ['강원특별자치도', '강원도', '강원']),
  ('충북', ['충청북도', '충북']),
  ('충남', ['충청남도', '충남']),
  ('전북', ['전북특별자치도', '전라북도', '전북']),
  ('전남', ['전라남도', '전남']),
  ('경북', ['경상북도', '경북']),
  ('경남', ['경상남도', '경남']),
  ('제주', ['제주특별자치도', '제주도', '제주']),
];

final _merged = RegExp(r'(?:전남\s*[·ㆍ・,/&]?\s*광주|광주\s*[·ㆍ・,/&]?\s*전남)(?:\s*통합\s*(?:특별시|특별|시)?)?(?:\s*지역\s*본부)?');

const _groups = {'대구': '경북', '대전': '충남', '부산': '울산'};

List<String>? _groupIn(String text) {
  for (final e in _groups.entries) {
    if (RegExp('${e.key}\\s*[·ㆍ・,/&]?\\s*${e.value}').hasMatch(text)) return [e.key, e.value];
  }
  return null;
}
final _gwangjuPlace = RegExp(
  r'(?:(?<![가-힣])|광주(?:광역시|시)?\s*)(?:광산구|[동서남북]구)(?!역|매|조|분|입|비|축|성|간)'
  r'|(?<![가-힣])광주\s*(?:첨단|하남|선운|오치|우산|쌍촌|효천|수완|두암|각화|도산|용산|동림|운남|월산|진월|봉선|상무|금호|풍암|신창|신가|일곡|매곡|용봉|문흥|운암|임동|학동|계림|산수|지산|주월|백운|화정|농성|치평|마륵|송정|월곡|비아|신용|삼각|본촌|월출|장덕|흑석|소촌|송암|행암|노대|월남|내방|광천|유촌|동천|방림)'
  r'|(?<![가-힣])(?:효천|수완|선운|쌍촌|두암|각화)|광주광역시|(?<![가-힣])광주(?:\s*지역|$|[\s,·ㆍ)\]])',
);
final _jeonnamPlace = RegExp(
  r'(?:(?<![가-힣])|전남|전라남도)\s*(?:목포|여수|순천|나주|광양|담양|곡성|구례|고흥|보성|화순|장흥|강진|해남|영암|무안|함평|영광|장성|완도|진도|신안)(?!로|대로|길)|(?<![가-힣])(?:빛가람|남악|전라남도|전남)',
);

/// LH 지역본부가 함께 맡는 시도.
const _partners = {'대구': '경북', '대전': '충남', '부산': '울산', '인천': '경기'};

const _cities = <String, String>{
  '경기': '수원 성남 고양 용인 부천 안산 안양 남양주 화성 평택 의정부 시흥 파주 김포 광명 군포 하남 오산 이천 안성 의왕 양주 구리 포천 여주 동두천 과천',
  '강원': '춘천 원주 강릉 동해 태백 속초 삼척',
  '충북': '청주 충주 제천',
  '충남': '천안 공주 보령 아산 서산 논산 계룡 당진',
  '전북': '전주 군산 익산 정읍 남원 김제',
  '전남': '목포 여수 순천 나주 광양',
  '경북': '포항 경주 김천 안동 구미 영주 영천 상주 문경 경산',
  '경남': '창원 진주 통영 사천 김해 밀양 거제 양산',
  '제주': '서귀포',
};

String? _firstSido(String text) {
  String? best;
  var at = text.length + 1;
  for (final (sido, names) in _aliases) {
    for (final name in names) {
      final i = text.indexOf(name);
      if (i >= 0 && i < at) {
        at = i;
        best = sido;
      }
    }
  }
  return best;
}

List<String> _allSidos(String text) {
  final hits = <(int, String)>[];
  for (final (sido, _) in _aliases) {
    // 제목 속 짧은 이름은 낱말 첫머리일 때만 본다.
    final m = RegExp('(?<![가-힣])$sido').firstMatch(text);
    final full = _aliases.firstWhere((a) => a.$1 == sido).$2.where((n) => n.length > 2).map(text.indexOf).where((i) => i >= 0);
    if (m != null) {
      hits.add((m.start, sido));
    } else if (full.isNotEmpty) {
      hits.add((full.first, sido));
    }
  }
  hits.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final h in hits) h.$2];
}

List<String> _splitMerged(String text) {
  final innovation = RegExp(r'(?:광주\s*[·ㆍ・]?\s*전남|전남\s*[·ㆍ・]?\s*광주)\s*(?:공동)?\s*혁신').hasMatch(text);
  final rest = text.replaceAll(_merged, ' ');
  final gwangju = _gwangjuPlace.hasMatch(rest.replaceAll(RegExp(r'광주\s*연구개발특구'), ' '));
  final jeonnam = innovation || _jeonnamPlace.hasMatch(rest);
  if (gwangju && !jeonnam) return const ['광주'];
  if (jeonnam && !gwangju) return const ['전남'];
  return const ['광주', '전남'];
}

List<String> _fromTitle(String title) {
  if (_merged.hasMatch(title)) return _splitMerged(title);
  final group = _groupIn(title);
  if (group != null) return group;
  final found = _allSidos(title);
  if (found.isNotEmpty) {
    if (found.contains('경기') && found.contains('광주') && !title.contains('광주광역시')) {
      return [for (final s in found) if (s != '광주') s];
    }
    return found;
  }
  for (final entry in _cities.entries) {
    for (final city in entry.value.split(' ')) {
      if (RegExp('(?<![가-힣])$city').hasMatch(title)) return [entry.key];
    }
  }
  if (_jeonnamPlace.hasMatch(title)) return const ['전남'];
  return const [];
}

/// 목록 지역 문구와 제목·상세 주소로 시도 목록을 정한다. 전국이거나 알 수 없으면 빈 목록.
List<String> resolveLocalSidos(String region, {String title = '', String detail = ''}) {
  final r = compactText(region);
  final t = compactText(title);
  if (RegExp(r'[\[(]전국[\])]').hasMatch(t)) return const [];
  final multi = RegExp(r'\s외$').hasMatch(r);

  if (_merged.hasMatch(r)) {
    final byRegion = _splitMerged(r);
    if (byRegion.length == 1) return byRegion;
    final byTitle = _splitMerged(t);
    if (byTitle.length == 1 || detail.isEmpty) return byTitle;
    return _splitMerged(detail);
  }
  final group = _groupIn(r);
  if (group != null) return group;
  final base = _firstSido(r);
  if (base == null) {
    final byTitle = _fromTitle(t);
    if (byTitle.isNotEmpty || detail.isEmpty) return byTitle;
    return _fromDetail(detail);
  }
  if (!multi) return [base];
  final hinted = _groupIn(t);
  if (hinted != null && hinted.contains(base)) return hinted;
  final extra = <String>{base, ..._fromDetail(detail)};
  if (extra.length == 1) {
    extra.addAll(_fromTitle(t));
    if (base == '인천' && t.contains('부천')) extra.add('경기');
  }
  if (extra.length == 1) {
    final partner = _partners[base];
    if (partner == null) return const [];
    extra.add(partner);
  }
  return extra.toList();
}

List<String> _fromDetail(String detail) {
  if (detail.isEmpty) return const [];
  final out = <String>{};
  for (final m in RegExp(r'전남광주통합특별시|서울특별시|부산광역시|대구광역시|인천광역시|광주광역시|대전광역시|울산광역시|세종특별자치시|경기도|강원특별자치도|강원도|충청북도|충청남도|전북특별자치도|전라북도|전라남도|경상북도|경상남도|제주특별자치도').allMatches(detail)) {
    final name = m.group(0)!;
    if (name.startsWith('전남광주')) {
      out.addAll(_splitMerged(detail.substring(m.end, (m.end + 12).clamp(0, detail.length))));
    } else {
      out.add(_firstSido(name)!);
    }
  }
  return out.toList();
}

/// 주소 앞부분에서 시군구를 읽는다.
String? sigunguFromAddress(String address) {
  final tokens = compactText(address).split(' ');
  if (tokens.length < 2 || _firstSido(tokens[0]) == null && !_merged.hasMatch(tokens[0])) return null;
  return RegExp(r'^[가-힣]{1,5}[시군구]$').hasMatch(tokens[1]) ? tokens[1] : null;
}

/// 저장된 지역 중 앱이 아는 시도만 남긴다.
List<String> knownSidos(Iterable<String> values) => [
  for (final v in values)
    if (LocalCatalog.sidos.contains(v)) v,
];
