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
import '../saved_program_reminder_sync.dart';
import '../widgets/program_card.dart';

const _accent = ServiceAccent.benefits;

/// 저장한 관심 정책. 비회원은 이 기기, 회원은 서버(로그인 때 기기 목록을 합친다).
class SavedProgramsPage extends ConsumerStatefulWidget {
  const SavedProgramsPage({super.key});

  @override
  ConsumerState<SavedProgramsPage> createState() => _SavedProgramsPageState();
}

/// 위젯의 저장·로딩 등 화면 상태.
class _SavedProgramsPageState extends ConsumerState<SavedProgramsPage> {
  String? _reminderHint;

  Future<void> _syncReminders() async {
    final outcome = await syncSavedProgramReminders(ref);
    if (!mounted) return;
    setState(() {
      _reminderHint = outcome == ReminderSyncOutcome.denied ? reminderPermissionDeniedMessage : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(savedProgramListProvider);
    final reminderPrefs = ref.read(benefitsContainerProvider).reminderPrefs;
    final remindersOn = !kIsWeb && reminderPrefs.enabled;
    final leadDays = reminderPrefs.deadlineLeadDays;
    final today = isoDateOf(DateTime.now());

    return AppScaffold(
      appBar: AppTopBar(title: Text(_accent.savedAppBarTitle)),
      body: async.when(
        loading: () => LoadingView(message: _accent.savedLoadingMessage),
        error: (error, _) =>
            ErrorView(message: errorMessage(error), onRetry: () => ref.invalidate(savedProgramListProvider)),
        data: (list) {
          final records = ref.watch(benefitsApplicationsProvider);
          final grouped = groupSavedByStage(list.items, idOf: (item) => item.id, records: records);
          final showHeaders = grouped.any((section) => section.group != SavedStageGroup.notApplied);
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(savedProgramsProvider);
              await ref.read(savedProgramListProvider.future);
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
                            for (final program in section.items)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    ApplicationStageTag(record: records[program.id]),
                                    ProgramCard(program: program),
                                    if (!kIsWeb && remindersOn)
                                      NextReminderLine(
                                        label: nextReminderLabel(
                                          today: today,
                                          applicationStart: program.applicationStart,
                                          applicationEnd: program.applicationEnd,
                                          record: records[program.id],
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