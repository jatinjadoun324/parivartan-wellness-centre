import 'package:flutter/material.dart';

import '../../app/theme/parivartan_theme.dart';
import '../../core/errors/app_failure.dart';

/// Reusable loading state widget aligned with PARIVARTAN design rules.
class ParivartanLoadingView extends StatelessWidget {
  const ParivartanLoadingView({super.key, this.message = 'Loading…'});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(color: ParivartanColors.forestGreen),
          const SizedBox(height: 16),
          Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: ParivartanColors.mutedText,
                ),
          ),
        ],
      ),
    );
  }
}

/// Reusable error state view rendering sanitized [AppFailure] messages.
class ParivartanErrorView extends StatelessWidget {
  const ParivartanErrorView({
    super.key,
    required this.failure,
    this.onRetry,
  });

  final AppFailure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              size: 40,
              color: ParivartanColors.errorRed,
            ),
            const SizedBox(height: 12),
            Text(
              failure.message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: ParivartanColors.charcoal,
                  ),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              SizedBox(
                width: 160,
                child: ElevatedButton(
                  onPressed: onRetry,
                  child: const Text('Try Again'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Reusable branded info card used across modules.
class ParivartanInfoCard extends StatelessWidget {
  const ParivartanInfoCard({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.description,
    this.accentColor = ParivartanColors.forestGreen,
  });

  final String eyebrow;
  final String title;
  final String description;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: ParivartanColors.charcoal,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: ParivartanColors.mutedText,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
