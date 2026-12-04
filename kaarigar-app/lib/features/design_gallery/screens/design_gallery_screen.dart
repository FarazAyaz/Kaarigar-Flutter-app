import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/utils/feedback_helpers.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/widgets.dart';

/// Hidden review gallery showcasing every Kaarigar design system component
/// in both Light and Dark themes.
class DesignGalleryScreen extends StatefulWidget {
  const DesignGalleryScreen({super.key});

  @override
  State<DesignGalleryScreen> createState() => _DesignGalleryScreenState();
}

class _DesignGalleryScreenState extends State<DesignGalleryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  ServiceCategory _selectedCategory = ServiceCategory.electrician;
  int _interactiveRating = 4;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeProvider = context.watch<ThemeProvider>();
    final semantic = context.semanticColors;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kaarigar Design Gallery'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: InkWell(
              onTap: () => themeProvider.toggleTheme(),
              borderRadius: AppSpacing.borderRadiusPill,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs - 2,
                ),
                decoration: BoxDecoration(
                  color: semantic.surfaceElevated,
                  borderRadius: AppSpacing.borderRadiusPill,
                  border: Border.all(color: semantic.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isDark
                          ? Icons.light_mode_rounded
                          : Icons.dark_mode_rounded,
                      size: 16,
                      color: isDark ? AppColors.accent : AppColors.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      isDark ? 'Light' : 'Dark',
                      style: theme.textTheme.labelMedium,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          AppSpacing.sm,
          AppSpacing.screenPadding,
          AppSpacing.xxl,
        ),
        children: [
          _buildPaletteSection(context),
          const SizedBox(height: AppSpacing.lg),
          _buildTypographySection(context),
          const SizedBox(height: AppSpacing.lg),
          _buildButtonsSection(context),
          const SizedBox(height: AppSpacing.lg),
          _buildInputsSection(context),
          const SizedBox(height: AppSpacing.lg),
          _buildChipsAndBadgesSection(context),
          const SizedBox(height: AppSpacing.lg),
          _buildStatusPillsSection(context),
          const SizedBox(height: AppSpacing.lg),
          _buildWorkerCardsSection(context),
          const SizedBox(height: AppSpacing.lg),
          _buildShimmerSection(context),
          const SizedBox(height: AppSpacing.lg),
          _buildFeedbackSection(context),
          const SizedBox(height: AppSpacing.lg),
          _buildStatesSection(context),
        ],
      ),
    );
  }

  Widget _buildPaletteSection(BuildContext context) {
    final semantic = context.semanticColors;
    final swatches = [
      ('Primary', AppColors.primary, '#0F766E'),
      ('Accent', AppColors.accent, '#F59E0B'),
      ('Success', semantic.success, 'Verified'),
      ('Warning', semantic.warning, 'Pending'),
      ('Error', semantic.error, 'Declined'),
      ('Info', semantic.info, 'Accepted'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Color Palette',
          subtitle: 'Deep teal primary, warm amber accent, semantic tokens',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: swatches.map((item) {
              return SizedBox(
                width: 96,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: item.$2,
                        borderRadius: AppSpacing.borderRadiusSm,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.$1,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    Text(
                      item.$3,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildTypographySection(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Typography',
          subtitle: 'Plus Jakarta Sans (headings) + Inter (body)',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Display Medium · 28px', style: text.displayMedium),
              const SizedBox(height: AppSpacing.xs),
              Text('Headline Large · 24px', style: text.headlineLarge),
              const SizedBox(height: AppSpacing.xs),
              Text('Title Large · 16px SemiBold', style: text.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Body Large · 16px Inter — Clean, legible copy designed for quick scanning across Islamabad & Rawalpindi service bookings.',
                style: text.bodyLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Body Small · 12px Inter — Secondary metadata, timestamps, and location details.',
                style: text.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildButtonsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Buttons',
          subtitle: 'Primary, Secondary (Amber CTA), Outline, and Loading states',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            children: [
              AppButton(
                label: 'Primary Action',
                icon: Icons.calendar_today_rounded,
                onPressed: () => showAppSnackBar(
                  context,
                  message: 'Primary CTA tapped',
                  type: AppSnackBarType.success,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Warm Amber CTA',
                variant: AppButtonVariant.secondary,
                icon: Icons.star_rounded,
                onPressed: () => showAppSnackBar(
                  context,
                  message: 'Secondary amber action tapped',
                  type: AppSnackBarType.warning,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: 'Outline Secondary',
                variant: AppButtonVariant.outline,
                icon: Icons.shield_outlined,
                onPressed: () {},
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Loading',
                      isLoading: true,
                      onPressed: () {},
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  const Expanded(
                    child: AppButton(
                      label: 'Disabled',
                      onPressed: null,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInputsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Form Inputs',
          subtitle: 'Labels, prefix icons, password visibility toggle, validation',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                AppTextField(
                  label: 'Email Address',
                  hint: 'name@example.com',
                  controller: _emailController,
                  prefixIcon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  validator: AppValidators.email,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  label: 'Password',
                  hint: 'At least 8 characters with letters & numbers',
                  controller: _passwordController,
                  prefixIcon: Icons.lock_outline_rounded,
                  isPassword: true,
                  validator: AppValidators.password,
                ),
                const SizedBox(height: AppSpacing.md),
                const AppTextField(
                  label: 'Error State Specimen',
                  hint: '03001234567',
                  prefixIcon: Icons.phone_outlined,
                  errorText: 'Use a valid Pakistani mobile number',
                ),
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: 'Validate Inputs',
                  variant: AppButtonVariant.outline,
                  size: AppButtonSize.medium,
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      showAppSnackBar(
                        context,
                        message: 'All fields are valid!',
                        type: AppSnackBarType.success,
                      );
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChipsAndBadgesSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Categories, Trust & Ratings',
          subtitle: 'Selectable service chips, VerifiedBadge, RatingStars',
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.xs,
          runSpacing: AppSpacing.xs,
          children: ServiceCategory.values.map((category) {
            return CategoryChip(
              label: category.label,
              icon: category.icon,
              selected: _selectedCategory == category,
              onTap: () => setState(() => _selectedCategory = category),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VerifiedBadge(),
                  const SizedBox(width: AppSpacing.sm),
                  const VerifiedBadge(compact: true),
                  const Spacer(),
                  const RatingStars(rating: 4.8, reviewCount: 37),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Interactive Rating Picker ($_interactiveRating / 5)',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              RatingStars(
                rating: _interactiveRating.toDouble(),
                starSize: 28,
                showNumeric: false,
                onRatingChanged: (value) =>
                    setState(() => _interactiveRating = value),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatusPillsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Booking Status Pills',
          subtitle: 'Semantic colors across the full booking lifecycle',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: BookingStatus.values
                .map((status) => StatusPill(status: status))
                .toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildWorkerCardsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Worker Cards',
          subtitle: 'Verified badge displays strictly for approved workers',
          actionLabel: 'See all',
          onAction: () => showAppSnackBar(
            context,
            message: 'SectionHeader action tapped',
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        WorkerCard(
          name: 'Imran Malik',
          category: ServiceCategory.electrician,
          area: 'G-10, Islamabad',
          ratePkr: 1500,
          isVerified: true,
          rating: 4.9,
          reviewCount: 48,
          skills: const ['UPS Installation', 'House Wiring', 'Circuit Breakers'],
          onTap: () {},
          onBookTap: () => showAppSnackBar(
            context,
            message: 'Selected Imran Malik for booking preview',
            type: AppSnackBarType.success,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        WorkerCard(
          name: 'Salman Raza',
          category: ServiceCategory.plumber,
          area: 'Satellite Town, Rawalpindi',
          ratePkr: 1300,
          isVerified: false,
          rating: 0,
          reviewCount: 0,
          skills: const ['Pipe Leaks', 'Geyser Fitting'],
          onTap: () {},
          onBookTap: () {},
        ),
      ],
    );
  }

  Widget _buildShimmerSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Shimmer Loaders',
          subtitle: 'Theme-aware loading skeletons',
        ),
        const SizedBox(height: AppSpacing.sm),
        ShimmerLoader.workerCard(),
      ],
    );
  }

  Widget _buildFeedbackSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Bottom Sheet & SnackBars',
          subtitle: 'Consistent feedback overlays',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: Column(
            children: [
              AppButton(
                label: 'Open Sample Bottom Sheet',
                icon: Icons.layers_outlined,
                variant: AppButtonVariant.outline,
                size: AppButtonSize.medium,
                onPressed: () {
                  showAppBottomSheet<void>(
                    context,
                    title: 'Filter Workers',
                    subtitle: 'Islamabad & Rawalpindi service areas',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: AppConstants.serviceAreas
                              .map(
                                (area) => Chip(label: Text(area)),
                              )
                              .toList(),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        AppButton(
                          label: 'Apply Filters',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: [
                  OutlinedButton(
                    onPressed: () => showAppSnackBar(
                      context,
                      message: 'Booking confirmed with Imran Malik',
                      type: AppSnackBarType.success,
                    ),
                    child: const Text('Success'),
                  ),
                  OutlinedButton(
                    onPressed: () => showAppSnackBar(
                      context,
                      message: 'Verification is pending admin approval',
                      type: AppSnackBarType.warning,
                    ),
                    child: const Text('Warning'),
                  ),
                  OutlinedButton(
                    onPressed: () => showAppSnackBar(
                      context,
                      message: 'Could not connect to server',
                      type: AppSnackBarType.error,
                    ),
                    child: const Text('Error'),
                  ),
                  OutlinedButton(
                    onPressed: () => showAppSnackBar(
                      context,
                      message: 'Pull down to refresh listings',
                      type: AppSnackBarType.info,
                    ),
                    child: const Text('Info'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatesSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(
          title: 'Empty & Error States',
          subtitle: 'Graceful offline & zero-data handling',
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: EmptyState(
            icon: Icons.event_busy_outlined,
            title: 'No bookings yet',
            subtitle:
                'Browse verified electricians, plumbers, carpenters, and painters near you.',
            actionLabel: 'Browse Workers',
            onAction: () => showAppSnackBar(
              context,
              message: 'EmptyState CTA tapped',
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          child: ErrorState(
            isOffline: true,
            message:
                'Unable to reach the Kaarigar server. Check your connection and try again.',
            onRetry: () => showAppSnackBar(
              context,
              message: 'Retrying request...',
              type: AppSnackBarType.info,
            ),
          ),
        ),
      ],
    );
  }
}
