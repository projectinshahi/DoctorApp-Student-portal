import 'package:dr_app/core/utils/device_integrity.dart';
import 'package:dr_app/widget/integrity_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';

Future<bool> _yes() async => true;
Future<bool> _no() async => false;
Future<bool> _throws() async => throw Exception('plugin missing');

void main() {
  group('DeviceIntegrity.decide', () {
    test('real, not rooted device is allowed', () async {
      expect(await DeviceIntegrity.decide(isRealDevice: _yes, isJailBroken: _no),
          IntegrityVerdict.ok);
    });

    test('emulator is allowed', () async {
      expect(await DeviceIntegrity.decide(isRealDevice: _no, isJailBroken: _no),
          IntegrityVerdict.ok);
    });

    test('emulator that looks rooted is still allowed', () async {
      expect(await DeviceIntegrity.decide(isRealDevice: _no, isJailBroken: _yes),
          IntegrityVerdict.ok);
    });

    test('rooted real device is blocked', () async {
      expect(await DeviceIntegrity.decide(isRealDevice: _yes, isJailBroken: _yes),
          IntegrityVerdict.compromised);
    });

    test('detection error fails open', () async {
      expect(await DeviceIntegrity.decide(isRealDevice: _throws, isJailBroken: _yes),
          IntegrityVerdict.ok);
      expect(await DeviceIntegrity.decide(isRealDevice: _yes, isJailBroken: _throws),
          IntegrityVerdict.ok);
    });
  });

  group('IntegrityGate', () {
    Widget host(Future<IntegrityVerdict> Function() check) => ScreenUtilInit(
          designSize: const Size(390, 844),
          builder: (_, _) => MaterialApp(
            home: IntegrityGate(check: check, child: const Text('APP')),
          ),
        );

    testWidgets('ok shows the app', (tester) async {
      await tester.pumpWidget(host(() async => IntegrityVerdict.ok));
      await tester.pumpAndSettle();
      expect(find.text('APP'), findsOneWidget);
    });

    testWidgets('a failed check lets the student in', (tester) async {
      await tester.pumpWidget(host(() async => throw Exception('boom')));
      await tester.pumpAndSettle();
      expect(find.text('APP'), findsOneWidget);
    });

    testWidgets('compromised blocks, and Try again re-runs the check', (tester) async {
      var calls = 0;
      await tester.pumpWidget(host(() async {
        calls++;
        return calls == 1 ? IntegrityVerdict.compromised : IntegrityVerdict.ok;
      }));
      await tester.pumpAndSettle();
      expect(find.text('This device is not supported'), findsOneWidget);
      expect(find.text('APP'), findsNothing);

      await tester.ensureVisible(find.text('Try again'));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(find.text('APP'), findsOneWidget);
    });
  });
}
