import 'package:meta/meta.dart';

/// 주택형 임대조건을 '내 조건'의 월 소득(세대 합계)과 견준 값.
@immutable
class IncomeBurden {
  const IncomeBurden({this.rentPercent, this.depositMonths});

  final int? rentPercent; // 월 임대료가 월 소득의 몇 % 인지 (반올림)
  final int? depositMonths; // 보증금·분양가가 월 소득 몇 달치인지 (반올림)

  bool get isEmpty => rentPercent == null && depositMonths == null;

  /// 표 한 칸 문구. 예: "임대료 12% · 보증금 30개월치"
  String get label => [
    if (rentPercent != null) rentPercent == 0 ? '임대료 1% 미만' : '임대료 $rentPercent%',
    if (depositMonths != null) depositMonths == 0 ? '보증금 1개월치 미만' : '보증금 $depositMonths개월치',
  ].join(' · ');
}

/// 월 소득이 없거나 0 이하면 견줄 수 없어 null. 금액이 없거나 0 이하인 쪽은 비운다.
IncomeBurden? incomeBurden({int? deposit, int? monthlyRent, int? monthlyIncomeMan}) {
  if (monthlyIncomeMan == null || monthlyIncomeMan <= 0) return null;
  final incomeWon = monthlyIncomeMan * 10000;
  final burden = IncomeBurden(
    rentPercent: monthlyRent != null && monthlyRent > 0 ? (monthlyRent * 100 / incomeWon).round() : null,
    depositMonths: deposit != null && deposit > 0 ? (deposit / incomeWon).round() : null,
  );
  return burden.isEmpty ? null : burden;
}
