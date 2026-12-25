/// Approved OD-10 policy constants.
const int routineDailyPointCap = 30;
const int pointExpiryMonths = 12;

/// Immutable ledger entry derived from `public.point_ledger`.
class PointLedgerEntry {
  const PointLedgerEntry({
    required this.id,
    required this.entryType,
    required this.pointsDelta,
    required this.reason,
    required this.createdAt,
    this.expiresAt,
  });

  factory PointLedgerEntry.fromJson(Map<String, dynamic> json) {
    return PointLedgerEntry(
      id: json['id'] as String,
      entryType: json['entry_type'] as String,
      pointsDelta: (json['points_delta'] as num).toInt(),
      reason: json['reason'] as String? ?? '',
      createdAt: DateTime.parse(json['created_at'] as String),
      expiresAt: json['expires_at'] == null
          ? null
          : DateTime.parse(json['expires_at'] as String),
    );
  }

  final String id;
  final String entryType;
  final int pointsDelta;
  final String reason;
  final DateTime createdAt;
  final DateTime? expiresAt;
}

/// Reward catalog entry from `public.rewards_catalog`.
class RewardCatalogItem {
  const RewardCatalogItem({
    required this.id,
    required this.rewardType,
    required this.title,
    required this.pointsCost,
    this.description,
    this.stockQuantity,
  });

  factory RewardCatalogItem.fromJson(Map<String, dynamic> json) {
    return RewardCatalogItem(
      id: json['id'] as String,
      rewardType: json['reward_type'] as String,
      title: json['title'] as String,
      pointsCost: (json['points_cost'] as num).toInt(),
      description: json['description'] as String?,
      stockQuantity: (json['stock_quantity'] as num?)?.toInt(),
    );
  }

  final String id;
  final String rewardType;
  final String title;
  final int pointsCost;
  final String? description;
  final int? stockQuantity;

  bool get isInStock => stockQuantity == null || stockQuantity! > 0;
}

/// Computes derived available balance from append-only ledger entries.
int calculateAvailablePoints(List<PointLedgerEntry> entries) {
  var total = 0;
  for (final entry in entries) {
    total += entry.pointsDelta;
  }
  return total;
}
