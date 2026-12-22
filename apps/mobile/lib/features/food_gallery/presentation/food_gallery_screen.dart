import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/parivartan_theme.dart';
import '../../wellness_tracker/domain/wellness_models.dart';
import '../application/food_gallery_providers.dart';
import '../domain/food_gallery_models.dart';

/// Private Food Gallery screen (OD-09, OD-15).
///
/// - **Online-only** (quota check, magic-byte validation, short-lived signed URLs).
/// - Max 5 photos/day, max 8 MB, JPEG/PNG/WebP only.
/// - 90-day retention + immediate customer deletion.
/// - Admins & Org Owner have NO access; never used for AI model training.
class FoodGalleryScreen extends ConsumerWidget {
  const FoodGalleryScreen({super.key});

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    FoodGalleryEntry entry,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Meal Photo?'),
        content: const Text(
          'This immediately removes the private image from storage. '
          'Existing coach messages remain as text.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final repo = ref.read(foodGalleryRepositoryProvider);
    if (repo == null) return;
    await repo.deleteFoodPhoto(entry.id);
    ref.invalidate(myFoodGalleryEntriesProvider);
  }

  Future<void> _openSignedPhoto(
    BuildContext context,
    WidgetRef ref,
    FoodGalleryEntry entry,
  ) async {
    final repo = ref.read(foodGalleryRepositoryProvider);
    if (repo == null) return;
    try {
      final view = await repo.createSignedViewUrl(entry.id);
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(entry.mealType.label),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                'Private link expires in ${view.ttlSeconds}s.',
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
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(isDeviceOnlineProvider);
    final entriesAsync = ref.watch(myFoodGalleryEntriesProvider);
    final feedbackAsync = ref.watch(myCoachFeedbackProvider);
    final today = formatLogDate(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: const Text('Private Food Gallery')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Card(
              color: ParivartanColors.forestGreenTint,
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Strict Privacy Protection',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: ParivartanColors.forestGreen,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Only you and your explicitly assigned coach can view these photos. '
                      'Branch Admins, Org Admins, and Org Owners have no access. '
                      'Photos auto-delete after $foodPhotoRetentionDays days and are never used for AI model training.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!online)
              const Card(
                color: ParivartanColors.warmOrangeTint,
                child: ListTile(
                  leading: Icon(
                    Icons.wifi_off,
                    color: ParivartanColors.warmOrange,
                  ),
                  title: Text('Online connection required'),
                  subtitle: Text(
                    'Food Gallery uploads and private image viewing are online-only to enforce security validation and daily limits.',
                  ),
                ),
              )
            else ...[
              entriesAsync.when(
                loading: () => const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                ),
                error: (error, _) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Unable to load gallery: $error'),
                  ),
                ),
                data: (entries) {
                  final usedToday = entries
                      .where(
                        (e) => e.photoDate == today && e.countsTowardDailyQuota,
                      )
                      .length;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Today: $usedToday / $maxFoodPhotosPerDay photos',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const Text(
                                    'JPEG, PNG, or WebP • Max 8 MB each',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: ParivartanColors.mutedText,
                                    ),
                                  ),
                                ],
                              ),
                              FilledButton.icon(
                                onPressed: usedToday >= maxFoodPhotosPerDay
                                    ? null
                                    : () {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Camera/picker adapter binds to image_picker + EXIF stripper on device builds.',
                                            ),
                                          ),
                                        );
                                      },
                                icon: const Icon(Icons.add_a_photo_outlined),
                                label: const Text('Add'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (entries.isEmpty)
                        const Card(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              'No meal photos uploaded yet. Share a photo anytime for supportive feedback from your coach.',
                            ),
                          ),
                        ),
                      for (final entry in entries)
                        Card(
                          child: ListTile(
                            leading: Icon(
                              entry.isValidated
                                  ? Icons.lock_outline
                                  : Icons.hourglass_top,
                              color: ParivartanColors.forestGreen,
                            ),
                            title: Text(
                              '${entry.mealType.label} • ${entry.photoDate}',
                            ),
                            subtitle: Text(
                              entry.caption?.isNotEmpty == true
                                  ? '${entry.caption}\n${entry.uploadStatus.label}'
                                  : entry.uploadStatus.label,
                            ),
                            isThreeLine: entry.caption?.isNotEmpty == true,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (entry.isValidated)
                                  IconButton(
                                    tooltip: 'View private photo',
                                    icon: const Icon(Icons.visibility_outlined),
                                    onPressed: () =>
                                        _openSignedPhoto(context, ref, entry),
                                  ),
                                IconButton(
                                  tooltip: 'Delete photo',
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: () =>
                                      _confirmDelete(context, ref, entry),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Text(
                'Coach Feedback',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 8),
              feedbackAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (error, _) => Text('Unable to load feedback: $error'),
                data: (items) {
                  if (items.isEmpty) {
                    return const Card(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: Text(
                          'Supportive feedback from your assigned coach will appear here.',
                        ),
                      ),
                    );
                  }
                  return Column(
                    children: [
                      for (final item in items)
                        Card(
                          child: ListTile(
                            leading: Icon(
                              item.isUnread
                                  ? Icons.mark_chat_unread_outlined
                                  : Icons.chat_bubble_outline,
                              color: item.isUnread
                                  ? ParivartanColors.warmOrange
                                  : ParivartanColors.forestGreen,
                            ),
                            title: Text(item.message),
                            subtitle: Text(
                              item.isUnread ? 'Tap to mark read' : 'Read',
                            ),
                            onTap: item.isUnread
                                ? () async {
                                    final repo =
                                        ref.read(foodGalleryRepositoryProvider);
                                    if (repo == null) return;
                                    await repo.markFeedbackRead(item.id);
                                    ref.invalidate(myCoachFeedbackProvider);
                                  }
                                : null,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
