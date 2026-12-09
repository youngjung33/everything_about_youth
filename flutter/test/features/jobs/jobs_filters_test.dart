import 'package:everything_about_youth/features/jobs/domain/job_posting.dart';
import 'package:everything_about_youth/features/jobs/domain/jobs_filters.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/jobs_fixtures.dart';

void main() {
  group('채용 조건 필터', () {
    test('조건 필터를 끄면 career·edu 쿼리는 비어 있다', () {
      final query = JobsFilters.initial.toQuery();
      expect(query['career'], isEmpty);
      expect(query['edu'], isEmpty);
      expect(JobsFilters.initial.activeCount, 0);
    });

    test('조건 칸이 없는 공고는 배지 문구도 없다', () {
      final posting = PostingSummary.fromJson(postingSummaryJson());
      expect(posting.careerLabel, isNull);
      expect(posting.payLabel, isNull);
      expect(posting.conditionLabels, isEmpty);
    });

    test('신입 가능은 신입·경력 무관 공고를, 학력 무관은 any 를 고른다', () {
      final filters = JobsFilters.initial.copyWith(newcomerOk: true, anyEducation: true);
      final query = filters.toQuery();
      expect(query['career'], ['newcomer', 'any']);
      expect(query['edu'], ['any']);
      expect(filters.activeCount, 2);
      expect(filters, isNot(JobsFilters.initial));
      expect(filters, JobsFilters.initial.copyWith(newcomerOk: true, anyEducation: true));
      expect(filters.copyWith(sort: 'latest').newcomerOk, isTrue);
    });

    test('fromJson 은 경력·학력·급여를 읽는다', () {
      final posting = PostingSummary.fromJson({
        ...postingSummaryJson(),
        'careerLevel': 'any',
        'careerLabel': '경력 무관',
        'educationLevel': 'high_school',
        'educationLabel': '고졸 이상',
        'payLabel': '월급 250만원',
      });
      expect(posting.careerLevel, 'any');
      expect(posting.educationLevel, 'high_school');
      expect(posting.conditionLabels, ['경력 무관', '고졸 이상']);
      expect(posting.payLabel, '월급 250만원');
    });
  });
}
