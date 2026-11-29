import 'package:meta/meta.dart';

import '../../../core/copy/service_copy.dart';
import 'job_posting.dart';

/// 자격 판정 후 사용자에게 보여 줄 제목·행동·서류·면책 문구.
@immutable
class EligibilityNextSteps {
  const EligibilityNextSteps({
    required this.headline,
    required this.actions,
    required this.documentHints,
    required this.disclaimer,
  });

  final String headline;
  final List<String> actions;
  final List<String> documentHints;
  final String disclaimer;
}

EligibilityNextSteps eligibilityNextSteps({
  required PostingSummary posting,
  Eligibility? eligibility,
}) {
  final verdict = eligibility?.verdict ?? Verdict.check;
  final productType = posting.hireTypeId;

  final actions = <String>[
    '상세 화면 요약·판정·다음 행동을 먼저 확인하세요.',
    if (posting.url != null) '모집 요강·자격·제출 서류는 기관 공식 안내에서 검증하세요.',
    if (verdict == Verdict.eligible) '모집 기간 안에 공고 안내에 따라 지원하세요.',
    if (verdict == Verdict.check) '공고의 자격·우대 조건을 확인한 뒤 지원 여부를 결정하세요.',
    if (verdict == Verdict.ineligible) '조건이 맞지 않을 수 있습니다. 다른 채용 공고를 보거나 내 조건을 수정해 보세요.',
  ];

  final headline = switch (verdict) {
    Verdict.eligible => '지원을 준비해 보세요',
    Verdict.check => '조건을 꼼꼼히 확인하세요',
    Verdict.ineligible => '다른 공고를 찾아보세요',
  };

  return EligibilityNextSteps(
    headline: headline,
    actions: actions,
    documentHints: _documentHints(productType, verdict),
    disclaimer: ServiceCopy.jobsDetailVerificationFooter,
  );
}

List<String> _documentHints(String hireTypeId, Verdict verdict) {
  final common = <String>[
    '신분증',
    '이력서·경력기술서(해당 시)',
  ];
  final extra = switch (hireTypeId) {
    'public_official' => <String>['응시 자격·증명서(해당 시)'],
    'public_corp' => <String>['입사지원서·직무 기술서(해당 시)'],
    'youth' => <String>['나이·거주지 등 청년 자격 증빙(해당 시)'],
    'new_grad' => <String>['졸업·성적 증명(해당 시)'],
    'intern' => <String>['재학 증명·실습 가능 일정(해당 시)'],
    _ => <String>['공고에 적힌 제출 서류'],
  };

  if (verdict == Verdict.ineligible) {
    return ['자격 미충족 시 신청이 거절될 수 있습니다. 위 판정 사유와 안내 요건을 함께 확인하세요.', ...common.take(2)];
  }
  return [...common, ...extra];
}
