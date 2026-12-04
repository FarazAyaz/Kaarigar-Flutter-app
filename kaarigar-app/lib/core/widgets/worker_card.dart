import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../constants/app_constants.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_card.dart';
import 'rating_stars.dart';
import 'verified_badge.dart';

/// M1 / M3-style marketplace worker card:
/// warm amber initials avatar, name + blue verified shield, trade + area,
/// star rating, right-aligned "Rs X starting", optional "Request" navy CTA.
class WorkerCard extends StatelessWidget {
  const WorkerCard({
    super.key,
    required this.name,
    required this.category,
    required this.area,
    required this.ratePkr,
    required this.isVerified,
    this.rating = 0,
    this.reviewCount = 0,
    this.completedJobs = 0,
    this.skills = const [],
    this.avatarUrl,
    this.heroTag,
    this.onTap,
    this.onBookTap,
  });

  final String name;
  final ServiceCategory category;
  final String area;
  final int ratePkr;
  final bool isVerified;
  final double rating;
  final int reviewCount;
  final int completedJobs;
  final List<String> skills;
  final String? avatarUrl;
  final Object? heroTag;
  final VoidCallback? onTap;
  final VoidCallback? onBookTap;

  static final NumberFormat _currency = NumberFormat('#,##0', 'en_US');

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'K';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = context.semanticColors;
    final isDark = theme.brightness == Brightness.dark;

    Widget avatar = Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: isDark ? AppColors.accentSoftDark : AppColors.avatarBg,
        shape: BoxShape.circle,
      ),
      clipBehavior: Clip.antiAlias,
      child: avatarUrl != null && avatarUrl!.isNotEmpty
          ? Image.network(
              avatarUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _AvatarInitials(initials: _initials),
            )
          : _AvatarInitials(initials: _initials),
    );

    if (heroTag != null) {
      avatar = Hero(tag: heroTag!, child: avatar);
    }

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              avatar,
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        if (isVerified) ...[
                          const SizedBox(width: 5),
                          const VerifiedBadge(compact: true),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${category.label} · $area',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: semantic.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    RatingStars(
                      rating: rating,
                      reviewCount: reviewCount,
                      starSize: 14,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (isVerified)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: semantic.lavenderSurface,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: colors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Verified',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Rs ${_currency.format(ratePkr)}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: semantic.textPrimary,
                    ),
                  ),
                  Text(
                    'starting',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: semantic.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (skills.isNotEmpty || onBookTap != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                if (skills.isNotEmpty)
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: skills.take(2).map((skill) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: semantic.lavenderSurface,
                            borderRadius: AppSpacing.borderRadiusSm,
                          ),
                          child: Text(
                            skill,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: semantic.textPrimary,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  )
                else
                  const Spacer(),
                if (onBookTap != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  FilledButton(
                    onPressed: onBookTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs + 2,
                      ),
                      minimumSize: const Size(0, 36),
                      shape: RoundedRectangleBorder(
                        borderRadius: AppSpacing.borderRadiusSm,
                      ),
                    ),
                    child: const Text('Request'),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AvatarInitials extends StatelessWidget {
  const _AvatarInitials({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Text(
        initials,
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: isDark ? AppColors.accent : AppColors.avatarText,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}
