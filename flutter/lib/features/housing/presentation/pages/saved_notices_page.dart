import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/service_accent.dart';
import '../../../../core/notifications/next_reminder.dart';
import '../../../../core/notifications/reminder_sync_outcome.dart';
import '../../../../core/layout/app_scaffold.dart';
import '../../../../core/layout/app_top_bar.dart';
import '../../../../core/tracking/application_record.dart' show SavedStageGroup, groupSavedByStage, isoDateOf;
import '../../../../core/tracking/application_status_panel.dart';
import '../../../../core/widgets/reminder_settings_tile.dart';
import '../../../../core/widgets/state_views.dart';
import '../providers.dart';
import '../saved_notice_reminder_sync.dart';
import '../widgets/notice_card.dart';

const _accent = ServiceAccent.housing;

/// ??? ?? ??. ???? ? ??, ??? ??(??? ? ?? ??? ???).
class SavedNoticesPage extends ConsumerStatefulWidget {
  const SavedNoticesPage({super.key});

  @override
  ConsumerState<SavedNoticesPage> createState() => _SavedNoticesPageState();
}

/// ??? ????? ? ?? ??.
class _SavedNoticesPageState extends ConsumerState<SavedNoticesPage> {
  String? _reminderHint;

  Future<void> _syncReminders() async {
    final outcome = await syncSavedNoticeReminders(ref);
    if (!mounted) return;
    setState(() {
      _reminderHint = outcome == ReminderSyncOutcome.denied ? reminderPermissionDeniedMessage : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(savedNoticeListProvider);
    final reminderPrefs = ref.read(housingContainerProvider).reminderPrefs;
    final remindersOn = !kIsWeb && reminderPrefs.enabled;
    final leadDays = reminderPrefs.deadlineLeadDays;
    final today = isoDateOf(DateTime.now());

    return AppScaffold(
      appBar: AppTopBar(title: Text(_accent.savedAppBarTitle)),
      body: async.when(
        loading: () => LoadingView(message: _accent.savedLoadingMessage),
        error: (error, _) =>
            ErrorView(message: errorMessage(error), onRetry: () => ref.invalidate(savedNoticeListProvider)),
        data: (list) {
          final records = ref.watch(housingApplicationsProvider);
          final grouped = groupSavedByStage(list.items, idOf: (item) => item.id, records: records);
          final showHeaders = grouped.any((section) => section.group != SavedStageGroup.notApplied);
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(savedNoticesProvider);
              await ref.read(savedNoticeListProvider.future);
              await _syncReminders();
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (!kIsWeb)
                  ReminderSettingsCard(
                    enabled: remindersOn,
                    leadDays: leadDays,
                    subtitle: _reminderHint ?? _accent.savedReminderSubtitle,
                    subtitleIsError: _reminderHint != null,
                    onEnabledChanged: (value) async {
                      await reminderPrefs.setEnabled(value);
                      await _syncReminders();
                      if (mounted) setState(() {});
                    },
                    onLeadDaysChanged: (days) async {
                      await reminderPrefs.setDeadlineLeadDays(days);
                      await _syncReminders();
                      if (mounted) setState(() {});
                    },
                  ),
                if (list.items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 48),
                    child: EmptyView(message: _accent.savedEmptyMessage, hint: _accent.savedEmptyHint),
                  )
                else
                  for (final section in grouped)
                    Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (showHeaders) SavedStageHeader(group: section.group, count: section.items.length),
                            for (final notice in section.items)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    ApplicationStageTag(record: records[notice.id]),
                                    NoticeCard(notice: notice),
                                    if (!kIsWeb && remindersOn)
                                      NextReminderLine(
                                        label: nextReminderLabel(
                                          today: today,
                                          applicationStart: notice.applicationStart,
                                          applicationEnd: notice.applicationEnd,
                                          record: records[notice.id],
                                          deadlineLeadDays: leadDays,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}
