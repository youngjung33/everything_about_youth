import 'dart:convert';
import 'dart:io';

import 'package:everything_about_youth/features/benefits/domain/applicant_profile.dart' as b;
import 'package:everything_about_youth/features/benefits/domain/eligibility/evaluate.dart';
import 'package:everything_about_youth/features/finance/domain/applicant_profile.dart' as f;
import 'package:everything_about_youth/features/finance/domain/eligibility/evaluate.dart';
import 'package:everything_about_youth/features/jobs/domain/applicant_profile.dart' as j;
import 'package:everything_about_youth/features/jobs/domain/eligibility/evaluate.dart';
import 'package:flutter_test/flutter_test.dart';

const _today = '2027-01-02';

void main() {
  final cases = jsonDecode(File('../contracts/eligibility/curated-cases.json').readAsStringSync()) as Map<String, dynamic>;

  String judge(String feature, Map<String, dynamic> c) {
    final p = c['profile'] as Map<String, dynamic>;
    final slug = c['slug'] as String?;
    final type = c['type'] as String;
    switch (feature) {
      case 'finance':
        return evaluateFinanceEligibility(
          productTypeId: type,
          curatedSlug: slug,
          regions: const [],
          today: _today,
          profile: f.ApplicantProfile(
            age: p['age'] as int?,
            isHomeless: p['isHomeless'] as bool?,
            isMarried: p['isMarried'] as bool?,
            isNewlywed: p['isNewlywed'] as bool?,
            householdSize: p['householdSize'] as int?,
            monthlyIncomeMan: p['monthlyIncomeMan'] as int?,
          ),
        ).verdict;
      case 'jobs':
        return evaluateJobsEligibility(hireTypeId: type, curatedSlug: slug, regions: const [], today: _today, profile: j.ApplicantProfile(age: p['age'] as int?)).verdict;
      default:
        return evaluateCuratedBenefit(slug!, b.ApplicantProfile(age: p['age'] as int?, isHomeless: p['isHomeless'] as bool?)).verdict;
    }
  }

  List<String> mismatches(bool Function(String) where) => [
    for (final feature in cases.keys)
      for (final c in (cases[feature] as List).cast<Map<String, dynamic>>())
        if (where(c['verdict'] as String) && judge(feature, c) != c['verdict']) jsonEncode(c),
  ];

  group('curated 항목별 자격 계약', () {
    test('없는 slug 는 건너뛰고 유형 규칙을 쓴다', () {
      final r = evaluateFinanceEligibility(productTypeId: 'jeonse_loan', curatedSlug: 'nope', regions: const [], today: _today, profile: const f.ApplicantProfile(age: 55));
      expect(r.verdict, 'ineligible');
      expect(evaluateCuratedBenefit('nope', const b.ApplicantProfile(age: 20)).verdict, 'check');
    });

    test('상한 초과·경계 사례가 계약과 같다', () {
      expect(mismatches((v) => v != 'eligible'), isEmpty);
    });

    test('신청 가능 사례가 계약과 같다', () {
      expect(mismatches((v) => v == 'eligible'), isEmpty);
    });
  });
}
