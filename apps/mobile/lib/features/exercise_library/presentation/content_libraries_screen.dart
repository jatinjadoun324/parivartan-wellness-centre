import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/supabase_provider.dart';

final publishedExercisesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return const [];
  final rows = await client
      .from('exercise_library_items')
      .select('id, title, category, difficulty, summary')
      .eq('status', 'published')
      .order('title', ascending: true);
  return (rows as List<dynamic>).cast<Map<String, dynamic>>();
});

final publishedRecipesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final client = ref.watch(supabaseClientProvider);
  if (client == null) return const [];
  final rows = await client
      .from('healthy_recipes')
      .select('id, title, summary, prep_time_minutes, cook_time_minutes')
      .eq('status', 'published')
      .order('title', ascending: true);
  return (rows as List<dynamic>).cast<Map<String, dynamic>>();
});

/// Curated Exercise & Yoga Library + Healthy Recipes (published items only).
class ContentLibrariesScreen extends ConsumerWidget {
  const ContentLibrariesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exAsync = ref.watch(publishedExercisesProvider);
    final recAsync = ref.watch(publishedRecipesProvider);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Library & Recipes'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Exercise & Yoga'),
              Tab(text: 'Healthy Recipes'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            exAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(child: Text('Error: $error')),
              data: (items) => items.isEmpty
                  ? const Center(child: Text('No published guides yet.'))
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final item in items)
                          Card(
                            child: ListTile(
                              title: Text(item['title'] as String? ?? ''),
                              subtitle: Text(
                                '${item['category'] ?? ''} • ${item['summary'] ?? ''}',
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
            recAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) => Center(child: Text('Error: $error')),
              data: (items) => items.isEmpty
                  ? const Center(child: Text('No published recipes yet.'))
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final item in items)
                          Card(
                            child: ListTile(
                              title: Text(item['title'] as String? ?? ''),
                              subtitle: Text(item['summary'] as String? ?? ''),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
