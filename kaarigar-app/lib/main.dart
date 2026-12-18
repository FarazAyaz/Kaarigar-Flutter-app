import 'dart:async';
import 'package:flutter/material.dart';
import 'app.dart';
import 'core/network/api_client.dart';
import 'core/storage/secure_storage_service.dart';
import 'core/theme/theme_provider.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/auth/providers/auth_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storage = SecureStorageService();
  final themeProvider = ThemeProvider(storage);
  final apiClient = ApiClient(storage: storage);
  final authRepository = AuthRepository(apiClient);
  final authProvider = AuthProvider(
    repository: authRepository,
    storage: storage,
  );
  apiClient.setUnauthorizedHandler(authProvider.handleUnauthorized);
  apiClient.setTokenGetter(() => authProvider.token);

  await themeProvider.loadSavedTheme();

  // Start restoring any saved JWT session immediately so page reloads
  // on Flutter Web do not delay or race with initial navigation.
  unawaited(authProvider.restoreSession());

  runApp(
    KaarigarApp(
      storage: storage,
      themeProvider: themeProvider,
      authProvider: authProvider,
      apiClient: apiClient,
    ),
  );
}
