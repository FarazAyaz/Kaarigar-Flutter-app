import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../localization/locale_provider.dart';
import '../router/app_routes.dart';

/// Consistent, safe back arrow button for nested AppBars.
/// Pops the current route when possible, or falls back cleanly to the user's
/// role home (or Login) so the app never crashes on an empty navigation stack.
class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    this.fallbackRoute,
    this.onPressed,
    this.color,
  });

  final String? fallbackRoute;
  final VoidCallback? onPressed;
  final Color? color;

  void _handleBack(BuildContext context) {
    if (onPressed != null) {
      onPressed!();
      return;
    }
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
      return;
    }
    final target = fallbackRoute ?? _resolveFallbackRoute(context);
    nav.pushNamedAndRemoveUntil(target, (_) => false);
  }

  String _resolveFallbackRoute(BuildContext context) {
    try {
      final auth = context.read<AuthProvider?>();
      if (auth != null && auth.isAuthenticated && auth.role != null) {
        return AppRoutes.homeForRole(auth.role!);
      }
    } catch (_) {}
    return AppRoutes.customerHome;
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: context.tr('Back', 'واپس'),
      icon: Icon(Icons.arrow_back_rounded, color: color),
      onPressed: () => _handleBack(context),
    );
  }
}
