import 'package:flutter/material.dart';

import '../notifications/next_reminder.dart';

/// 관심 화면의 알림 스위치와 마감 N일 전 선택.
class ReminderSettingsCard extends StatelessWidget {
  const ReminderSettingsCard({
    super.key,
    required this.enabled,
    required this.leadDays,
    required this.subtitle,
    this.subtitleIsError = false,
    required this.onEnabledChanged,
    required this.onLeadDaysChanged,
  });

  final bool enabled; // 알림 켜짐
  final int leadDays; // 1 또는 3
  final String subtitle; // 안내 또는 권한 거절 문구
  final bool subtitleIsError; // 권한 거절 등
  final ValueChanged<bool> onEnabledChanged; // 스위치
  final ValueChanged<int> onLeadDaysChanged; // N일 전

  @override
  Widget build(BuildContext context) {
    final lead = normalizeReminderLeadDays(leadDays);
    return Card(
      child: Column(
        children: [
          SwitchListTile(
            title: const Text('접수·마감 알림'),
            subtitle: Text(
              subtitle,
              style: subtitleIsError ? TextStyle(color: Theme.of(context).colorScheme.error) : null,
            ),
            value: enabled,
            onChanged: onEnabledChanged,
          ),
          if (enabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                children: [
                  Text('마감', style: Theme.of(context).textTheme.bodyMedium),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SegmentedButton<int>(
                      segments: [
                        for (final days in reminderLeadDayChoices)
                          ButtonSegment(value: days, label: Text(days == 1 ? '하루 전' : '$days일 전')),
                      ],
                      selected: {lead},
                      onSelectionChanged: (value) {
                        if (value.isEmpty) return;
                        onLeadDaysChanged(value.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 관심 카드 아래 다음 알림 한 줄.
class NextReminderLine extends StatelessWidget {
  const NextReminderLine({super.key, required this.label});

  final String? label; // nextReminderLabel 결과

  @override
  Widget build(BuildContext context) {
    if (label == null || label!.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Text(
        label!,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}
