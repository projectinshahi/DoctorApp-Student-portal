import 'package:dr_app/View_model/profile_model.dart';
import 'package:dr_app/models/selection_content_model.dart';
import 'package:dr_app/widget/learning_plan_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:dr_app/core/config/store_policy.dart';
import 'package:dr_app/core/utils/website.dart';
import 'package:dr_app/repository/refresh_api_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

ProfileModel _profile({bool? premium, bool? paid, String? accessType}) =>
    ProfileModel.fromJson({
      'id': 43,
      'email': 'student@example.test',
      'name': 'Shareef',
      'role': 'student',
      'status': 'verified',
      if (accessType != null)
        'selectedCourse': {'id': 22, 'title': 'DHA', 'accessType': accessType},
      if (premium != null || paid != null)
        'subscriptionInfo': {
          'isPremiumCourse': premium ?? false,
          'hasPaid': paid ?? false,
        },
    });

SelectionContentModel _content({required bool hasPaid, String? accessType}) =>
    SelectionContentModel.fromJson({
      'course': {'id': 22, 'title': 'DHA', 'accessType': accessType},
      'hasPaid': hasPaid,
      'chapters': const [],
    });

void main() {
  group('when the prompt is owed', () {
    test('a premium course with no plan', () {
      expect(
        learningPlanInactive(
          profile: _profile(premium: true, paid: false),
          content: _content(hasPaid: false, accessType: 'paid'),
        ),
        isTrue,
      );
    });

    test('a paid-up student is never told their plan is inactive', () {
      expect(
        learningPlanInactive(
          profile: _profile(premium: true, paid: true),
          content: _content(hasPaid: true, accessType: 'paid'),
        ),
        isFalse,
      );
    });

    test('a free course has nothing to buy', () {
      expect(
        learningPlanInactive(
          profile: _profile(premium: false, paid: false),
          content: _content(hasPaid: false, accessType: 'free'),
        ),
        isFalse,
      );
    });

    test('nothing loaded yet says nothing', () {
      // An unloaded profile looks exactly like an unpaid one, and accusing a
      // paying student is the worse mistake.
      expect(learningPlanInactive(), isFalse);
      expect(learningPlanInactive(profile: null, content: null), isFalse);
    });

    test('without a subscription block, the course tree decides', () {
      expect(
        learningPlanInactive(content: _content(hasPaid: false, accessType: 'paid')),
        isTrue,
      );
      expect(
        learningPlanInactive(content: _content(hasPaid: true, accessType: 'paid')),
        isFalse,
      );
      // No access type anywhere: not enough to accuse anyone.
      expect(learningPlanInactive(content: _content(hasPaid: false)), isFalse);
    });
  });

  group('the gate itself', () {
    Future<void> pump(WidgetTester tester) async {
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: ScreenUtilInit(
            designSize: const Size(440, 956),
            minTextAdapt: true,
            builder: (context, _) => MaterialApp(
              home: Scaffold(
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Standing in for home underneath.
                    TextButton(
                        onPressed: () => tapped = true,
                        child: const Text('a course')),
                    const LearningPlanGate(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('direct build: says what is wrong and where plans are bought',
        (tester) async {
      debugShowWebPurchaseOverride = true;
      addTearDown(() => debugShowWebPurchaseOverride = null);
      await pump(tester);

      expect(find.text('Your learning plan is not active'), findsOneWidget);
      expect(find.textContaining('bought on our website'), findsOneWidget);
      expect(find.text('Explore plans'), findsOneWidget);
    });

    testWidgets('its text sits inside a Material, so it renders as designed',
        (tester) async {
      // The gate sits beside the Scaffold rather than inside it. Without a
      // Material above it, every Text fell back to Flutter's debug styling —
      // monospace with yellow underlines, which is what the screen showed.
      await pump(tester);

      expect(
        find.ancestor(
          of: find.text('Your learning plan is not active'),
          matching: find.byType(Material),
        ),
        findsWidgets,
      );
    });

    testWidgets('direct build: Explore plans opens the website', (tester) async {
      debugShowWebPurchaseOverride = true;
      addTearDown(() => debugShowWebPurchaseOverride = null);
      final original = launchWebsite;
      Uri? opened;
      launchWebsite = (url) async {
        opened = url;
        return true;
      };
      addTearDown(() => launchWebsite = original);

      await pump(tester);
      await tester.tap(find.text('Explore plans'));
      await tester.pumpAndSettle();

      expect(opened.toString(), websiteUrl);
    });

    testWidgets('store build (the default): no plans, no website, a refresh',
        (tester) async {
      // Play Store / App Store: no call to buy outside the app.
      expect(kShowWebPurchase, isFalse,
          reason: 'a build without --dart-define must be store-safe');
      await pump(tester);

      expect(find.text('Your learning plan is not active'), findsOneWidget);
      expect(find.text('Explore plans'), findsNothing);
      expect(find.textContaining('website'), findsNothing);
      expect(find.textContaining('paid'), findsNothing);
      expect(find.textContaining('not included in your current plan'),
          findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);
    });

    testWidgets('has no way to close it', (tester) async {
      // The whole point: a student without a plan cannot dismiss this and
      // carry on using the app.
      await pump(tester);

      expect(find.byIcon(Icons.close_rounded), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
    });

    testWidgets('nothing behind it can be tapped', (tester) async {
      tapped = false;
      await pump(tester);

      await tester.tap(find.text('a course'), warnIfMissed: false);
      await tester.pump();

      expect(tapped, isFalse, reason: 'the barrier swallowed it');
      expect(find.byType(LearningPlanGate), findsOneWidget);
    });

    testWidgets('signing out is the only way past it', (tester) async {
      // Without this a student who signed into the wrong account is stuck.
      await pump(tester);
      expect(find.text('Sign out'), findsOneWidget);
    });
  });

  group('closing it', () {
    testWidgets('the close button lets the student reach the free content',
        (tester) async {
      // The free lessons and questions of a premium course are open to an
      // unsubscribed student. Without this they could not be got to.
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var closed = false;
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: ScreenUtilInit(
            designSize: const Size(440, 956),
            minTextAdapt: true,
            builder: (context, _) => MaterialApp(
              home: Scaffold(
                body: Stack(
                  fit: StackFit.expand,
                  children: [
                    const SizedBox.expand(),
                    LearningPlanGate(onClose: () => closed = true),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byIcon(Icons.close_rounded));
      expect(closed, isTrue);
    });
  });

  group('plan dialogs in a store build (the default)', () {
    Future<void> open(WidgetTester tester,
        Future<void> Function(BuildContext) show) async {
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: const Size(440, 956),
          builder: (context, _) => MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => show(context),
                child: const Text('tap'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('tap'));
      await tester.pumpAndSettle();
    }

    testWidgets('a locked item: not in the plan, and only OK', (tester) async {
      await open(tester,
          (c) => showPlanRequiredDialog(c, lessonTitle: 'Cardiology'));

      expect(find.text("Cardiology isn't included in your current plan."),
          findsOneWidget);
      expect(find.text('Explore plans'), findsNothing);
      expect(find.textContaining('website'), findsNothing);

      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('a plan ending: the days left, no Renew', (tester) async {
      await open(tester, (c) => showRenewPlanDialog(c, daysLeft: 3));

      expect(find.text('Your plan ends in 3 days'), findsOneWidget);
      expect(find.text('Explore plans'), findsNothing);
      expect(find.textContaining('Renew'), findsNothing);
      expect(find.textContaining('website'), findsNothing);
      expect(find.text('OK'), findsOneWidget);
    });
  });

  group('waiting for a payment to land', () {
    // The webhook that marks the student paid arrives a moment after they
    // come back, so a single look would put the lock straight back on.
    test('stops asking the moment the plan is active', () async {
      var calls = 0;
      var paid = false;

      final active = await pollUntilActive(
        refresh: () async {
          calls++;
          if (calls == 2) paid = true;
        },
        active: () => paid,
        gap: Duration.zero,
      );

      expect(active, isTrue);
      expect(calls, 2, reason: 'no asking on past the answer');
    });

    test('gives up rather than asking forever', () async {
      var calls = 0;

      final active = await pollUntilActive(
        refresh: () async => calls++,
        active: () => false,
        attempts: 3,
        gap: Duration.zero,
      );

      expect(active, isFalse);
      expect(calls, 3);
    });
  });

  test('the website is the one place plans are sold', () {
    expect(websiteUrl, 'https://drskmacademy.com/');
  });
}

/// Set by the stand-in home button, to prove the barrier blocked it.
bool tapped = false;
