import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../application/wellness_providers.dart';
import '../domain/wellness_models.dart';

/// Daily Wellness Tracker screen (OD-08, OD-15).
///
/// - All fields optional except date (`log_date`).
/// - Today + previous 7 calendar days editable; older entries read-only.
/// - Zero calorie-deficit, weight-loss targets, or body comparisons.
/// - Clear visible sync states (`pending`, `syncing`, `synced`, `failed`).
class WellnessTrackerScreen extends ConsumerStatefulWidget {
  const WellnessTrackerScreen({super.key});

  @override
  ConsumerState<WellnessTrackerScreen> createState() =>
      _WellnessTrackerScreenState();
}

class _WellnessTrackerScreenState extends ConsumerState<WellnessTrackerScreen> {
  final _hydrationController = TextEditingController();
  final _activityTypeController = TextEditingController(text: 'Walking');
  final _activityMinutesController = TextEditingController();
  final _stepsController = TextEditingController();
  final _sleepHoursController = TextEditingController();
  final _sleepMinutesController = TextEditingController();
  final _reflectionController = TextEditingController();
  final _habitController = TextEditingController();

  @override
  void dispose() {
    _hydrationController.dispose();
    _activityTypeController.dispose();
    _activityMinutesController.dispose();
    _stepsController.dispose();
    _sleepHoursController.dispose();
    _sleepMinutesController.dispose();
    _reflectionController.dispose();
    _habitController.dispose();
    super.dispose();
  }

  Future<void> _changeDate(int deltaDays) async {
    final current = ref.read(selectedWellnessDateProvider);
    final next = current.add(Duration(days: deltaDays));
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    if (next.isAfter(todayOnly)) return;
    ref.read(selectedWellnessDateProvider.notifier).state = next;
  }

  @override
  Widget build(BuildContext context) {
    final selectedDate = ref.watch(selectedWellnessDateProvider);
    final logDate = formatLogDate(selectedDate);
    final editable = isWellnessDateEditable(selectedDate, DateTime.now());
    final snapshotAsync = ref.watch(wellnessSyncControllerProvider);
    final controller = ref.read(wellnessSyncControllerProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Wellness'),
        actions: [
          IconButton(
            tooltip: 'Sync now',
            onPressed: () => controller.syncPending(),
            icon: const Icon(Icons.sync),
          ),
        ],
      ),
      body: SafeArea(
        child: snapshotAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text('Unable to load wellness tracker: $error'),
            ),
          ),
          data: (snapshot) {
            final log =
                snapshot.logs.where((l) => l.logDate == logDate).firstOrNull;
            final hydrationList = snapshot.hydration
                .where((e) => !e.isDeleted && e.logDate == logDate)
                .toList();
            final activityList = snapshot.activity
                .where((e) => !e.isDeleted && e.logDate == logDate)
                .toList();
            final habits = snapshot.habits.where((h) => !h.isArchived).toList();
            final summary = computeDailySummary(
              logDate: logDate,
              log: log,
              hydrationEntries: snapshot.hydration,
              activityEntries: snapshot.activity,
              habits: snapshot.habits,
              completions: snapshot.habitCompletions,
            );

            return RefreshIndicator(
              onRefresh: () async {
                await controller.syncPending();
                await controller.refreshFromServer();
              },
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _SyncStatusBanner(
                    queue: snapshot.queue,
                    onRetry: () => controller.syncPending(),
                    onDismiss: controller.dismissFailedItem,
                  ),
                  const SizedBox(height: 12),
                  _DateNavigatorCard(
                    logDate: logDate,
                    editable: editable,
                    onPrevious: () => _changeDate(-1),
                    onNext: () => _changeDate(1),
                  ),
                  const SizedBox(height: 12),
                  _SummaryCard(summary: summary),
                  const SizedBox(height: 16),
                  _SectionCard(
                    title: 'Hydration (ml)',
                    subtitle: 'Total today: ${summary.hydrationMl} ml',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (editable) ...[
                          Wrap(
                            spacing: 8,
                            children: [
                              ActionChip(
                                label: const Text('+250 ml'),
                                onPressed: () => controller.addHydration(
                                  logDate: logDate,
                                  amountMl: 250,
                                ),
                              ),
                              ActionChip(
                                label: const Text('+500 ml'),
                                onPressed: () => controller.addHydration(
                                  logDate: logDate,
                                  amountMl: 500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _hydrationController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Custom amount (ml)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: () {
                                  final ml = int.tryParse(
                                    _hydrationController.text.trim(),
                                  );
                                  if (ml == null || ml <= 0) return;
                                  _hydrationController.clear();
                                  controller.addHydration(
                                    logDate: logDate,
                                    amountMl: ml,
                                  );
                                },
                                child: const Text('Add'),
                              ),
                            ],
                          ),
                        ],
                        for (final entry in hydrationList)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.water_drop_outlined,
                              color: ParivartanColors.forestGreen,
                            ),
                            title: Text('${entry.amountMl} ml'),
                            trailing: editable
                                ? IconButton(
                                    tooltip: 'Remove entry',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () =>
                                        controller.removeHydration(entry),
                                  )
                                : null,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    title: 'Activity',
                    subtitle:
                        '${summary.activityMinutes} min${summary.totalSteps != null ? ' • ${summary.totalSteps} steps' : ''}',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (editable) ...[
                          TextField(
                            controller: _activityTypeController,
                            decoration: const InputDecoration(
                              labelText: 'Activity (e.g., Walking, Yoga)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _activityMinutesController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Minutes',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _stepsController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Steps (optional)',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () {
                              final mins = int.tryParse(
                                _activityMinutesController.text.trim(),
                              );
                              if (mins == null || mins <= 0) return;
                              final steps = int.tryParse(
                                _stepsController.text.trim(),
                              );
                              final type = _activityTypeController.text.trim();
                              _activityMinutesController.clear();
                              _stepsController.clear();
                              controller.addActivity(
                                logDate: logDate,
                                activityType: type.isEmpty ? 'Activity' : type,
                                durationMinutes: mins,
                                stepCount: steps,
                              );
                            },
                            child: const Text('Log Activity'),
                          ),
                        ],
                        for (final entry in activityList)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(
                              Icons.directions_walk,
                              color: ParivartanColors.forestGreen,
                            ),
                            title: Text(
                              '${entry.activityType} • ${entry.durationMinutes} min',
                            ),
                            subtitle: entry.stepCount != null
                                ? Text('${entry.stepCount} steps')
                                : null,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    title: 'Sleep & Daily Check-in',
                    subtitle: log?.sleepMinutes != null
                        ? '${log!.sleepMinutes! ~/ 60}h ${log.sleepMinutes! % 60}m recorded'
                        : 'Optional',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: WellnessCheckinStatus.values.map((status) {
                            final selected = log?.checkinStatus == status;
                            return ChoiceChip(
                              label: Text(status.label),
                              selected: selected,
                              onSelected: editable
                                  ? (_) => controller.upsertDailyLog(
                                        logDate: logDate,
                                        checkinStatus: status,
                                      )
                                  : null,
                            );
                          }).toList(),
                        ),
                        if (editable) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _sleepHoursController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Sleep hours',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _sleepMinutesController,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Minutes',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _reflectionController,
                            maxLines: 2,
                            maxLength: 2000,
                            decoration: const InputDecoration(
                              labelText: 'Personal reflection (optional)',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            onPressed: () {
                              final hours = int.tryParse(
                                    _sleepHoursController.text.trim(),
                                  ) ??
                                  0;
                              final mins = int.tryParse(
                                    _sleepMinutesController.text.trim(),
                                  ) ??
                                  0;
                              final totalSleep = (hours * 60) + mins;
                              final reflection =
                                  _reflectionController.text.trim();
                              controller.upsertDailyLog(
                                logDate: logDate,
                                sleepMinutes: totalSleep > 0
                                    ? totalSleep.clamp(0, 1440)
                                    : null,
                                personalReflection:
                                    reflection.isNotEmpty ? reflection : null,
                              );
                            },
                            child: const Text('Save Check-in & Sleep'),
                          ),
                        ] else if (log?.personalReflection != null) ...[
                          const SizedBox(height: 8),
                          Text(log!.personalReflection!),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SectionCard(
                    title: 'Daily Habits',
                    subtitle:
                        '${summary.habitsCompletedCount}/${summary.habitsTotalCount} completed',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (editable)
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _habitController,
                                  decoration: const InputDecoration(
                                    labelText: 'New habit',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () {
                                  final title = _habitController.text.trim();
                                  if (title.isEmpty) return;
                                  _habitController.clear();
                                  controller.addHabit(title);
                                },
                                child: const Text('Add'),
                              ),
                            ],
                          ),
                        for (final habit in habits)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            value: snapshot.habitCompletions.any(
                              (c) =>
                                  c.habitId == habit.id &&
                                  c.logDate == logDate &&
                                  c.isCompleted,
                            ),
                            title: Text(habit.title),
                            onChanged: editable
                                ? (checked) => controller.toggleHabitCompletion(
                                      habit: habit,
                                      logDate: logDate,
                                      isCompleted: checked ?? false,
                                    )
                                : null,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SyncStatusBanner extends StatelessWidget {
  const _SyncStatusBanner({
    required this.queue,
    required this.onRetry,
    required this.onDismiss,
  });

  final List<OfflineQueueItem> queue;
  final VoidCallback onRetry;
  final ValueChanged<String> onDismiss;

  @override
  Widget build(BuildContext context) {
    final pending = queue.where((q) => q.syncState == SyncState.pending).length;
    final syncing = queue.where((q) => q.syncState == SyncState.syncing).length;
    final failed = queue.where((q) => q.syncState == SyncState.failed).toList();

    if (pending == 0 && syncing == 0 && failed.isEmpty) {
      return const _StatusPill(
        icon: Icons.cloud_done_outlined,
        label: 'All wellness entries synced',
        background: ParivartanColors.forestGreenTint,
        foreground: ParivartanColors.forestGreen,
      );
    }

    if (failed.isNotEmpty) {
      final expired = failed.where((q) => q.isWindowExpired).toList();
      return Card(
        color: ParivartanColors.warmOrangeTint,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.sync_problem,
                    color: ParivartanColors.errorRed,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      expired.isNotEmpty
                          ? '${expired.length} entry(s) older than 7 days cannot be saved.'
                          : '${failed.length} entry(s) waiting to retry sync.',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: onRetry,
                    child: const Text('Retry'),
                  ),
                ],
              ),
              for (final item in expired)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => onDismiss(item.localId),
                    child: const Text('Dismiss expired entry'),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    if (syncing > 0) {
      return const _StatusPill(
        icon: Icons.sync,
        label: 'Syncing wellness entries…',
        background: ParivartanColors.warmOrangeTint,
        foreground: ParivartanColors.warmOrange,
      );
    }

    return _StatusPill(
      icon: Icons.schedule,
      label: '$pending pending sync — saved securely on device',
      background: ParivartanColors.warmOrangeTint,
      foreground: ParivartanColors.warmOrange,
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: foreground),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateNavigatorCard extends StatelessWidget {
  const _DateNavigatorCard({
    required this.logDate,
    required this.editable,
    required this.onPrevious,
    required this.onNext,
  });

  final String logDate;
  final bool editable;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            IconButton(
              onPressed: onPrevious,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    logDate,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  Text(
                    editable
                        ? 'Editable (7-day window)'
                        : 'Read-only (older than 7 days)',
                    style: TextStyle(
                      fontSize: 12,
                      color: editable
                          ? ParivartanColors.forestGreen
                          : ParivartanColors.mutedText,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});

  final DailyWellnessSummary summary;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: ParivartanColors.forestGreenTint,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _Metric(label: 'Water', value: '${summary.hydrationMl} ml'),
            _Metric(label: 'Activity', value: '${summary.activityMinutes} m'),
            _Metric(
              label: 'Habits',
              value:
                  '${summary.habitsCompletedCount}/${summary.habitsTotalCount}',
            ),
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: ParivartanColors.forestGreen,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: ParivartanColors.mutedText,
          ),
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12,
                color: ParivartanColors.mutedText,
              ),
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}
