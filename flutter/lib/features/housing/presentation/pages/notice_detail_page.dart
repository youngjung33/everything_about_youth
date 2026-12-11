import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/copy/service_copy.dart';
import '../../../../core/design/service_accent.dart';
import '../../../../core/format/format.dart';
import '../../../../core/widgets/collected_summary.dart';
import '../../../../core/launch.dart';
import '../../../../core/layout/app_scaffold.dart';
import '../../../../core/layout/app_top_bar.dart';
import '../../../../core/widgets/state_views.dart';
import '../providers.dart';
import '../../domain/housing_cost.dart';
import '../../domain/notice.dart';
import '../widgets/badges.dart';
import '../widgets/notice_card.dart';
import '../widgets/eligibility_next_steps_card.dart';
import '../widgets/notice_application_panel.dart';
import '../widgets/saved_notice_button.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/widgets/detail_primary_actions.dart';

const _accent = ServiceAccent.housing;

/// NoticeDetail 화면.
class NoticeDetailPage extends ConsumerWidget {
  const NoticeDetailPage({super.key, required this.id});

  final String id; // 항목 식별자

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(noticeDetailProvider(id));

    return AppScaffold(
      appBar: AppTopBar(
        title: const Text('공고 상세'),
        actions: [SavedNoticeButton(noticeId: id, compact: false)],
      ),
      bottomBar: async.maybeWhen(
        data: (detail) {
          final notice = detail.summary;
          final actions = <Widget>[
            if (notice.url != null)
              OutlinedButton.icon(
                onPressed: () => openExternal(context, notice.url!),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text(ServiceCopy.officialNoticeButtonLabel),
              ),
            if (detail.googleCalendarUrl != null)
              OutlinedButton.icon(
                onPressed: () => openExternal(context, detail.googleCalendarUrl!),
                icon: const Icon(Icons.event_outlined, size: 18),
                label: const Text('접수 마감일 캘린더에 넣기'),
              ),
          ];
          return actions.isEmpty ? null : DetailPrimaryActions(children: actions);
        },
        orElse: () => null,
      ),
      body: async.when(
        loading: () => const LoadingView(message: '공고 상세를 불러오는 중…'),
        error: (error, _) =>
            ErrorView(message: errorMessage(error), onRetry: () => ref.invalidate(noticeDetailProvider(id))),
        data: (detail) => _DetailBody(detail: detail),
      ),
    );
  }
}

/// 상세 본문(설명·판정·액션) 영역. 열릴 때 최근 본에 남긴다.
class _DetailBody extends ConsumerStatefulWidget {
  const _DetailBody({required this.detail});

  final NoticeDetail detail; // 상세 모델

  @override
  ConsumerState<_DetailBody> createState() => _DetailBodyState();
}

class _DetailBodyState extends ConsumerState<_DetailBody> {
  @override
  void initState() {
    super.initState();
    final notice = widget.detail.summary;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(housingRecentViewsProvider.notifier).touch(notice.id, notice.title);
    });
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final notice = detail.summary;
    final textTheme = Theme.of(context).textTheme;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(notice.title, style: textTheme.headlineSmall?.copyWith(fontWeight: AppFonts.bold)),
            const SizedBox(height: 10),
            NoticeBadges(notice: notice, largeEligibility: true),
            const SizedBox(height: 8),
            CollectedSummary(summary: notice.eligibilityText ?? detail.eligibilityText),
            if (notice.eligibility != null) ...[
              const SizedBox(height: 16),
              _EligibilityCard(eligibility: notice.eligibility!),
            ],
            const SizedBox(height: 16),
            EligibilityNextStepsSection(detail: detail),
            const SizedBox(height: 16),
            NoticeApplicationPanel(noticeId: notice.id, suggestedResultDate: detail.winnerAnnouncementDate),
            const SizedBox(height: 16),
            _Section(
              title: '공고 개요',
              child: Wrap(
                spacing: 16,
                runSpacing: 14,
                children: [
                  MetaItem(label: '공급기관', value: notice.organization, width: 200),
                  MetaItem(label: '지역', value: notice.regionLabel, width: 200),
                  MetaItem(
                    label: '접수기간',
                    value: formatPeriod(notice.applicationStart, notice.applicationEnd),
                    width: 200,
                  ),
                  MetaItem(label: _accent.announcementDateLabel, value: formatDate(notice.announcementDate), width: 200),
                  MetaItem(label: '당첨자 발표', value: formatDate(detail.winnerAnnouncementDate), width: 200),
                  MetaItem(label: '공급세대', value: formatHouseholds(notice.totalHouseholds), width: 200),
                  MetaItem(
                    label: '전용면적',
                    value: formatRange<double>(notice.minAreaM2, notice.maxAreaM2, formatArea),
                    width: 200,
                  ),
                  MetaItem(label: '보증금/분양가', value: formatFrom(notice.minDeposit), width: 200),
                  MetaItem(label: '월 임대료', value: formatFrom(notice.minMonthlyRent), width: 200),
                ],
              ),
            ),
            if (detail.complexes.isNotEmpty)
              _Section(
                title: '단지·세대유형',
                child: Column(children: [for (final complex in detail.complexes) _ComplexView(complex: complex)]),
              ),
            _Section(
              title: '출처',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final source in detail.sources) _SourceRow(source: source)],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              ServiceCopy.detailVerificationFooter,
              style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.outline),
            ),
            const SizedBox(height: 24),
            const SizedBox(height: 72),
          ],
        ),
      ),
    );
  }
}

/// 화면 섹션 제목·구분.
class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title; // 섹션 제목
  final Widget child; // 섹션 내용

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: AppFonts.bold)),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// 자격 판정 요약 카드.
class _EligibilityCard extends StatelessWidget {
  const _EligibilityCard({required this.eligibility});

  final Eligibility eligibility; // 자격 판정

  @override
  Widget build(BuildContext context) {
    final colors = verdictColors(eligibility.verdict);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.background.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '내 조건 판정: ${eligibility.verdictLabel}',
            style: TextStyle(fontWeight: AppFonts.bold, fontSize: 16, color: colors.foreground),
          ),
          for (final reason in eligibility.reasons) _Bullet(text: reason, color: colors.foreground),
          for (final note in eligibility.notes) _Bullet(text: note, color: colors.foreground),
        ],
      ),
    );
  }
}

/// 불릿 리스트 한 줄.
class _Bullet extends StatelessWidget {
  const _Bullet({required this.text, required this.color});

  final String text; // 표시 텍스트
  final Color color; // 글자·아이콘 색

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('• ', style: TextStyle(color: color)),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 14)),
          ),
        ],
      ),
    );
  }
}

/// 단지·주택형 상세 블록. '내 조건'에 월 소득이 있으면 소득 대비 부담 열을 붙인다.
class _ComplexView extends ConsumerWidget {
  const _ComplexView({required this.complex});

  final Complex complex; // 단지 정보

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final income = ref.watch(profileProvider.select((profile) => profile.monthlyIncomeMan));
    final burdens = [
      for (final unit in complex.units)
        incomeBurden(deposit: unit.deposit, monthlyRent: unit.monthlyRent, monthlyIncomeMan: income),
    ];
    final showBurden = burdens.any((burden) => burden != null);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(complex.name ?? '단지명 미상', style: const TextStyle(fontWeight: AppFonts.bold, fontSize: 15)),
              if (complex.housingTypeLabel.isNotEmpty) Pill(text: complex.housingTypeLabel),
              if (complex.households != null)
                Text(formatHouseholds(complex.households), style: TextStyle(fontSize: 13, color: scheme.outline)),
            ],
          ),
          if (complex.address != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(complex.address!, style: TextStyle(fontSize: 13, color: scheme.outline)),
            ),
          if (complex.units.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 36,
                  dataRowMinHeight: 36,
                  dataRowMaxHeight: 40,
                  columnSpacing: 24,
                  columns: [
                    const DataColumn(label: Text('유형')),
                    const DataColumn(label: Text('전용면적')),
                    const DataColumn(label: Text('세대수'), numeric: true),
                    const DataColumn(label: Text('보증금/분양가'), numeric: true),
                    const DataColumn(label: Text('월 임대료'), numeric: true),
                    if (showBurden) const DataColumn(label: Text('내 월 소득 대비')),
                  ],
                  rows: [
                    for (var i = 0; i < complex.units.length; i++)
                      DataRow(
                        cells: [
                          DataCell(Text(complex.units[i].name ?? '-')),
                          DataCell(Text(formatArea(complex.units[i].exclusiveAreaM2))),
                          DataCell(Text(formatHouseholds(complex.units[i].households))),
                          DataCell(Text(formatWon(complex.units[i].deposit))),
                          DataCell(Text(formatWon(complex.units[i].monthlyRent))),
                          if (showBurden) DataCell(Text(burdens[i]?.label ?? '-')),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          if (showBurden)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                "'내 조건'의 월 소득(세대 합계, 세전) ${formatWon(income! * 10000)} 기준입니다. 관리비와 대출 이자는 넣지 않았습니다.",
                style: TextStyle(fontSize: 12, color: scheme.outline),
              ),
            )
          else if (income == null && complex.units.any((unit) => unit.monthlyRent != null || unit.deposit != null))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                "'내 조건'에 월 소득을 넣으면 주택형마다 소득 대비 부담을 보여 드립니다.",
                style: TextStyle(fontSize: 12, color: scheme.outline),
              ),
            ),
        ],
      ),
    );
  }
}

/// 출처·원문 링크 한 줄.
class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.source});

  final NoticeSource source; // 출처 정보

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fetched = source.fetchedDate;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${source.sourceLabel}${fetched != null ? '  ·  수집 ${formatDate(fetched)}' : ''}',
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
            ),
          ),
          if (source.url != null)
            TextButton(onPressed: () => openExternal(context, source.url!), child: const Text(ServiceCopy.sourceLinkLabel)),
        ],
      ),
    );
  }
}
