// lib/widget/integrity_gate.dart
//
// Stands in front of the whole app while the device is checked.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/utils/device_integrity.dart';

const Color _kBg = Color(0xFFEFF4E2);
const Color _kAccent = Color(0xFF87986B);

class IntegrityGate extends StatefulWidget {
  final Widget child;

  /// The device check. Replaceable in tests; defaults to the real one.
  final Future<IntegrityVerdict> Function() check;

  const IntegrityGate({
    super.key,
    required this.child,
    this.check = DeviceIntegrity.check,
  });

  @override
  State<IntegrityGate> createState() => _IntegrityGateState();
}

class _IntegrityGateState extends State<IntegrityGate> {
  /// Held as a future rather than re-run in build: the native checks touch
  /// the filesystem, and running them on every rebuild would cost a frame
  /// each time.
  late Future<IntegrityVerdict> _verdict = widget.check();

  /// Runs the check again. Root detection can misfire on an honest phone (a
  /// leftover file, a vendor quirk), so a wrong answer is not a dead end.
  void _retry() {
    setState(() {
      _verdict = widget.check();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<IntegrityVerdict>(
      future: _verdict,
      builder: (context, snapshot) {
        // Nothing rendered until the answer is in. A one-frame flash of the
        // real app on a rooted device is a frame that can be captured.
        if (snapshot.connectionState != ConnectionState.done) {
          return const ColoredBox(
            color: _kBg,
            child: Center(child: CircularProgressIndicator()),
          );
        }

        // A check that somehow errored lets the student in (fail open).
        return switch (snapshot.data ?? IntegrityVerdict.ok) {
          IntegrityVerdict.ok => widget.child,
          IntegrityVerdict.compromised => _Blocked(
              title: 'This device is not supported',
              body: "Dr. SKM's Academy does not run on rooted or "
                  'jailbroken devices, because course content cannot be '
                  'protected on them.\n\nPlease use a standard device.',
              onRetry: _retry,
            ),
        };
      },
    );
  }
}

class _Blocked extends StatelessWidget {
  final String title;
  final String body;
  final VoidCallback onRetry;

  const _Blocked({required this.title, required this.body, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: Center(
        // Scrolls so the button stays reachable on short or landscape screens.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.gpp_bad_outlined, size: 56.sp, color: _kAccent),
              SizedBox(height: 20.h),
              Text(title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 19.sp, fontWeight: FontWeight.w800, color: Colors.black87)),
              SizedBox(height: 12.h),
              Text(body,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 14.sp, height: 1.5, color: Colors.grey.shade700)),
              SizedBox(height: 24.h),
              FilledButton(
                onPressed: onRetry,
                style: FilledButton.styleFrom(backgroundColor: _kAccent),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
