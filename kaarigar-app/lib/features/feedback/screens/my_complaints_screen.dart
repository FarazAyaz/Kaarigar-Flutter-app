import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/localization/locale_provider.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/widgets.dart';
import '../providers/feedback_provider.dart';
import '../widgets/complaint_card.dart';

class MyComplaintsScreen extends StatefulWidget {
  const MyComplaintsScreen({super.key});

  @override
  State<MyComplaintsScreen> createState() => _MyComplaintsScreenState();
}

class _MyComplaintsScreenState extends State<MyComplaintsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FeedbackProvider>().loadMyComplaints();
    });
  }

  @override
  Widget build(BuildContext context) {
    final feedback = context.watch<FeedbackProvider>();
    final isUrdu = context.isUrduLocale;

    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(isUrdu ? 'میری شکایات' : 'My Complaints'),
      ),
      body: feedback.isLoadingMyComplaints && feedback.myComplaints.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(AppSpacing.screenPadding),
              children: [
                ShimmerLoader.workerCard(),
                const SizedBox(height: AppSpacing.sm),
                ShimmerLoader.workerCard(),
              ],
            )
          : feedback.myComplaintsError != null && feedback.myComplaints.isEmpty
              ? ErrorState(
                  isOffline: feedback.isOffline,
                  message: feedback.myComplaintsError!,
                  onRetry: feedback.loadMyComplaints,
                )
              : RefreshIndicator(
                  onRefresh: feedback.loadMyComplaints,
                  child: feedback.myComplaints.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(
                            AppSpacing.screenPadding,
                          ),
                          children: [
                            AppCard(
                              child: EmptyState(
                                icon: Icons.verified_outlined,
                                title: isUrdu
                                    ? 'کوئی شکایت درج نہیں ہے'
                                    : 'No complaints filed',
                                subtitle: isUrdu
                                    ? 'اگر سروس کے دوران کوئی مسئلہ پیش آئے تو آپ اپنی بکنگ یا کاریگر پروفائل سے شکایت درج کر سکتے ہیں۔'
                                    : 'If you ever experience an issue with a service, you can report it from your booking or worker profile.',
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.screenPadding,
                            AppSpacing.sm,
                            AppSpacing.screenPadding,
                            AppSpacing.xl,
                          ),
                          itemCount: feedback.myComplaints.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: AppSpacing.sm),
                          itemBuilder: (context, index) => ComplaintCard(
                            complaint: feedback.myComplaints[index],
                            isAdminView: false,
                          ),
                        ),
                ),
    );
  }
}
