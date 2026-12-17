import '../constants/app_constants.dart';

class AppRoutes {
  AppRoutes._();

  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String roleChoice = '/role-choice';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';

  static const String customerHome = '/customer';
  static const String customerWorkerDetail = '/customer/workers';
  static const String customerBookWorker = '/customer/book';
  static const String customerBookingTracker = '/customer/booking-tracker';
  static const String customerBookingConfirmed = '/customer/booking-confirmed';
  static const String customerComplaints = '/customer/complaints';
  static const String customerAiDiagnosis = '/customer/ai-diagnosis';
  static const String customerAssistant = '/customer/assistant';
  static const String guestBuddy = '/kaarigar-buddy';

  static const String bookingChat = '/chat';

  static const String workerHome = '/worker';
  static const String workerVoiceOnboarding = '/worker/voice-onboarding';
  static const String workerActiveJob = '/worker/active-job';
  static const String workerProfileSetup = '/worker/setup';
  static const String workerEditProfile = '/worker/edit-profile';
  static const String workerVerification = '/worker/verification';
  static const String workerJobDone = '/worker/job-done';
  static const String workerAssistant = '/worker/assistant';

  static const String adminHome = '/admin';
  static const String adminVerificationDetail = '/admin/verifications';

  /// Hidden route for reviewing all Design System components in Light & Dark modes.
  static const String designGallery = '/__design-gallery';
  static const String serverDiagnostics = '/server-diagnostics';

  static String homeForRole(UserRole role) {
    switch (role) {
      case UserRole.customer:
        return customerHome;
      case UserRole.worker:
        return workerHome;
      case UserRole.admin:
        return adminHome;
    }
  }
}
