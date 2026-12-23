// lib/view/Home/profile/privacy_policy_screen.dart
//
// The Privacy Policy.
//
// Nine points describing what this platform actually stores and why, taken
// from the Functional Scope of Work. A privacy policy a student can finish is
// worth more than one that covers every hypothetical.
//
// The layout comes from legal_document.dart, shared with the Terms so the two
// cannot drift apart.
import 'package:flutter/material.dart';

import 'legal_document.dart';
import 'legal_text.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const app = LegalDetails.appName;

    return const LegalScaffold(
      title: 'Privacy Policy',
      subtitle: 'What $app stores about you, why it stores it, and who else '
          'ever sees it.',
      contactEmail: LegalDetails.privacyEmail,
      onlineUrl: LegalDetails.privacyPolicyUrl,
      closing: 'By creating an account or continuing to use $app, you agree '
          'to your information being handled as described here.',
      points: [
        LegalPoint(
          icon: Icons.badge_outlined,
          title: 'Your account details',
          body: 'Your email address, password, display name, contact number '
              'and profile photo. If you sign in with Google or Apple, we '
              'receive the email address on that account and use it to '
              'identify you — an existing account is linked, not duplicated. '
              'We also keep an identifier for the device you sign in on, so '
              'only one device is signed in at a time.',
        ),
        LegalPoint(
          icon: Icons.insights_outlined,
          title: 'What you do while learning',
          body: 'Lessons opened, how far into each video you have watched, '
              'quiz answers, scores and percentages, subject-wise '
              'performance, leaderboard rank, and any comments you post. This '
              'is what makes progress tracking, continue-learning and quiz '
              'history work.',
        ),
        LegalPoint(
          icon: Icons.receipt_long_outlined,
          title: 'Your subscription',
          body: 'Which plan you are on and when it starts and expires. Plans '
              'are not sold in this app, so the app never asks for card or '
              'bank details — they never reach us through it.',
        ),
        LegalPoint(
          icon: Icons.mail_outline_rounded,
          title: 'Email and notifications',
          body: 'Email only for one-time verification codes: signing up, '
              'signing in and resetting your password. No marketing. If you '
              'allow notifications, we keep a push token for your device to '
              'send course alerts and subscription reminders.',
        ),
        LegalPoint(
          icon: Icons.hub_outlined,
          title: 'Who else sees it',
          body: 'Only the services that run the platform: Google and Apple '
              'for sign-in, Google Firebase for push notifications and '
              'optional analytics, Cloudinary and YouTube for videos, notes '
              'and photos, '
              'Resend for email, and Render for our servers and database. We '
              'do not sell your information or share it for advertising.',
        ),
        LegalPoint(
          icon: Icons.forum_outlined,
          title: 'Comments are public',
          body: 'A comment you post on a video lesson is visible to other '
              'students along with your display name, so please keep personal '
              'or confidential details out of it. You can edit or delete your '
              'own at any time.',
        ),
        LegalPoint(
          icon: Icons.lock_outline_rounded,
          title: 'How it is protected',
          body: 'Video plays through expiring links that cannot be shared, '
              'only one device can be signed in at a time, and screenshots '
              'and screen recording are blocked in the app. No system online '
              'is completely secure, and we do not claim otherwise.',
        ),
        LegalPoint(
          icon: Icons.schedule_outlined,
          title: 'How long we keep it',
          body: 'For as long as your account exists. You can delete it '
              'yourself in Settings → Delete account, which removes your '
              'profile, progress, saved items and subscription for good. A '
              'deactivated account loses access but its records are kept.',
        ),
        LegalPoint(
          icon: Icons.family_restroom_outlined,
          title: 'Analytics, younger students, changes',
          body: 'Usage analytics stays off unless you switch it on in '
              'Settings, and never includes your name, email or anything you '
              'type. A student below the age of consent should use the app '
              'with a parent or guardian involved. The current version of '
              'this policy always lives on this screen.',
        ),
      ],
    );
  }
}
