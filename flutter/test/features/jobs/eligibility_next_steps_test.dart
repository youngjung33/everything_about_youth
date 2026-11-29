import 'package:everything_about_youth/features/jobs/domain/eligibility_next_steps.dart';
import 'package:everything_about_youth/features/jobs/domain/job_posting.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/jobs_fixtures.dart';

void main() {
  group('일자리 다음 행동', () {
    test('금융 문구(한도·금리·제도·임대차·청약)가 남아 있으면 실패', () {
      final steps = eligibilityNextSteps(
        posting: PostingSummary.fromJson(postingSummaryJson()),
        eligibility: const Eligibility(
          verdict: Verdict.ineligible,
          verdictLabel: '지원 불가',
          reasons: ['연령'],
          notes: [],
        ),
      );
      final text = [steps.headline, steps.disclaimer, ...steps.actions, ...steps.documentHints].join('\n');
      expect(text.contains('한도'), isFalse);
      expect(text.contains('금리'), isFalse);
      expect(text.contains('제도'), isFalse);
      expect(text.contains('임대차'), isFalse);
      expect(text.contains('청약'), isFalse);
      expect(steps.headline, '다른 공고를 찾아보세요');
    });

    test('공고 안내는 모집 요강과 제출 서류를 말한다', () {
      final steps = eligibilityNextSteps(posting: PostingSummary.fromJson(postingSummaryJson()));
      expect(steps.headline, '조건을 꼼꼼히 확인하세요');
      expect(steps.actions.any((a) => a.contains('모집 요강')), isTrue);
      expect(steps.disclaimer.contains('모집 요강'), isTrue);
      expect(steps.documentHints.any((h) => h.contains('입사지원서')), isTrue);
    });
  });
}
