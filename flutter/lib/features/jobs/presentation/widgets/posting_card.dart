import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/copy/service_copy.dart';
import '../../../../core/widgets/collected_summary.dart';
import '../../../../core/format/format.dart';
import '../../domain/job_posting.dart';
import '../jobs_routes.dart';
import 'badges.dart';
import 'saved_posting_button.dart';
import '../../../../core/theme/app_fonts.dart';

/// 카드에 보조로 붙는 메타 한 줄(지역·기간 등).
class MetaItem extends StatelessWidget {
  const MetaItem({super.key, required this.label, required this.value, this.width = 150});

  final String label; // 화면에 보이는 한글 라벨
  final String value; // 코드 값
  final double width; // 가로 너비

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      width: width,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: colors.outline)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 14)),
        ],
      ),
    );
  }
}

/// 카드 상단 상태·판정 배지 묶음.
class PostingBadges extends StatelessWidget {
  const PostingBadges({super.key, required this.posting, this.largeEligibility = false});

  final PostingSummary posting; // 채용 공고 요약
  final bool largeEligibility; // 자격 배지 크게

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final showDday = posting.dday != null && posting.status != PostingStatus.closed;
    final conditions = posting.conditionLabels;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        StatusBadge(status: posting.status, label: posting.statusLabel),
        if (showDday)
          Text(
            posting.dday!,
            style: TextStyle(fontSize: 13, fontWeight: AppFonts.bold, color: colors.primary),
          ),
        Pill(text: posting.categoryLabel, background: colors.primaryContainer, foreground: colors.onPrimaryContainer),
        for (final condition in conditions)
          Pill(text: condition, background: colors.secondaryContainer, foreground: colors.onSecondaryContainer),
        for (final tag in posting.tags.where((t) => !conditions.contains(t)).take(3)) Pill(text: tag),
        EligibilityBadge(eligibility: posting.eligibility, large: largeEligibility),
      ],
    );
  }
}

/// 목록·상세에서 쓰는 Posting 카드 위젯.
class PostingCard extends StatelessWidget {
  const PostingCard({super.key, required this.posting, this.onTap});

  final PostingSummary posting; // 채용 공고 요약
  final VoidCallback? onTap; // 탭 시 콜백

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap ?? () => context.push(JobsRoutes.posting(posting.id)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                posting.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: AppFonts.bold),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: PostingBadges(posting: posting)),
                  SavedPostingButton(postingId: posting.id),
                ],
              ),
              const SizedBox(height: 8),
              CollectedSummary(
                summary: posting.summary,
                maxLines: 2,
                missingText: ServiceCopy.missingSummaryCard,
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 10,
                children: [
                  MetaItem(label: '주관', value: posting.organization, width: 170),
                  MetaItem(label: '지역', value: posting.regionLabel, width: 170),
                  MetaItem(
                    label: '신청기간',
                    value: formatPeriod(posting.applicationStart, posting.applicationEnd),
                    width: 170,
                  ),
                  if (posting.payLabel case final pay?) MetaItem(label: '급여', value: pay, width: 170),
                  MetaItem(label: '출처', value: posting.sourceLabels.join(', '), width: 170),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
