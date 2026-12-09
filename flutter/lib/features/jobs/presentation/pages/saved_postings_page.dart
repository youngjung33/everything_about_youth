import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/service_accent.dart';
import '../../../../core/notifications/reminder_sync_outcome.dart';
import '../../../../core/layout/app_scaffold.dart';
import '../../../../core/layout/app_top_bar.dart';
import '../../../../core/tracking/application_record.dart';
import '../../../../core/tracking/application_status_panel.dart';
import '../../../../core/widgets/state_views.dart';
import '../providers.dart';
import '../saved_posting_reminder_sync.dart';
import '../widgets/posting_card.dart';

const _accent = ServiceAccent.jobs;

/// 저장한 관심 공고. 비회원은 이 기기, 회원은 서버(로그인 때 기기 목록을 합친다).
class SavedPostingsPage extends ConsumerStatefulWidget {
  const SavedPostingsPage({super.key});

  @override
  ConsumerState<SavedPostingsPage> createState() => _SavedPostingsPageState();
}

/// 위젯의 편집·로딩 등 내부 상태.
class _SavedPostingsPageState extends ConsumerState<SavedPostingsPage> {
  String? _reminderHint;

  Future<void> _syncReminders() async {
    final outcome = await syncSavedPostingReminders(ref);
    if (!mounted) return;
    setState(() {
      _reminderHint = outcome == ReminderSyncOutcome.denied ? reminderPermissionDeniedMessage : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(savedPostingListProvider);
    final reminderPrefs = ref.read(jobsContainerProvider).reminderPrefs;
    final remindersOn = !kIsWeb && reminderPrefs.enabled;

    return AppScaffold(
      appBar: AppTopBar(title: Text(_accent.savedAppBarTitle)),
      body: async.when(
        loading: () => LoadingView(message: _accent.savedLoadingMessage),
        error: (error, _) =>
            ErrorView(message: errorMessage(error), onRetry: () => ref.invalidate(savedPostingListProvider)),
        data: (list) {
          final records = ref.watch(jobsApplicationsProvider);
          final grouped = groupSavedByStage(list.items, idOf: (item) => item.id, records: records);
          final showHeaders = grouped.any((section) => section.group != SavedStageGroup.notApplied);
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(savedPostingsProvider);
              await ref.read(savedPostingListProvider.future);
              await _syncReminders();
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (!kIsWeb)
                  Card(
                    child: SwitchListTile(
                      title: const Text('접수·마감 알림'),
                      subtitle: Text(
                        _reminderHint ?? _accent.savedReminderSubtitle,
                        style: _reminderHint == null
                            ? null
                            : TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                      value: remindersOn,
                      onChanged: (value) async {
                        await reminderPrefs.setEnabled(value);
                        await _syncReminders();
                      },
                    ),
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
                            for (final posting in section.items)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    ApplicationStageTag(record: records[posting.id]),
                                    PostingCard(posting: posting),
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
