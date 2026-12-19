/// 공공임대 자격 판정에 쓰는 기준표. 매년 바뀐다.
const standardsYear = 2026;

/// 표에 있는 최대 가구원수.
const maxHouseholdSize = 8;

/// 전년도 도시근로자 가구원수별 가구당 월평균소득 100% (원)
const urbanWorkerIncome100 = [
  3813363,
  5866270,
  8168429,
  8802202,
  9326985,
  9906263,
  10485541,
  11064819,
];

/// 기준 중위소득 100% (원)
const medianIncome100 = [
  2564238,
  4199292,
  5359036,
  6494738,
  7556719,
  8555952,
  9515150,
  10474348,
];

/// 총자산 기준 (원)
const totalAssetLimitWon = {
  'standard': 345000000,
  'youth': 251000000,
  'student': 108000000,
  'permanent': 245000000,
};

/// 자동차 가액 기준 (원)
const carLimitWon = 45420000;

/// 소득 기준 종류
enum IncomeBase { urbanWorker, median }

/// 소득 기준 한글 라벨
String incomeBaseLabel(IncomeBase base) =>
    base == IncomeBase.urbanWorker ? '도시근로자 월평균소득' : '기준 중위소득';

/// 가구원수를 표 범위(1~8)로 맞춘다.
int clampHouseholdSize(int size) => size.clamp(1, maxHouseholdSize);

/// 가구원수별 기준 소득 100% (원)
int baseIncomeWon(IncomeBase base, int size) {
  final table = base == IncomeBase.urbanWorker ? urbanWorkerIncome100 : medianIncome100;
  return table[clampHouseholdSize(size) - 1];
}

/// 1인 가구는 +20%p, 2인 가구는 +10%p 가산한다.
int smallHouseholdBonusPercent(int size) {
  final s = clampHouseholdSize(size);
  return s == 1 ? 20 : s == 2 ? 10 : 0;
}

/// 소득 상한(월, 원)
int incomeLimitWon(IncomeBase base, int percent, int size, bool smallHouseholdBonus) {
  final effective = percent + (smallHouseholdBonus ? smallHouseholdBonusPercent(size) : 0);
  return ((baseIncomeWon(base, size) * effective) / 100).round();
}

/// 1,234,567 → "1,234,567원"
String formatWonAmount(int value) {
  final digits = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
    buf.write(digits[i]);
  }
  return '${value < 0 ? '-' : ''}$buf원';
}
