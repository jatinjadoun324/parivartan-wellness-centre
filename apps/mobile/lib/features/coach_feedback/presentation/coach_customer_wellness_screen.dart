import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../auth/application/auth_controller.dart';
import '../../food_gallery/application/food_gallery_providers.dart';
import '../../food_gallery/domain/food_gallery_models.dart';

/// Assigned Coach view for one explicitly assigned customer (OD-04, OD-09).
///
/// - Shows wellness summaries (`v_daily_wellness_summary`) and validated private
///   food gallery entries (short-lived audited 120s signed URL on demand).
/// - Feedback is strictly **educational and supportive** (never diagnostic or
///   judgmental; zero calorie or weight-loss prescriptions).
class CoachCustomerWellnessScreen extends ConsumerStatefulWidget {
  const CoachCustomerWellnessScreen({
    super.key,
    required this.customerId,
    required this.customerName,
    this.branchId,
  });

  final String customerId;
  final String customerName;
  final String? branchId;

  @override
  ConsumerState<CoachCustomerWellnessScreen> createState() =>
      _CoachCustomerWellnessScreenState();
}

class _CoachCustomerWellnessScreenState
    extends ConsumerState<CoachCustomerWellnessScreen> {
  final _messageController = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendGeneralFeedback() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _sending) return;

    final auth = ref.read(authControllerProvider).valueOrNull;
    final profile = auth?.profile;
    final branchId = widget.branchId ?? profile?.homeBranchId;
    final repo = ref.read(foodGalleryRepositoryProvider);
    if (profile == null || branchId == null || repo == null) return;

    setState(() => _sending = true);
    try {
      await repo.sendCoachFeedback(
        organizationId: profile.organizationId,
        branchId: branchId,
        customerId: widget.customerId,
        coachId: profile.id,
        type: CoachFeedbackType.general,
        message: text,
      );
      _messageController.clear();
      ref.invalidate(coachCustomerFeedbackProvider(widget.customerId));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Supportive feedback sent.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to send feedback: $error')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _viewFoodPhoto(FoodGalleryEntry entry) async {
    final repo = ref.read(foodGalleryRepositoryProvider);
    if (repo == null) return;
    try {
      final view = await repo.createSignedViewUrl(entry.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${entry.mealType.label} (${entry.photoDate})'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    view.signedUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Text('Preview unavailable.'),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Audited private link expires in ${view.ttlSeconds}s.',
                style: const TextStyle(
                  fontSize: 12,
                  color: ParivartanColors.mutedText,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(isDeviceOnlineProvider);
    final wellnessAsync =
        ref.watch(coachCustomerWellnessProvider(widget.customerId));
    final photosAsync =
        ref.watch(coachCustomerFoodEntriesProvider(widget.customerId));
    final feedbackAsync =
        ref.watch(coachCustomerFeedbackProvider(widget.customerId));

    return Scaffold(
      appBar: AppBar(title: Text(widget.customerName)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!online)
              const Card(
                color: ParivartanColors.warmOrangeTint,
                child: ListTile(
                  leading: Icon(
                    Icons.wifi_off,
                    color: ParivartanColors.warmOrange,
                  ),
                  title: Text('Coach feedback requires an online connection'),
                  subtitle: Text(
                    'Active coach assignment checks and private meal links are verified live.',
                  ),
                ),
              )
            else ...[
              const Card(
                color: ParivartanColors.forestGreenTint,
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'Share supportive, educational guidance — avoid diagnostic claims or judgmental language.',
                    style: TextStyle(
                      color: ParivartanColors.forestGreen,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Recent Wellness',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 8),
              wellnessAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, _) => Text('Unable to load wellness: $error'),
                data: (rows) {
                  if (rows.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: Text('No wellness logs recorded yet.'),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final row in rows)
                        Card(
                          child: ListTile(
                            title: Text(row.logDate),
                            subtitle: Text(
                              'Water ${row.hydrationMl} ml • Activity ${row.activityMinutes} min • '
                              'Habits ${row.habitsCompletedCount}/${row.habitsTotalCount}',
                            ),
                            trailing: row.checkinStatus != null
                                ? Chip(label: Text(row.checkinStatus!))
                                : null,
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                'Validated Food Gallery',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 8),
              photosAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (error, _) => Text('Unable to load photos: $error'),
                data: (entries) {
                  final validated =
                      entries.where((e) => e.isValidated).toList();
                  if (validated.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: Text('No validated meal photos shared yet.'),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final entry in validated)
                        Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.lock_outline,
                              color: ParivartanColors.forestGreen,
                            ),
                            title: Text(
                              '${entry.mealType.label} • ${entry.photoDate}',
                            ),
                            subtitle: entry.caption != null
                                ? Text(entry.caption!)
                                : null,
                            trailing: IconButton(
                              tooltip: 'View private photo (audited)',
                              icon: const Icon(Icons.visibility_outlined),
                              onPressed: () => _viewFoodPhoto(entry),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                'Send Supportive Feedback',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _messageController,
                maxLines: 3,
                maxLength: 2000,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Encourage progress or share a gentle tip…',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _sending || _messageController.text.trim().isEmpty
                    ? null
                    : _sendGeneralFeedback,
                child: Text(_sending ? 'Sending…' : 'Send Feedback'),
              ),
              const SizedBox(height: 12),
              feedbackAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (error, _) => Text('Unable to load history: $error'),
                data: (items) => Column(
                  children: [
                    for (final item in items)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.chat_bubble_outline),
                          title: Text(item.message),
                          subtitle: Text(item.isUnread ? 'Unread' : 'Read'),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
