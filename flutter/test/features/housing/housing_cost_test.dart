import 'package:everything_about_youth/features/housing/domain/housing_cost.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('소득 대비 부담', () {
    test('월 소득이 없거나 0 이하면 견줄 수 없다', () {
      expect(incomeBurden(deposit: 50000000, monthlyRent: 250000, monthlyIncomeMan: null), isNull);
      expect(incomeBurden(deposit: 50000000, monthlyRent: 250000, monthlyIncomeMan: 0), isNull);
      expect(incomeBurden(deposit: 50000000, monthlyRent: 250000, monthlyIncomeMan: -10), isNull);
    });

    test('금액이 없거나 0 이하인 주택형은 비운다', () {
      expect(incomeBurden(monthlyIncomeMan: 300), isNull);
      expect(incomeBurden(deposit: 0, monthlyRent: 0, monthlyIncomeMan: 300), isNull);
      final saleOnly = incomeBurden(deposit: 300000000, monthlyIncomeMan: 300)!;
      expect(saleOnly.rentPercent, isNull);
      expect(saleOnly.label, '보증금 100개월치');
    });

    test('아주 작은 금액은 0 대신 미만으로 쓴다', () {
      expect(incomeBurden(deposit: 1000000, monthlyRent: 10000, monthlyIncomeMan: 300)!.label, '임대료 1% 미만 · 보증금 1개월치 미만');
    });

    test('월 임대료 비율과 보증금 개월 수를 반올림해 보여 준다', () {
      final burden = incomeBurden(deposit: 50000000, monthlyRent: 250000, monthlyIncomeMan: 300)!;
      expect(burden.rentPercent, 8);
      expect(burden.depositMonths, 17);
      expect(burden.label, '임대료 8% · 보증금 17개월치');
    });
  });
}
