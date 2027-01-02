import '../applicant_profile.dart';
import 'rules.dart';
import 'standards.dart';

/// 자격 판정 결과
class EligibilityResult {
  const EligibilityResult({required this.verdict, required this.reasons, required this.notes});

  final String verdict; // eligible | check | ineligible
  final List<String> reasons; // 판정 사유
  final List<String> notes; // 추가 안내
}

/// 일반 자격 판정이 다루지 않는 기준
const housingUnjudgedNote =
    '이번 판정에 넣지 않은 기준: 순위·배점, 거주지 우선공급, 특별공급의 소득·자산, 청약통장 가입기간·납입횟수. 공고문이 우선합니다.';

enum _GroupState { yes, no, unknown }

const _groupLabels = {
  ApplicantGroup.youth: '청년(만19~39세)',
  ApplicantGroup.newlywed: '신혼부부',
  ApplicantGroup.student: '대학생·취준생',
};

_GroupState _youthState(ApplicantProfile profile) {
  if (profile.age == null) return _GroupState.unknown;
  return profile.age! >= youthMin && profile.age! <= youthMax ? _GroupState.yes : _GroupState.no;
}

_GroupState _booleanState(bool? value) {
  if (value == null) return _GroupState.unknown;
  return value ? _GroupState.yes : _GroupState.no;
}

_GroupState _groupState(ApplicantGroup group, ApplicantProfile profile) {
  if (group == ApplicantGroup.youth) return _youthState(profile);
  if (group == ApplicantGroup.newlywed) return _booleanState(profile.isNewlywed);
  return _booleanState(profile.isStudent);
}

class _Outcome {
  _Outcome();
  final fails = <String>[];
  final unknowns = <String>[];
}

String _man(int won) => '${(won / 10000).round()}만원'.replaceAllMapped(
  RegExp(r'(\d)(?=(\d{3})+만원)'),
  (m) => '${m[1]},',
);

_Outcome _checkIncome(IncomeRule rule, ApplicantProfile profile, int medianYear) {
  final out = _Outcome();
  final baseLabel = incomeBaseLabel(rule.base);
  final size = profile.householdSize;
  final incomeMan = profile.monthlyIncomeMan;
  final income = incomeMan == null ? null : incomeMan * 10000;

  if (size != null && income != null) {
    final baseLimit = incomeLimitWon(rule.base, rule.percent, size, rule.smallHouseholdBonus, medianYear: medianYear);
    final dualLimit = rule.dualIncomePercent != null && profile.isNewlywed == true
        ? incomeLimitWon(rule.base, rule.dualIncomePercent!, size, rule.smallHouseholdBonus, medianYear: medianYear)
        : null;

    if (income <= baseLimit) return out;
    if (dualLimit != null && income <= dualLimit) {
      if (profile.isDualIncome == true) return out;
      if (profile.isDualIncome == null) {
        out.unknowns.add('맞벌이 여부 입력 필요 (맞벌이 신혼부부는 $size인 가구 월 ${formatWonAmount(dualLimit)} 이하)');
        return out;
      }
    }
    final limit = profile.isDualIncome == true && dualLimit != null ? dualLimit : baseLimit;
    out.fails.add('소득 기준 초과 ($baseLabel $size인 가구 월 ${formatWonAmount(limit)} 이하, 입력 ${formatWonAmount(income)})');
    return out;
  }

  final base = '기준: $baseLabel ${rule.percent}% 이하';
  if (size == null) out.unknowns.add('가구원수 입력 필요 ($base)');
  if (income == null) out.unknowns.add('월 소득 입력 필요 ($base)');
  return out;
}

_Outcome _checkAssets(AssetRule rule, ApplicantProfile profile) {
  final out = _Outcome();
  final total = profile.totalAssetMan == null ? null : profile.totalAssetMan! * 10000;
  final car = profile.carValueMan == null ? null : profile.carValueMan! * 10000;

  if (rule.totalWon != null) {
    if (total == null) {
      out.unknowns.add('총자산 입력 필요 (기준: ${_man(rule.totalWon!)} 이하)');
    } else if (total > rule.totalWon!) {
      out.fails.add('총자산 기준 초과 (기준 ${_man(rule.totalWon!)} 이하, 입력 ${_man(total)})');
    }
  }

  if (rule.carWon != null) {
    final need = rule.carWon == 0 ? '자동차 보유 불가' : '기준: ${_man(rule.carWon!)} 이하';
    if (car == null) {
      out.unknowns.add('자동차 가액 입력 필요 ($need, 없으면 0)');
    } else if (car > rule.carWon!) {
      out.fails.add(
        rule.carWon == 0 ? '자동차를 보유하면 신청할 수 없는 계층입니다' : '자동차 가액 기준 초과 (기준 ${_man(rule.carWon!)} 이하, 입력 ${_man(car)})',
      );
    }
  }
  return out;
}

_Outcome _checkMoney(MoneyRule rule, ApplicantProfile profile, int medianYear) {
  final income = rule.income == null ? _Outcome() : _checkIncome(rule.income!, profile, medianYear);
  final assets = rule.assets == null ? _Outcome() : _checkAssets(rule.assets!, profile);
  return _Outcome()
    ..fails.addAll([...income.fails, ...assets.fails])
    ..unknowns.addAll([...income.unknowns, ...assets.unknowns]);
}

_Outcome? _bestOutcome(List<_Outcome> outcomes) {
  if (outcomes.isEmpty) return null;
  final sorted = [...outcomes]..sort((a, b) {
    final fail = a.fails.length.compareTo(b.fails.length);
    return fail != 0 ? fail : a.unknowns.length.compareTo(b.unknowns.length);
  });
  return sorted.first;
}

String _noticeStatus({String? start, String? end, required String today, bool receptionClosed = false}) {
  if (receptionClosed) return 'closed';
  if (start != null && start.isNotEmpty && today.compareTo(start) < 0) return 'upcoming';
  if (end != null && end.isNotEmpty && today.compareTo(end) > 0) return 'closed';
  return 'open';
}

/// 공고와 신청자 조건으로 신청 가능 여부를 판정한다.
EligibilityResult evaluateHousingEligibility({
  required String supplyType,
  String? announcementDate,
  String? applicationStart,
  String? applicationEnd,
  bool receptionClosed = false,
  required ApplicantProfile profile,
  required String today,
}) {
  final rule = supplyRules[supplyType] ?? supplyRules['other']!;
  final notes = <String>[
    if (rule.alwaysCheck != null) rule.alwaysCheck!,
    housingUnjudgedNote,
  ];
  final medianYear = medianIncomeYear(announcementDate);
  final usesMedian = [rule.money, ...?rule.groupMoney?.values].any((money) => money?.income?.base == IncomeBase.median);
  if (usesMedian && medianYear != standardsYear) {
    notes.add('$medianYear년 기준 중위소득과 $standardsYear년 자산 기준표로 판정했습니다. 공고문의 기준이 우선합니다.');
  } else if (rule.money != null || rule.groupMoney != null) {
    notes.add('$standardsYear년 적용 소득·자산 기준표로 판정했습니다. 공고문의 기준이 우선합니다.');
  }
  final fails = <String>[];
  final unknowns = <String>[];

  if (_noticeStatus(start: applicationStart, end: applicationEnd, today: today, receptionClosed: receptionClosed) == 'closed') {
    return EligibilityResult(verdict: 'ineligible', reasons: const ['접수가 마감되었습니다.'], notes: notes);
  }

  if (supplyType == 'other') {
    return EligibilityResult(verdict: 'check', reasons: const ['공급유형을 알 수 없어 자격을 판정할 수 없습니다.'], notes: notes);
  }

  if (profile.isEmpty) {
    return EligibilityResult(verdict: 'check', reasons: const ["'내 조건'을 입력하면 신청 가능 여부를 판정합니다."], notes: notes);
  }

  if (rule.minAge != null || rule.maxAge != null) {
    final range = '만 ${rule.minAge ?? 0}세${rule.maxAge != null ? ' ~ ${rule.maxAge}세' : ' 이상'}';
    if (profile.age == null) {
      unknowns.add('나이 입력 필요 (대상: $range)');
    } else if ((rule.minAge != null && profile.age! < rule.minAge!) || (rule.maxAge != null && profile.age! > rule.maxAge!)) {
      fails.add('연령 기준 미충족 (대상: $range)');
    }
  }

  var matchedGroups = <ApplicantGroup>[];
  var groupsUnresolved = false;
  if (rule.anyOfGroups != null) {
    final states = [for (final group in rule.anyOfGroups!) (group: group, state: _groupState(group, profile))];
    matchedGroups = [for (final s in states) if (s.state == _GroupState.yes) s.group];
    final labels = [for (final g in rule.anyOfGroups!) _groupLabels[g]!];
    if (matchedGroups.isEmpty) {
      if (states.any((s) => s.state == _GroupState.unknown)) {
        groupsUnresolved = true;
        unknowns.add('대상 유형 확인 필요 (${labels.join(' / ')})');
      } else {
        fails.add('대상 유형 아님 (${labels.join(' / ')})');
      }
    }
  }

  if (rule.requiresHomeless) {
    if (profile.isHomeless == null) {
      unknowns.add('무주택 여부 입력 필요');
    } else if (!profile.isHomeless!) {
      fails.add('무주택 요건 미충족');
    }
  }

  if (rule.requiresUnmarried == true) {
    if (profile.isMarried == null) {
      unknowns.add('혼인 여부 입력 필요 (미혼 대상)');
    } else if (profile.isMarried!) {
      fails.add('미혼 대상 공급 (기혼은 신청 불가)');
    }
  }

  final moneyOutcomes = <_Outcome>[];
  if (rule.groupMoney != null) {
    final candidates = matchedGroups.isNotEmpty
        ? matchedGroups
        : groupsUnresolved
        ? (rule.anyOfGroups ?? const <ApplicantGroup>[])
        : const <ApplicantGroup>[];
    for (final group in candidates) {
      final groupRule = rule.groupMoney![group];
      if (groupRule != null) moneyOutcomes.add(_checkMoney(groupRule, profile, medianYear));
    }
  } else if (rule.money != null) {
    moneyOutcomes.add(_checkMoney(rule.money!, profile, medianYear));
  }
  final money = _bestOutcome(moneyOutcomes);
  if (money != null) {
    fails.addAll(money.fails);
    unknowns.addAll(money.unknowns);
  }

  if (rule.requiresSubscriptionAccount == true) {
    if (profile.hasSubscriptionAccount == null) {
      unknowns.add('청약통장 가입 여부 입력 필요');
    } else if (!profile.hasSubscriptionAccount!) {
      fails.add('청약통장(주택청약종합저축) 가입이 필요합니다');
    }
  }

  if (fails.isNotEmpty) return EligibilityResult(verdict: 'ineligible', reasons: fails, notes: notes);
  if (unknowns.isNotEmpty) return EligibilityResult(verdict: 'check', reasons: unknowns, notes: notes);
  return EligibilityResult(verdict: 'eligible', reasons: const ['입력하신 조건이 일반 자격 기준을 충족합니다.'], notes: notes);
}

/// 판정 코드의 한글 라벨
String housingVerdictLabel(String verdict) => switch (verdict) {
  'eligible' => '신청 가능',
  'ineligible' => '신청 불가',
  _ => '조건 확인 필요',
};
