// Responsiveness harness: every main student screen, at the phone sizes the
// app ships to, with large accessibility text, and with long real-world data.
//
// The app is designed at 440x956 and flutter_screenutil scales by width, so a
// 320-wide phone gets everything at 73%, but a .h height scales by *height*
// and a short phone squeezes it again. Text in .sp is then multiplied by the
// system text size on top. This harness pumps each screen inside the app's own
// setup (ScreenUtilInit as in main.dart, AppTheme.light, the global providers
// with fake services) and fails on any layout error Flutter reports: a
// RenderFlex overflow, unbounded constraints, a box that never laid out.
//
// Data is deliberately long: long names, long course and lesson titles, six
// options of long text, five- and seven-digit numbers.
//
// Not covered here, because they are platform views a widget test cannot
// draw: the video players (video_player / youtube_player_flutter) and the
// PDF viewer. See docs/ARCHITECTURE.md §5.8.

import 'dart:io';
import 'dart:typed_data';

import 'package:dr_app/View_model/Course_get_model.dart';
import 'package:dr_app/View_model/profile_model.dart';
import 'package:dr_app/core/demo/demo_content.dart';
import 'package:dr_app/core/theam/app_theme.dart';
import 'package:dr_app/models/daily_quiz_model.dart';
import 'package:dr_app/models/home_summary_model.dart';
import 'package:dr_app/models/notification_model.dart';
import 'package:dr_app/models/quiz_model.dart';
import 'package:dr_app/models/rapid_recall_model.dart';
import 'package:dr_app/models/saved_model.dart';
import 'package:dr_app/models/selection_content_model.dart';
import 'package:dr_app/models/student_plans_model.dart';
import 'package:dr_app/models/test_model.dart';
import 'package:dr_app/repository/comment_provider.dart';
import 'package:dr_app/repository/course_get_provider.dart';
import 'package:dr_app/repository/daily_quiz_provider.dart';
import 'package:dr_app/repository/google_sign_in_provider.dart';
import 'package:dr_app/repository/notification_feed_provider.dart';
import 'package:dr_app/repository/plan_access_provider.dart';
import 'package:dr_app/repository/plan_provider.dart';
import 'package:dr_app/repository/profile_provider.dart';
import 'package:dr_app/repository/quiz_prefetch.dart';
import 'package:dr_app/repository/rapid_recall_provider.dart';
import 'package:dr_app/repository/refresh_api_provider.dart';
import 'package:dr_app/repository/saved_provider.dart';
import 'package:dr_app/repository/selection_content_provider.dart';
import 'package:dr_app/repository/selection_provider.dart';
import 'package:dr_app/repository/settings_provider.dart';
import 'package:dr_app/services/daily_quiz_service.dart';
import 'package:dr_app/services/demo_test_service.dart';
import 'package:dr_app/services/notification_feed_service.dart';
import 'package:dr_app/services/rapid_recall_service.dart';
import 'package:dr_app/services/saved_service.dart';
import 'package:dr_app/services/selection_content_service.dart';
import 'package:dr_app/services/student_plans_service.dart';
import 'package:dr_app/services/test_service.dart';
import 'package:dr_app/view/Authendication/login/Sign_in_screen.dart';
import 'package:dr_app/view/Authendication/login/forgot_password_screen.dart';
import 'package:dr_app/view/Authendication/login/login_screen.dart';
import 'package:dr_app/view/Authendication/login/otp_screen.dart';
import 'package:dr_app/view/Authendication/login/sign-up_screen.dart';
import 'package:dr_app/view/Home/Qbank/bookmarks_screen.dart';
import 'package:dr_app/view/Home/Qbank/continue_mcqs_screen.dart';
import 'package:dr_app/view/Home/Qbank/qbank_subjects_screen.dart';
import 'package:dr_app/view/Home/Qbank/qbank_tab.dart';
import 'package:dr_app/view/Home/Qbank/quiz_screen.dart';
import 'package:dr_app/view/Home/continue_learning_row.dart';
import 'package:dr_app/view/Home/daily_quiz/daily_quiz_result_screen.dart';
import 'package:dr_app/view/Home/daily_quiz/daily_quiz_screen.dart';
import 'package:dr_app/view/Home/dashbord/lesson_videos_screen.dart';
import 'package:dr_app/view/Home/dashbord/videos_subjects_screen.dart';
import 'package:dr_app/view/Home/home_screen.dart';
import 'package:dr_app/view/Home/lessons/student_lesson_detail_screen.dart';
import 'package:dr_app/view/Home/notifications/notifications_screen.dart';
import 'package:dr_app/view/Home/profile/info_screens.dart';
import 'package:dr_app/view/Home/profile/privacy_policy_screen.dart';
import 'package:dr_app/view/Home/profile/profile_screen.dart';
import 'package:dr_app/view/Home/profile/settings_screen.dart';
import 'package:dr_app/view/Home/profile/terms_screen.dart';
import 'package:dr_app/view/Home/recall/recall_cards_screen.dart';
import 'package:dr_app/view/Home/recall/recall_decks_screen.dart';
import 'package:dr_app/view/Home/recall/recall_lists_screen.dart';
import 'package:dr_app/view/Home/tests/test_attempt_screen.dart';
import 'package:dr_app/view/Home/tests/test_instructions_screen.dart';
import 'package:dr_app/view/Home/tests/test_result_screen.dart';
import 'package:dr_app/view/Home/tests/test_review_screen.dart';
import 'package:dr_app/view/Home/tests/tests_tab.dart';
import 'package:dr_app/view/subjectSelection/select_exam_screen.dart';
import 'package:dr_app/widget/app_bottom_nav.dart';
import 'package:dr_app/widget/app_snackbar.dart';
import 'package:dr_app/widget/learning_plan_dialog.dart';
import 'package:dr_app/widget/sign_in_required.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'settings_screen_test.dart' show FakeNotifications;

// ---------------------------------------------------------------------------
// Sizes
// ---------------------------------------------------------------------------

class Variant {
  final String name;

  /// In physical pixels, as the phone reports it.
  final Size size;
  final double textScale;

  /// Physical pixels per logical pixel.
  final double dpr;

  /// Bottom inset, as when the keyboard is open, in logical pixels.
  final double keyboard;

  /// The status bar / notch, in logical pixels.
  final double statusBar;

  /// The system navigation at the bottom, in logical pixels: an iPhone home
  /// indicator (34), an Android gesture bar (about 24) or Android's three
  /// buttons (48). The app is edge-to-edge (main.dart, and forced on Android
  /// 15+), so pages are drawn under it and must keep their controls above.
  final double navBar;

  const Variant(
    this.name,
    this.size, {
    this.textScale = 1,
    this.dpr = 1,
    this.keyboard = 0,
    this.statusBar = 44,
    this.navBar = 34,
  });
}

/// The portrait phones, small to large, then large accessibility text on a
/// common Android size.
const phones = <Variant>[
  Variant('320x568 (iPhone SE 1st gen)', Size(320, 568)),
  Variant('360x640 (small Android)', Size(360, 640)),
  Variant('360x800 (common Android)', Size(360, 800)),
  Variant('390x844 (iPhone 12-15)', Size(390, 844)),
  Variant('430x932 (large iPhone)', Size(430, 932)),
  Variant('360x800 text x1.3', Size(360, 800), textScale: 1.3),
  Variant('360x800 text x1.5', Size(360, 800), textScale: 1.5),
  // Small phones are where people turn the text up.
  Variant('320x568 text x1.3', Size(320, 568), textScale: 1.3),
  Variant('360x640 text x1.5', Size(360, 640), textScale: 1.5),
  // The phone the cut-off Skip button was reported on: 1080x2400 at 2.75,
  // edge-to-edge, with each kind of Android system navigation.
  Variant('1080x2400 @2.75 gesture nav', Size(1080, 2400),
      dpr: 2.75, statusBar: 24, navBar: 24),
  Variant('1080x2400 @2.75 3-button nav', Size(1080, 2400),
      dpr: 2.75, statusBar: 24, navBar: 48),
];

/// The app is locked to portrait; only fullscreen video turns. The test paper
/// is still checked in landscape in case the lock is ever lifted on a tablet.
const landscape = Variant('800x360 landscape', Size(800, 360));

/// Forms, with the keyboard up over the bottom 300px.
const keyboards = <Variant>[
  Variant('320x568 + keyboard', Size(320, 568), keyboard: 300),
  Variant('360x640 + keyboard', Size(360, 640), keyboard: 300),
  Variant('360x800 text x1.3 + keyboard', Size(360, 800),
      textScale: 1.3, keyboard: 300),
];

// ---------------------------------------------------------------------------
// Long, realistic data
// ---------------------------------------------------------------------------

const longName = 'Dr. Mohammed Abdulrahman Venkataraghavan Al-Shareef Pillai';
const longEmail =
    'mohammed.abdulrahman.venkataraghavan.alshareef@university-hospital.example.com';
const longCourse =
    'GP GULF LICENSING EXAM — Comprehensive Preparation Programme 2026';
const longType =
    'Kuwait Prometric Exam (General Practitioner, Internal Medicine track)';
const longChapter =
    'Obstetrics, Gynaecology and Reproductive Endocrinology including Infertility';
const longLesson =
    'Antenatal care — the booking visit, screening tests, risk assessment and '
    'the management of common problems in early pregnancy';
const longQuestion =
    'A 34-year-old woman, gravida 3 para 2, at 32 weeks of gestation presents '
    'to the emergency department with sudden-onset painless bright red vaginal '
    'bleeding after intercourse. Her blood pressure is 118/76 mmHg, pulse '
    '92/min, and the fetal heart rate is 148/min with a reactive CTG. An '
    'ultrasound from 20 weeks reported a low-lying placenta. Which of the '
    'following is the most appropriate next step in management?';
const longOptions = [
  'Perform an immediate digital vaginal examination to assess the cervix',
  'Admit, give corticosteroids for fetal lung maturity, cross-match blood and '
      'arrange an urgent transvaginal ultrasound to confirm placental position',
  'Induce labour with intravenous oxytocin and continuous fetal monitoring',
  'Discharge home with advice to return if the bleeding recurs or increases',
  'Arrange an emergency caesarean section under general anaesthesia now',
  'Give anti-D immunoglobulin only and repeat the ultrasound in four weeks',
];
const longExplanation =
    'Painless bleeding in the third trimester with a known low-lying placenta '
    'is placenta praevia until proven otherwise. A digital examination can '
    'provoke catastrophic haemorrhage and is contraindicated. A stable mother '
    'and fetus at 32 weeks are managed expectantly: admission, steroids, '
    'blood availability and imaging to confirm the diagnosis.';

Map<String, dynamic> _lessonPart(int id, {bool locked = false}) => {
      'id': id,
      'title': 'Part $id — $longLesson',
      'description': longExplanation,
      'durationSeconds': 5432,
      'viewCount': 1234567,
      'accessType': locked ? 'premium' : 'free',
      'locked': locked,
      'videoUrl': locked ? null : 'https://cdn.test/$id.mp4',
    };

Map<String, dynamic> _chapter(int id) => {
      'id': id,
      'title': '$longChapter $id',
      'displayOrder': id,
      'progress': {'completedLessons': 123, 'totalLessons': 4567},
      'lessons': [
        {
          'id': id * 100 + 1,
          'title': longLesson,
          'description': longExplanation,
          'type': 'video',
          'accessType': 'free',
          'locked': false,
          'videoUrl': 'https://cdn.test/${id}1.mp4',
          'lastPositionSeconds': 4321,
          'durationSeconds': 9876,
          'watchedPercent': 47,
          'videos': [
            _lessonPart(id * 1000 + 1),
            _lessonPart(id * 1000 + 2),
            _lessonPart(id * 1000 + 3, locked: true),
          ],
        },
        {
          'id': id * 100 + 2,
          'title': 'Question bank — $longLesson',
          'type': 'quiz',
          'accessType': 'free',
          'locked': false,
          'questionCount': 12345,
          'attempt': {
            'attemptId': 77,
            'completed': false,
            'answeredCount': 6789,
            'remainingCount': 5556,
            'correctCount': 4321,
            'score': 4321.75,
            'attemptCount': 123,
          },
        },
        {
          'id': id * 100 + 3,
          'title': 'Completed — $longLesson',
          'type': 'quiz',
          'accessType': 'free',
          'locked': false,
          'questionCount': 250,
          'attempt': {
            'attemptId': 78,
            'completed': true,
            'answeredCount': 250,
            'remainingCount': 0,
            'correctCount': 199,
            'score': 187.25,
            'attemptCount': 12,
          },
        },
        {
          'id': id * 100 + 4,
          'title': 'Premium — $longLesson',
          'type': 'quiz',
          'accessType': 'premium',
          'locked': true,
          'questionCount': 99999,
        },
        {
          'id': id * 100 + 5,
          'title': 'Premium video — $longLesson',
          'type': 'video',
          'accessType': 'premium',
          'locked': true,
          // A teacher's lesson, so the video tab shows both sections and
          // its "AI Videos | Videos" switch is measured too.
          'videoSource': 'teacher',
          'lastPositionSeconds': 0,
        },
        {
          'id': id * 100 + 6,
          'title': 'Notes — $longLesson',
          'description': longExplanation,
          'content': '$longExplanation\n\n$longExplanation',
          'type': 'text',
          'accessType': 'free',
          'locked': false,
          'noteUrl': 'https://cdn.test/notes.pdf',
          'noteFileType': 'pdf',
        },
      ],
    };

Map<String, dynamic> get courseTree => {
      'course': {'id': 22, 'title': longCourse, 'accessType': 'premium'},
      'courseType': {'id': 36, 'title': longType, 'accessType': 'premium'},
      'hasPaid': true,
      'progress': {'completedLessons': 1234, 'totalLessons': 56789},
      'chapters': [_chapter(1), _chapter(2), _chapter(3)],
    };

SelectionContentModel get content => SelectionContentModel.fromJson(courseTree);

Map<String, dynamic> get profileJson => {
      'id': 43,
      'email': longEmail,
      'name': longName,
      'phone': '+971 50 123 4567 890',
      'role': 'student',
      'status': 'verified',
      'selectedCourse': {'id': 22, 'title': longCourse, 'accessType': 'premium'},
      'selectedCourseType': {'id': 36, 'title': longType},
      'subscriptionInfo': {'isPremiumCourse': true, 'hasPaid': true},
    };

Map<String, dynamic> _quizQuestion(int id) => {
      'id': id,
      'questionText': '$longQuestion (Q$id)',
      'difficulty': 'hard',
      'marksCorrect': 4,
      'marksIncorrect': -1.25,
      'correctOptionId': id * 10 + 2,
      'explanation': longExplanation,
      'options': [
        for (var i = 0; i < longOptions.length; i++)
          {
            'id': id * 10 + i + 1,
            'optionText': longOptions[i],
            'displayOrder': i + 1,
          },
      ],
    };

QuizAttempt get quizAttempt => QuizAttempt.fromJson({
      'attemptId': 991,
      'resumed': true,
      'completed': false,
      'lessonId': 102,
      'quiz': {'id': 5, 'title': 'Question bank — $longLesson'},
      'totalQuestions': 12345,
      'totalMarks': 49380,
      'answered': const [],
      'questions': [for (var i = 1; i <= 3; i++) _quizQuestion(i)],
    });

TestSummary testSummary({
  int id = 1,
  bool locked = false,
  Map<String, dynamic>? lastAttempt,
}) =>
    TestSummary.fromJson({
      'id': id,
      'name': 'Grand Test $id — $longLesson',
      'type': 'GRAND_TEST',
      'totalQuestions': 12345,
      'durationMinutes': 1440,
      'marksCorrect': 4,
      'marksIncorrect': -1.25,
      'attemptCount': lastAttempt == null ? 0 : 1,
      'accessType': locked ? 'premium' : 'free',
      'locked': locked,
      'lastAttempt': ?lastAttempt,
    });

Map<String, dynamic> _testQuestion(int i) => {
      'id': i,
      'questionOrder': i,
      'questionText': '$longQuestion (Q$i)',
      'optionA': longOptions[0],
      'optionB': longOptions[1],
      'optionC': longOptions[2],
      'optionD': longOptions[3],
      'optionE': longOptions[4],
      'optionF': longOptions[5],
    };

TestResult get testResult => TestResult.fromJson({
      'attemptId': 4,
      'testId': 1,
      'score': -1234.75,
      'totalMarks': 49380,
      'totalQuestions': 120,
      'timeTakenSeconds': 86399,
      'correctCount': 40,
      'wrongCount': 50,
      'skippedCount': 30,
      'results': [
        for (var i = 1; i <= 120; i++)
          {
            'questionId': i,
            'questionText': '$longQuestion (Q$i)',
            'selectedOption': i % 4 == 0 ? null : 'B',
            'correctOption': i % 3 == 0 ? 'B' : 'F',
            'isCorrect': i % 3 == 0,
            'answered': i % 4 != 0,
            'marksAwarded': i % 3 == 0 ? 4 : -1.25,
            'explanation': longExplanation,
            'subject': longChapter,
          },
      ],
    });

Leaderboard get leaderboard => Leaderboard.fromJson({
      'totalParticipants': 123456,
      'me': {
        'rank': 98765,
        'name': longName,
        'score': -1234.75,
        'correctCount': 40,
        'timeTakenSeconds': 86399,
      },
      'entries': [
        for (var i = 1; i <= 10; i++)
          {
            'rank': i,
            'name': '$longName $i',
            'score': 49380 - i,
            'correctCount': 12345 - i,
            'timeTakenSeconds': 3600 * i,
          },
      ],
    });

List<Map<String, dynamic>> get recallDecks => [
      for (var i = 1; i <= 6; i++)
        {
          'id': 300 + i,
          'title': 'Deck $i — $longLesson',
          'description': longExplanation,
          'chapterId': 1,
          'chapter': {'id': 1, 'title': '$longChapter 1'},
          'lesson': {'id': 101, 'title': longLesson},
          'displayOrder': i,
          'accessType': i > 4 ? 'premium' : 'free',
          'locked': i > 4,
          'cardCount': 12345,
          'cards': [
            for (var c = 1; c <= 3; c++)
              {
                'id': i * 100 + c,
                'imageUrl': null,
                'note': '## $longLesson\n$longExplanation\n'
                    '• ${longOptions[1]}\n• ${longOptions[4]}',
                'displayOrder': c,
              },
          ],
        },
    ];

// ---------------------------------------------------------------------------
// Fakes
// ---------------------------------------------------------------------------

class _Content extends SelectionContentService {
  @override
  Future<SelectionContentResult> fetchSelectionContent() async =>
      SelectionContentResult.success(content);
}

class _Profile extends ProfileProvider {
  _Profile() {
    profile = ProfileModel.fromJson(profileJson);
  }

  @override
  Future<void> loadProfile() async {
    profile = ProfileModel.fromJson(profileJson);
    notifyListeners();
  }
}

class _Courses extends CourseListGetProvider {
  @override
  Future<void> fetchCourses({
    String? status,
    String? accessType,
    String? search,
    int page = 1,
    int limit = 20,
  }) async {
    courses = [
      for (var c = 0; c < 3; c++)
        CourseListGetModel.fromJson({
          'id': 22 + c,
          'title': '$longCourse ${c + 1}',
          'description': longExplanation,
          'status': 'published',
          'accessType': c == 0 ? 'premium' : 'free',
          'displayOrder': c,
          'lessonCount': 12345,
          'enrolledCount': 1234567,
          'courseTypes': c == 2
              ? const []
              : [
                  for (var t = 0; t < 3; t++)
                    {
                      'id': 36 + t + c * 10,
                      'title': '$longType ${t + 1}',
                      'status': 'published',
                      'accessType': t == 0 ? 'premium' : 'free',
                    },
                ],
        }),
    ];
    notifyListeners();
  }
}

class _Saved extends SavedService {
  @override
  Future<SavedBundle> fetchAll({String type = 'all'}) async =>
      SavedBundle.fromJson({
        'counts': {'question': 12345, 'lesson': 6789, 'video': 1234567},
        'questions': [
          for (var i = 1; i <= 3; i++)
            {
              ..._quizQuestion(i),
              'lessonId': 102,
              'lessonTitle': longLesson,
              'savedAt': '2026-11-30T10:00:00Z',
            },
        ],
        'lessons': [
          for (final l in (_chapter(1)['lessons'] as List).take(3))
            {
              ...(l as Map<String, dynamic>),
              'chapter': {'id': 1, 'title': longChapter},
              'savedAt': '2026-11-30T10:00:00Z',
            },
        ],
        'videos': [
          for (var i = 1; i <= 3; i++)
            {
              ..._lessonPart(i),
              'lesson': {
                'id': 101,
                'title': longLesson,
                'chapter': {'id': 1, 'title': longChapter},
              },
            },
        ],
      });
}

class _Feed extends NotificationFeedService {
  @override
  Future<NotificationFeed> fetch({int limit = 30, String? before}) async =>
      NotificationFeed.fromJson({
        'unreadCount': 1234,
        'notifications': [
          for (final (i, type) in const [
            'announcement',
            'lesson',
            'test',
            'plan_expiry',
            'daily_quiz',
            'rapid_recall',
          ].indexed)
            {
              'id': i + 1,
              'type': type,
              'title': 'New: $longLesson',
              'body': longExplanation,
              'data': {'lessonId': '101', 'testId': '1'},
              'createdAt': DateTime.now()
                  .subtract(Duration(hours: i * 30))
                  .toUtc()
                  .toIso8601String(),
              'read': i.isEven,
            },
        ],
      });

  @override
  Future<int> markRead() async => 0;
}

class _Recall extends RapidRecallService {
  @override
  Future<RapidRecallList> fetchAll() async => RapidRecallService.parseList({
        'rapidRecalls': [
          for (final d in recallDecks) {...d}..remove('cards'),
        ],
      });

  @override
  Future<RapidRecallDeck> fetchDeck(int id) async => RapidRecallDeck.fromJson(
      recallDecks.firstWhere((d) => d['id'] == id,
          orElse: () => recallDecks.first));
}

class _Daily extends DailyQuizService {
  @override
  Future<HomeSummary> fetchHome() async => HomeSummary.fromJson({
        'modules': {
          'dailyQuiz': {
            'date': '2026-12-04',
            'state': 'in_progress',
            'totalQuestions': 12345,
            'answeredCount': 6789,
            'currentStreak': 1234,
          },
        },
        'inProgressVideos': [
          for (var i = 1; i <= 4; i++)
            {
              'lessonId': 100 + i,
              'title': '$longLesson $i',
              'chapter': {'id': 1, 'title': longChapter},
              'lastPositionSeconds': 4321,
              'durationSeconds': 9876,
              'watchedPercent': 44,
              'videoUrl': 'https://cdn.test/$i.mp4',
            },
        ],
      });

  @override
  Future<DailyQuizSet> fetchToday(int courseId) async =>
      DailyQuizSet.fromJson({
        'available': true,
        'date': '2026-12-04',
        'attemptId': 1,
        'totalQuestions': 12345,
        'answeredCount': 0,
        'remainingCount': 12345,
        'completed': false,
        'currentStreak': 1234,
        'questions': [
          for (var q = 1; q <= 2; q++)
            {
              'id': q,
              'questionText': longQuestion,
              'difficulty': 'hard',
              'marksCorrect': 4,
              'marksIncorrect': -1.25,
              'subject': {'id': 1, 'name': longChapter},
              'topic': {'id': 2, 'name': longLesson},
              'options': [
                for (var i = 0; i < longOptions.length; i++)
                  {
                    'id': q * 10 + i,
                    'optionText': longOptions[i],
                    'displayOrder': i + 1,
                  },
              ],
            },
        ],
      });
}

class _Plans extends StudentPlansService {
  @override
  Future<StudentPlans> fetch() async => StudentPlans.fromJson({
        'hasCourseSelected': true,
        'isPremiumCourse': true,
        'course': {'id': 22, 'title': longCourse, 'accessType': 'premium'},
        'plans': [
          for (var i = 1; i <= 3; i++)
            {
              'id': i,
              'title': 'Premium plan $i — $longType',
              'description': longExplanation,
              'price': 123456.99,
              'currency': 'AED',
              'durationLabel': '365 days access',
              'durationDays': 365,
              'features': [longOptions[1], longOptions[4], 'Mock Tests'],
              'isCurrent': i == 1,
            },
        ],
        'currentSubscription': {
          'id': 1,
          'planId': 1,
          'plan': {'id': 1, 'title': 'Premium plan 1 — $longType'},
          'endDate': DateTime.now()
              .add(const Duration(days: 3))
              .toUtc()
              .toIso8601String(),
          'daysLeft': 3,
        },
      });
}

class _Tests extends TestService {
  @override
  Future<List<TestSummary>> fetchTests(int courseId) async => [
        testSummary(id: 1),
        testSummary(id: 2, locked: true),
        testSummary(id: 3, lastAttempt: {
          'attemptId': 9,
          'startedAt': DateTime.now()
              .toUtc()
              .subtract(const Duration(minutes: 5))
              .toIso8601String(),
          'inProgress': true,
        }),
        testSummary(id: 4, lastAttempt: {
          'attemptId': 4,
          'startedAt': '2026-08-31T10:36:06.473Z',
          'submittedAt': '2026-08-31T10:39:58.487Z',
          'score': -1234.75,
          'inProgress': false,
        }),
      ];

  @override
  Future<TestAttempt> startAttempt(int testId) async => TestAttempt.fromJson({
        'attemptId': 1,
        'resumed': true,
        'test': {
          'id': testId,
          'name': 'Grand Test $testId — $longLesson',
          'totalQuestions': 120,
          'durationMinutes': 1440,
          'marksCorrect': 4,
          'marksIncorrect': -1.25,
        },
        'secondsRemaining': 86399,
        'answered': [
          {'testQuestionId': 2, 'selectedOption': 'B'},
        ],
        'questions': [for (var i = 1; i <= 120; i++) _testQuestion(i)],
      });

  @override
  Future<TestResult> fetchResult(int attemptId) async => testResult;

  @override
  Future<Leaderboard> fetchLeaderboard(int testId, {int limit = 50}) async =>
      leaderboard;
}

class _Prefetch extends QuizPrefetch {
  @override
  QuizAttempt? take(int lessonId) => quizAttempt;
}

// ---------------------------------------------------------------------------
// The harness
// ---------------------------------------------------------------------------

/// The app's providers, as main.dart registers them, with fake services.
List<SingleChildWidget> _providers() => [
      ChangeNotifierProvider(create: (_) => GoogleSignInIntergration()),
      ChangeNotifierProvider<CourseListGetProvider>(create: (_) => _Courses()),
      ChangeNotifierProvider(create: (_) => SelectionProvider()),
      ChangeNotifierProvider(create: (_) => AuthProvider()),
      ChangeNotifierProvider<ProfileProvider>(create: (_) => _Profile()),
      ChangeNotifierProvider(create: (_) => PlanProvider()),
      ChangeNotifierProvider(
          create: (_) => SelectionContentProvider(service: _Content())
            ..content = content),
      ChangeNotifierProvider(
          create: (_) => SavedProvider(service: _Saved())..loadAll()),
      ChangeNotifierProvider<QuizPrefetch>(create: (_) => _Prefetch()),
      ChangeNotifierProvider(
          create: (_) => RapidRecallProvider(service: _Recall())..load()),
      ChangeNotifierProvider(
          create: (_) => SettingsProvider(notifications: FakeNotifications())),
      ChangeNotifierProvider(
          create: (_) => NotificationFeedProvider(service: _Feed())..load()),
      ChangeNotifierProvider(
          create: (_) => PlanAccessProvider(service: _Plans())..load()),
      ChangeNotifierProvider(
          create: (_) => HomeSummaryProvider(service: _Daily())..load()),
      ChangeNotifierProvider(create: (_) => CommentProvider()),
    ];

/// Errors that are not layout: images that cannot load in a test, and the
/// platform plugins a widget test has no implementation for.
bool _ignorable(FlutterErrorDetails d) {
  final text = d.exceptionAsString();
  return d.library == 'image resource service' ||
      text.contains('NetworkImageLoadException') ||
      text.contains('HTTP request failed') ||
      text.contains('MissingPluginException');
}

/// The error's first line, and where in lib/ the widget that raised it was
/// created.
String _describe(FlutterErrorDetails d) {
  final full = d.toDiagnosticsNode().toStringDeep();
  final where = RegExp(r'lib/[^\s:]+\.dart:\d+(:\d+)?')
      .allMatches(full)
      .map((m) => m.group(0)!)
      .toSet();
  final first = d.exceptionAsString().split('\n').first;
  final constraints = RegExp(r'constraints: (BoxConstraints\([^)]*\))')
      .firstMatch(full)
      ?.group(1);
  return [
    first,
    if (where.isNotEmpty) 'at ${where.join(', ')}',
    if (constraints != null) 'within $constraints',
  ].join('  ');
}

/// Pumps [screen] at [v] and returns every layout error raised while it
/// builds, scrolls to its end, and runs [interact].
Future<void> checkScreen(
  WidgetTester tester,
  Variant v,
  Widget screen, {
  Future<void> Function(WidgetTester tester)? interact,
  bool scroll = true,
  String? shows,
}) async {
  // Everything the engine reports is in physical pixels.
  tester.view.physicalSize = v.size;
  tester.view.devicePixelRatio = v.dpr;
  tester.view.viewInsets = FakeViewPadding(bottom: v.keyboard * v.dpr);
  // The status bar and the system navigation, as a real phone reports them:
  // viewPadding is always the bars; padding is what the keyboard leaves of
  // them, since the keyboard covers the navigation while it is up.
  tester.view.viewPadding =
      FakeViewPadding(top: v.statusBar * v.dpr, bottom: v.navBar * v.dpr);
  tester.view.padding = FakeViewPadding(
      top: v.statusBar * v.dpr,
      bottom: (v.navBar - v.keyboard).clamp(0, v.navBar) * v.dpr);
  tester.platformDispatcher.textScaleFactorTestValue = v.textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  // Described as they happen: the tree they point into is gone by the end.
  final errors = <String>[];
  final bottomProblems = <String>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (d) {
    if (!_ignorable(d)) errors.add(_describe(d));
  };

  try {
    await tester.pumpWidget(
      MultiProvider(
        providers: _providers(),
        child: ScreenUtilInit(
          designSize: const Size(440, 956),
          minTextAdapt: true,
          splitScreenMode: true,
          builder: (context, child) => MaterialApp(
            theme: AppTheme.light,
            debugShowCheckedModeBanner: false,
            home: screen,
          ),
        ),
      ),
    );
    // Not pumpAndSettle: several screens animate a loader forever.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }

    if (shows != null) {
      expect(find.textContaining(shows, findRichText: true), findsWidgets,
          reason: "the screen never showed its data");
    }
    if (scroll) await _scrollEverything(tester);
    bottomProblems.addAll(bottomActionsBehindInset(tester));
    if (interact != null) {
      await interact(tester);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      if (scroll) await _scrollEverything(tester);
      bottomProblems.addAll(bottomActionsBehindInset(tester));
    }
  } finally {
    // Unmount, so timers stop and providers dispose, before the binding
    // checks for leftovers.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 2));
    FlutterError.onError = previous;
  }

  expect(
    errors,
    isEmpty,
    reason: '${errors.length} layout error(s) at ${v.name}',
  );
  expect(
    bottomProblems,
    isEmpty,
    reason: 'controls behind the system navigation or keyboard at ${v.name}',
  );
}

/// Buttons and the tab bar that reach into the system navigation (or under
/// the keyboard) at the bottom of the screen, described for a failure.
///
/// The app is edge-to-edge (main.dart, and forced by Android 15+), so a
/// Scaffold body runs to the bottom edge of the glass. A Skip button laid out
/// "20 from the bottom" of it sits behind the gesture bar or the three nav
/// buttons: cut off, and hard to tap. Every button on screen is checked —
/// the ones anchored to the bottom, and the ones at the end of a list or a
/// sheet, which _scrollEverything has just scrolled into place. A button a
/// list can still scroll up is reachable and is skipped.
List<String> bottomActionsBehindInset(WidgetTester tester) {
  final view = tester.view;
  final screen = view.physicalSize / view.devicePixelRatio;
  final nav = view.padding.bottom / view.devicePixelRatio;
  final keyboard = view.viewInsets.bottom / view.devicePixelRatio;
  final inset = nav > keyboard ? nav : keyboard;
  final limit = screen.height - inset;

  final actions = find.byWidgetPredicate((w) =>
      w is ButtonStyleButton ||
      w is IconButton ||
      w is FloatingActionButton ||
      w is AppBottomNav);

  final problems = <String>[];
  for (final element in actions.evaluate()) {
    // The tab bar pads itself up out of the inset, so the widget reaches the
    // bottom edge on purpose; what must clear the inset is the visible bar —
    // its row of tabs.
    final box = element.widget is AppBottomNav
        ? find
            .descendant(
                of: find.byElementPredicate((e) => e == element),
                matching: find.byType(Row))
            .evaluate()
            .firstOrNull
            ?.renderObject
        : element.renderObject;
    if (box is! RenderBox || !box.attached || !box.hasSize) continue;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    // Off the glass altogether: another page of a PageView, a row a list
    // built ahead, a sheet on its way in.
    if (rect.bottom <= 0 ||
        rect.top >= screen.height ||
        rect.right <= 0 ||
        rect.left >= screen.width) {
      continue;
    }
    if (rect.bottom <= limit + 0.5) continue;

    // Inside a list that can still scroll it up: reachable.
    var canScrollUp = false;
    element.visitAncestorElements((a) {
      if (a is StatefulElement && a.state is ScrollableState) {
        final p = (a.state as ScrollableState).position;
        if (p.axis == Axis.vertical &&
            p.hasContentDimensions &&
            p.pixels < p.maxScrollExtent - 0.5) {
          canScrollUp = true;
          return false;
        }
      }
      return true;
    });
    if (canScrollUp) continue;

    problems.add('"${_labelOf(element)}" ends at '
        '${rect.bottom.toStringAsFixed(1)}, below '
        '${limit.toStringAsFixed(1)} (screen ${screen.height.toStringAsFixed(1)}'
        ' - inset ${inset.toStringAsFixed(1)})');
  }
  return problems;
}

/// The first text or tooltip inside a button, to name it in a failure.
String _labelOf(Element element) {
  if (element.widget is AppBottomNav) return 'AppBottomNav';
  String? found;
  void visit(Element e) {
    if (found != null) return;
    final w = e.widget;
    if (w is Text && w.data != null) {
      found = w.data;
    } else if (w is Tooltip && w.message != null) {
      found = w.message;
    } else {
      e.visitChildren(visit);
    }
  }

  element.visitChildren(visit);
  return found ?? element.widget.runtimeType.toString();
}

/// Every scrollable to its far end, a few times over, so lazily built rows
/// at the bottom of a list are laid out too.
Future<void> _scrollEverything(WidgetTester tester) async {
  for (var round = 0; round < 3; round++) {
    for (final state
        in tester.stateList<ScrollableState>(find.byType(Scrollable))) {
      final position = state.position;
      if (!position.hasContentDimensions) continue;
      if (position.maxScrollExtent > position.pixels) {
        position.jumpTo(position.maxScrollExtent);
      }
    }
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Opens a dialog from a plain screen.
Widget launcher(Future<void> Function(BuildContext context) open) =>
    Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () => open(context),
            child: const Text('open'),
          ),
        ),
      ),
    );

Future<void> tapOpen(WidgetTester tester) async {
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(
    find.byWidgetPredicate((w) =>
        w is Dialog || w is AlertDialog || w is BottomSheet || w is SnackBar),
    findsWidgets,
    reason: "nothing opened",
  );
}

// ---------------------------------------------------------------------------
// Screens
// ---------------------------------------------------------------------------

class Case {
  final String name;
  final Widget Function() build;
  final Future<void> Function(WidgetTester tester)? interact;
  final List<Variant> extra;
  final bool scroll;

  /// Text the screen must be showing once loaded — proof that it drew the
  /// long data rather than a spinner or an error, which would pass trivially.
  final String? shows;

  const Case(this.name, this.build,
      {this.interact, this.extra = const [], this.scroll = true, this.shows});
}

StudentLessonModel lessonAt(int chapter, int index) =>
    content.chapters[chapter].lessons[index];

final cases = <Case>[
  // Welcome and sign-in.
  Case('welcome (login_screen)', () => const LoginScreen(),
      shows: "Dr. SKM's Academy"),
  Case('sign in', () => const SignInScreen(notice: longExplanation),
      shows: 'Painless bleeding',
      extra: keyboards),
  Case('sign up', () => const SignupScreen(),
      extra: keyboards, shows: 'Or sign up with'),
  Case('OTP', () => const OtpScreen(email: longEmail),
      extra: keyboards, shows: longEmail),
  Case('forgot password', () => const ForgotPasswordScreen(email: longEmail),
      shows: 'Forgot',
      extra: keyboards),
  Case(
    'course picker (select_exam_screen) + change dialog',
    shows: '$longCourse 1',
    () => const ExamSelectionScreen(
        accessToken: 'a', refreshToken: 'r', deviceId: 'd'),
    interact: (tester) async {
      // Another exam than the current one, then continue → the confirm.
      final other = find.textContaining('$longType 2');
      if (other.evaluate().isNotEmpty) {
        await tester.ensureVisible(other.first);
        await tester.tap(other.first, warnIfMissed: false);
        await tester.pump();
      }
      final go = find.byType(ElevatedButton);
      if (go.evaluate().isNotEmpty) {
        await tester.tap(go.last, warnIfMissed: false);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }
    },
  ),

  // Home and its pieces.
  Case(
    'home (header, expiry strip, daily quiz, continue learning, nav)',
    () => const Homescreen(),
    shows: 'Welcome back, Dr.',
    interact: (tester) async {
      // The plan ends in 3 days, so the strip is up, at the very top of a
      // screen with no app bar. It must start below the status bar.
      final countdown = find.text('Your plan ends in 3 days');
      expect(countdown, findsOneWidget);
      final statusBar = tester.view.viewPadding.top / tester.view.devicePixelRatio;
      expect(tester.getTopLeft(countdown).dy, greaterThanOrEqualTo(statusBar),
          reason: 'the countdown is under the status bar');
      // A store build (the default) has no Renew on it.
      expect(find.text('Renew'), findsNothing);
    },
  ),
  Case(
    'home — guest preview (signed out)',
    () {
      DemoMode.active = true;
      return const Homescreen();
    },
    shows: 'Sign in',
  ),
  Case(
    'continue_learning_row',
    shows: longLesson,
    () => Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ContinueLearningRow(
          items: [
            LearningItem(lesson: lessonAt(0, 0), resumeAt: 'Resume at 1:12:01'),
            LearningItem(lesson: lessonAt(1, 0)),
          ],
          onOpen: (_) {},
        ),
      ),
    ),
  ),
  Case(
    'app_bottom_nav',
    () => Scaffold(
      body: const SizedBox.expand(),
      bottomNavigationBar: AppBottomNav(currentIndex: 2, onTap: (_) {}),
    ),
  ),

  // QBank.
  Case('qbank tab', () => const QbankTab(), shows: '$longChapter 1'),
  Case('qbank subjects / topics',
      () => QbankSubjectsScreen(chapter: content.chapters.first),
      shows: 'Question bank — '),
  Case(
    'quiz (long question, 6 long options, answered)',
    shows: 'A 34-year-old',
    () => const QuizScreen(lessonId: 102, lessonTitle: longLesson),
    interact: (tester) async {
      final option = find.textContaining(longOptions[1]);
      if (option.evaluate().isNotEmpty) {
        await tester.ensureVisible(option.first);
        await tester.tap(option.first, warnIfMissed: false);
        await tester.pump();
      }
    },
    extra: const [landscape],
  ),
  Case('continue MCQs', () => const ContinueMcqsScreen()),
  Case('bookmarks', () => const BookmarksScreen(), shows: '12345'),

  // Mock tests.
  Case('tests tab', () => const TestsTab(), shows: 'Grand Test 1 — '),
  Case('test instructions', () => TestInstructionsScreen(test: testSummary()),
      shows: '12345 questions'),
  Case('test attempt', () => TestAttemptScreen(test: testSummary()),
      shows: 'A 34-year-old',
      extra: const [landscape]),
  Case(
    'test question palette',
    shows: 'A 34-year-old',
    () => TestAttemptScreen(test: testSummary()),
    interact: (tester) async {
      await tester.tap(find.byTooltip('All questions'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    },
    extra: const [landscape],
  ),
  Case(
    'test result + leaderboard',
    shows: '40',
    () => TestResultScreen(
      attemptId: 4,
      testId: 1,
      testName: 'Grand Test 1 — $longLesson',
      preloaded: testResult,
      leaderboard: leaderboard,
    ),
  ),
  Case('test review', () => TestReviewScreen(result: testResult),
      shows: 'A 34-year-old'),

  // Videos and lessons.
  Case('videos subjects', () => const VideosSubjectsScreen(),
      shows: '$longChapter 1'),
  Case('lesson videos (parts list)',
      () => LessonVideosScreen(lesson: lessonAt(0, 0)), shows: 'Part 1001'),
  Case('lesson detail — notes lesson',
      () => StudentLessonDetailScreen(lesson: lessonAt(0, 5)),
      shows: 'Notes — '),
  Case('lesson detail — locked lesson (paywall)',
      () => StudentLessonDetailScreen(lesson: lessonAt(0, 4))),

  // Rapid recall.
  Case('rapid recall topics', () => const RecallTopicsScreen(),
      shows: 'Antenatal care'),
  Case(
    'rapid recall decks',
    shows: 'Deck 1 — ',
    () => const RecallDecksScreen(
        chapterId: 1, lessonId: 101, title: longLesson),
  ),
  Case('rapid recall cards', () => const RecallCardsScreen(deckId: 301),
      shows: 'Painless bleeding'),

  // Daily quiz.
  Case('daily quiz', () => DailyQuizScreen(courseId: 22, service: _Daily()),
      shows: 'A 34-year-old'),
  Case(
    'daily quiz result',
    shows: '9876',
    () => DailyQuizResultScreen(
      result: DailyQuizResult.fromJson({
        'date': '2026-12-04',
        'totalQuestions': 12345,
        'answeredCount': 12345,
        'correctCount': 9876,
        'wrongCount': 2000,
        'skippedCount': 469,
        'score': -1234.75,
        'accuracy': 80,
        'currentStreak': 1234,
      }),
    ),
  ),

  // Profile and info.
  Case('notifications', () => const NotificationsScreen(),
      shows: 'New: Antenatal'),
  Case('profile', () => const ProfileScreen(), shows: longName),
  Case('settings', () => const SettingsScreen()),
  Case('learn more', () => const LearnMoreScreen()),
  Case('FAQ', () => const FaqScreen()),
  Case('contact us', () => const ContactUsScreen()),
  Case('terms', () => const TermsScreen()),
  Case('privacy policy', () => const PrivacyPolicyScreen()),

  // Dialogs and snackbars.
  Case(
    'plan required dialog',
    () => launcher(
        (context) => showPlanRequiredDialog(context, lessonTitle: longLesson)),
    interact: tapOpen,
    scroll: false,
  ),
  Case(
    'renew plan dialog',
    () => launcher((context) => showRenewPlanDialog(context, daysLeft: 3)),
    interact: tapOpen,
    scroll: false,
  ),
  Case(
    'learning plan gate',
    // Home lays it over the page in a Stack.
    () => const Scaffold(body: Stack(children: [LearningPlanGate()])),
  ),
  Case(
    'plan required notice',
    () => const Scaffold(body: PlanRequiredNotice(feature: longType)),
  ),
  Case(
    'sign in required sheet',
    () => launcher((context) =>
        showSignInRequired(context, what: 'open the premium content')),
    interact: tapOpen,
    scroll: false,
  ),
  Case(
    'snackbar (long text)',
    () => launcher((context) async => showAppSnackBar(
        context, longExplanation,
        kind: AppMessage.failure)),
    interact: tapOpen,
    scroll: false,
  ),
];

/// Roboto, the font Android draws this app in, from the Flutter SDK.
///
/// The default test font draws every glyph as a full-em square, about twice
/// as wide as real text, so every Row with a label in it reads as overflowing.
/// Measuring with the real font makes a failure here mean a failure on a phone.
Future<void> _loadRoboto() async {
  final roots = <String>[
    ?Platform.environment['FLUTTER_ROOT'],
    // flutter_tester runs from <root>/bin/cache/artifacts/engine/<platform>/.
    File(Platform.resolvedExecutable).parent.parent.parent.parent.parent.parent.path,
  ];
  for (final root in roots) {
    final dir = Directory('$root/bin/cache/artifacts/material_fonts');
    if (!dir.existsSync()) continue;
    final loader = FontLoader('Roboto');
    for (final file in dir.listSync().whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (name.startsWith('roboto-') && name.endsWith('.ttf')) {
        loader.addFont(
            Future.value(ByteData.sublistView(file.readAsBytesSync())));
      }
    }
    await loader.load();
    return;
  }
  fail('Roboto not found in the Flutter SDK; text widths would be wrong.');
}

void main() {
  setUpAll(_loadRoboto);
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugTestServiceOverride = _Tests.new;
  });
  tearDown(() {
    debugTestServiceOverride = null;
    DemoMode.reset();
  });

  for (final c in cases) {
    group(c.name, () {
      for (final v in [...phones, ...c.extra]) {
        testWidgets(v.name, (tester) async {
          await checkScreen(tester, v, c.build(),
              interact: c.interact, scroll: c.scroll, shows: c.shows);
        });
      }
    });
  }
}
