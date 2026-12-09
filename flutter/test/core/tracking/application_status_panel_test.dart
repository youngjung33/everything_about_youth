import 'package:everything_about_youth/core/tracking/application_record.dart';
import 'package:everything_about_youth/core/tracking/application_status_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<List<(ApplicationStage?, String?)>> _pump(
  WidgetTester tester, {
  required bool saved,
  ApplicationRecord? record,
  String? suggested,
  List<String?>? dates,
}) async {
  final calls = <(ApplicationStage?, String?)>[];
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ApplicationStatusPanel(
          saved: saved,
          record: record,
          suggestedResultDate: suggested,
          today: DateTime(2026, 12, 9),
          onStageChanged: (stage, date) async => calls.add((stage, date)),
          onResultDateChanged: (date) async => dates?.add(date),
        ),
      ),
    ),
  );
  return calls;
}

void main() {
  group('신청 상태 카드', () {
    testWidgets('관심에 저장하지 않은 항목은 단계를 고를 수 없다', (tester) async {
      await _pump(tester, saved: false);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.textContaining('관심에 저장하면'), findsOneWidget);
    });

    testWidgets('이미 고른 단계를 다시 눌러도 바뀌지 않는다', (tester) async {
      final calls = await _pump(
        tester,
        saved: true,
        record: const ApplicationRecord(stage: ApplicationStage.selected, updatedOn: '2026-12-01'),
      );
      await tester.tap(find.widgetWithText(ChoiceChip, '선정'));
      await tester.pump();
      expect(calls, isEmpty);
    });

    testWidgets('발표일이 없으면 미정으로 보이고 지우기 버튼이 없다', (tester) async {
      await _pump(
        tester,
        saved: true,
        record: const ApplicationRecord(stage: ApplicationStage.applied, updatedOn: '2026-12-01'),
      );
      expect(find.text('결과 발표일 미정'), findsOneWidget);
      expect(find.text('지우기'), findsNothing);
      expect(find.text('날짜 정하기'), findsOneWidget);
    });

    testWidgets('신청 완료를 누르면 공고에 적힌 발표일을 함께 넘긴다', (tester) async {
      final calls = await _pump(tester, saved: true, suggested: '2026-12-24');
      expect(find.widgetWithText(ChoiceChip, '신청 전'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, '신청 완료'));
      await tester.pump();
      expect(calls, [(ApplicationStage.applied, '2026-12-24')]);
    });

    testWidgets('결과 단계로 바꿀 때는 발표일을 넘기지 않고, 신청 전으로 되돌릴 수 있다', (tester) async {
      final calls = await _pump(
        tester,
        saved: true,
        record: const ApplicationRecord(stage: ApplicationStage.applied, updatedOn: '2026-12-01', resultDate: '2026-12-20'),
      );
      expect(find.textContaining('결과 발표일 2026.12.20'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, '미선정'));
      await tester.tap(find.widgetWithText(ChoiceChip, '신청 전'));
      await tester.pump();
      expect(calls, [(ApplicationStage.rejected, null), (null, null)]);
    });

    testWidgets('발표일을 고르면 YYYY-MM-DD 로 넘긴다', (tester) async {
      final dates = <String?>[];
      await _pump(
        tester,
        saved: true,
        record: const ApplicationRecord(stage: ApplicationStage.applied, updatedOn: '2026-12-01', resultDate: '2026-12-20'),
        dates: dates,
      );
      await tester.tap(find.text('바꾸기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('지우기'));
      await tester.pump();
      expect(dates, ['2026-12-20', null]);
    });
  });
}
