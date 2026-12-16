import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../constants/app_constants.dart';
import '../localization/locale_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'app_card.dart';
import 'rating_stars.dart';
import 'verified_badge.dart';

/// Commercial marketplace technician card with circular avatar, verified checkmark,
/// amber star rating, trade & area metadata, optional distance/availability/AI insight,
/// skill tags, PKR rate, and Deep Teal Book/Request CTA.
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
    this.distanceKm,
    this.experienceYears,
    this.isAvailable,
    this.aiInsight,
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
  final double? distanceKm;
  final int? experienceYears;
  final bool? isAvailable;
  final String? aiInsight;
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
    final isUrdu = context.isUrduLocale;

    Widget avatar = Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: isDark ? AppColors.primaryContainerDark : AppColors.avatarBg,
            shape: BoxShape.circle,
            border: Border.all(
              color: isVerified
                  ? colors.primary.withValues(alpha: 0.35)
                  : semantic.border,
              width: 2,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: avatarUrl != null && avatarUrl!.isNotEmpty
              ? Image.network(
                  avatarUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => _AvatarInitials(initials: _initials),
                )
              : _AvatarInitials(initials: _initials),
        ),
        if (isAvailable == true)
          Positioned(
            right: 1,
            bottom: 1,
            child: Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
                border: Border.all(color: semantic.surfaceElevated, width: 2),
              ),
            ),
          ),
      ],
    );

    if (heroTag != null) {
      avatar = Hero(tag: heroTag!, child: avatar);
    }

    final metaParts = <String>[
      category.localizedLabel(isUrdu),
      area,
      if (experienceYears != null && experienceYears! > 0)
        isUrdu ? '$experienceYears سال تجربہ' : '${experienceYears}y exp',
      if (distanceKm != null)
        isUrdu
            ? '${distanceKm!.toStringAsFixed(1)} کلومیٹر'
            : '${distanceKm!.toStringAsFixed(1)} km',
    ];

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              avatar,
              const SizedBox(width: 12),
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
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (isVerified) ...[
                          const SizedBox(width: 5),
                          const VerifiedBadge(compact: true),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      metaParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: semantic.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        RatingStars(
                          rating: rating,
                          reviewCount: reviewCount,
                          starSize: 14,
                        ),
                        if (completedJobs > 0)
                          Text(
                            isUrdu ? '$completedJobs کام' : '$completedJobs jobs',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: semantic.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (isAvailable == true)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: semantic.successSurface,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Text(
                        isUrdu ? 'دستیاب' : 'Available',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: semantic.success,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else if (isVerified)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: semantic.tealSurface,
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Text(
                        isUrdu ? 'تصدیق شدہ' : 'Verified',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.primary,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      'PKR ${_currency.format(ratePkr)}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    isUrdu ? 'ابتدائی نرخ' : 'starting',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: semantic.textMuted,
                      fontWeight: FontWeight.w500,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (aiInsight != null && aiInsight!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark ? AppColors.aiPinkDark : AppColors.aiPink,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 13,
                    color: isDark ? AppColors.aiPinkInkDark : AppColors.aiPinkInk,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      aiInsight!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color:
                            isDark ? AppColors.aiPinkInkDark : AppColors.aiPinkInk,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (skills.isNotEmpty || onBookTap != null) ...[
            const SizedBox(height: 10),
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
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: semantic.surfaceSubtle,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: semantic.border.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Text(
                            skill,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: semantic.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  )
                else
                  const Spacer(),
                if (onBookTap != null) ...[
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: onBookTap,
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.primary,
                      foregroundColor: colors.onPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 36),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(11),
                      ),
                    ),
                    child: Text(
                      isUrdu ? 'بک کریں' : 'Book Now',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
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
              color: isDark ? AppColors.primaryDarkMode : AppColors.avatarText,
              fontWeight: FontWeight.w800,
            ),
      ),
    );
  }
}
