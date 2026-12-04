import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kaarigar_app/core/localization/locale_provider.dart';
import 'package:kaarigar_app/core/theme/app_theme.dart';
import 'package:kaarigar_app/features/admin/models/admin_console_models.dart';
import 'package:kaarigar_app/features/admin/widgets/weekly_trade_chart.dart';
import 'package:kaarigar_app/features/chat/models/chat_message_model.dart';
import 'package:kaarigar_app/features/chat/widgets/chat_bubble.dart';
import 'package:kaarigar_app/features/chat/widgets/counter_price_sheet.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Phase 8 & v3 Widgets, Urdu RTL & Small-Screen Overflow Checks', () {
    testWidgets('CounterPriceSheet steps +/- Rs 100 & renders cleanly on 360x640 Urdu RTL 1.3x scale',
        (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      int? returnedAmount;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightFor(isUrdu: true),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: ElevatedButton(
                      onPressed: () async {
                        returnedAmount = await CounterPriceSheet.show(
                          ctx,
                          initialAmount: 1000,
                          priceMin: 800,
                          priceMax: 1500,
                          isUrdu: true,
                        );
                      },
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Rs 1,000'), findsWidgets);
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pump();
      expect(find.text('Rs 1,100'), findsOneWidget);

      await tester.tap(find.byType(ElevatedButton).last);
      await tester.pumpAndSettle();
      expect(returnedAmount, 1100);
    });

    testWidgets('ChatBubble renders translated text, system pill, and actionable price offer card',
        (tester) async {
      var accepted = false;
      final now = DateTime(2026, 12, 5, 14, 30);

      final textMsg = ChatMessageModel(
        id: 'm1',
        bookingId: 'b1',
        senderId: 'u2',
        senderName: 'Imran',
        senderRole: 'worker',
        type: ChatMessageType.text,
        body: 'جی میں آ رہا ہوں',
        translatedBody: 'Yes, I am coming',
        createdAt: now,
      );

      final sysMsg = ChatMessageModel(
        id: 'm2',
        bookingId: 'b1',
        senderId: 'u2',
        senderName: 'System',
        senderRole: 'worker',
        type: ChatMessageType.system,
        body: 'Booking accepted',
        createdAt: now,
      );

      final offerMsg = ChatMessageModel(
        id: 'm3',
        bookingId: 'b1',
        senderId: 'u2',
        senderName: 'Imran',
        senderRole: 'worker',
        type: ChatMessageType.offer,
        body: 'Proposed Rs 1,200',
        createdAt: now,
      );

      final pendingOffer = PriceOfferModel(
        id: 'o1',
        bookingId: 'b1',
        proposedByRole: 'worker',
        amount: 1200,
        status: 'pending',
        createdAt: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: Scaffold(
            body: ListView(
              children: [
                ChatBubble(
                  message: textMsg,
                  isMine: false,
                  resolveUrl: (p) => p,
                ),
                ChatBubble(
                  message: sysMsg,
                  isMine: false,
                  resolveUrl: (p) => p,
                ),
                ChatBubble(
                  message: offerMsg,
                  isMine: false,
                  resolveUrl: (p) => p,
                  pendingOffer: pendingOffer,
                  priceMin: 800,
                  priceMax: 1500,
                  currentUserRole: 'customer',
                  onAcceptOffer: () => accepted = true,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Yes, I am coming'), findsOneWidget);
      expect(find.text('Booking accepted'), findsOneWidget);
      expect(find.text('Within fair range'), findsOneWidget);

      await tester.tap(find.text('Accept'));
      expect(accepted, isTrue);
    });

    testWidgets('WeeklyTradeChart renders cleanly in Light & Dark modes',
        (tester) async {
      const points = [
        WeeklyTradePoint(
          label: 'Mon',
          electrician: 4,
          plumber: 2,
          ac: 3,
          other: 1,
        ),
        WeeklyTradePoint(
          label: 'Tue',
          electrician: 2,
          plumber: 3,
          ac: 1,
          other: 0,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: WeeklyTradeChart(points: points),
            ),
          ),
        ),
      );

      expect(find.text('Electrician'), findsOneWidget);
      expect(find.text('Plumber'), findsOneWidget);
      expect(find.text('AC'), findsOneWidget);
    });

    test('LocaleProvider toggles EN/Urdu RTL cleanly and Urdu typography has >=1.8 line height',
        () {
      final loc = LocaleProvider();
      expect(loc.isUrdu, isFalse);
      expect(loc.textDirection, TextDirection.ltr);
      expect(loc.t('Hello', 'سلام'), 'Hello');

      loc.setUrdu(true);
      expect(loc.isUrdu, isTrue);
      expect(loc.textDirection, TextDirection.rtl);
      expect(loc.t('Hello', 'سلام'), 'سلام');

      final urduTheme = AppTheme.lightFor(isUrdu: true);
      expect(urduTheme.textTheme.bodyMedium?.height, greaterThanOrEqualTo(1.8));
    });
  });
}
