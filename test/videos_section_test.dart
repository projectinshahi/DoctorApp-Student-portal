import 'package:dr_app/models/selection_content_model.dart';
import 'package:dr_app/repository/selection_content_provider.dart';
import 'package:dr_app/services/selection_content_service.dart';
import 'package:dr_app/view/Home/dashbord/videos_subjects_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the video section lists under a chapter.
///
/// Videos and notes, never quizzes — those live in QBank. A chapter card
/// used to read the server's lesson total, which counts the quizzes too:
/// "0/4 Lessons" above a list of two videos.
StudentChapterModel _chapter(List<Map<String, dynamic>> lessons) =>
    StudentChapterModel.fromJson({
      'id': 31,
      'title': 'Internal Medicine',
      'progress': {'completedLessons': 0, 'totalLessons': lessons.length},
      'lessons': lessons,
    });

Map<String, dynamic> _video(int id,
        {bool completed = false, bool locked = false, String? source}) =>
    {
      'id': id,
      'title': 'Video $id',
      'type': 'video',
      'locked': locked,
      'completed': completed,
      if (!locked) 'videoUrl': 'https://cdn.test/$id.mp4',
      'videoSource': ?source,
    };

StudentChapterModel _chapterNamed(
        int id, String title, List<Map<String, dynamic>> lessons) =>
    StudentChapterModel.fromJson({
      'id': id,
      'title': title,
      'progress': {'completedLessons': 0, 'totalLessons': lessons.length},
      'lessons': lessons,
    });

/// Answers the content fetch with [result], or fails when it is null.
class _Service extends SelectionContentService {
  final SelectionContentModel? result;
  _Service(this.result);

  @override
  Future<SelectionContentResult> fetchSelectionContent() async =>
      result == null
          ? SelectionContentResult.failure('No internet connection.')
          : SelectionContentResult.success(result);
}

Future<void> _pump(WidgetTester tester, SelectionContentModel? tree) async {
  await tester.pumpWidget(
    ChangeNotifierProvider(
      create: (_) => SelectionContentProvider(service: _Service(tree)),
      child: ScreenUtilInit(
        designSize: const Size(440, 956),
        builder: (context, child) =>
            const MaterialApp(home: VideosSubjectsScreen()),
      ),
    ),
  );
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Map<String, dynamic> _quiz(int id) =>
    {'id': id, 'title': 'Quiz $id', 'type': 'quiz', 'questionCount': 20};

void main() {
  test('the card counts videos, not the quizzes beside them', () {
    final chapter = _chapter([
      _video(1),
      _quiz(2),
      _quiz(3),
      _video(4),
    ]);

    // Four lessons in the chapter; two of them belong on this tab.
    expect(chapter.lessons, hasLength(4));
    expect(VideosSubjectsScreen.subjectsIn(chapter), hasLength(2));
  });

  test('a premium video still counts — it is listed, with its padlock', () {
    final chapter = _chapter([_video(1), _video(2, locked: true)]);

    expect(VideosSubjectsScreen.subjectsIn(chapter), hasLength(2));
  });

  test('the completed half is counted the same way', () {
    final chapter = _chapter([
      _video(1, completed: true),
      _quiz(2),
      _video(3),
    ]);

    final videos = VideosSubjectsScreen.subjectsIn(chapter);
    expect(videos.where((l) => l.completed), hasLength(1));
    expect(videos, hasLength(2));
  });

  test('a chapter with only quizzes has nothing for this tab', () {
    // Its card still shows — a published subject that disappears reads as a
    // missing subject rather than an empty one — but the pill says "No
    // lessons" instead of counting the quizzes it cannot open.
    expect(VideosSubjectsScreen.subjectsIn(_chapter([_quiz(1), _quiz(2)])), isEmpty);
  });

  test('a chapter with no lessons at all is still a subject', () {
    expect(VideosSubjectsScreen.subjectsIn(_chapter(const [])), isEmpty);
  });

  group('a subject card', () {
    test('counts the videos inside the lesson, not the lessons', () {
      // The design asks for "Cardiology · 8 Videos", and a lesson is a
      // container of videos now.
      final subject = StudentLessonModel.fromJson({
        'id': 1,
        'title': 'Cardiology',
        'type': 'video',
        'videos': [
          {'id': 1, 'title': 'Part 1', 'videoUrl': 'https://cdn.test/1.mp4'},
          {'id': 2, 'title': 'Part 2', 'videoUrl': 'https://cdn.test/2.mp4'},
          {'id': 3, 'title': 'Part 3', 'locked': true},
        ],
      });

      expect(VideosSubjectsScreen.videoCount(subject), 3);
    });

    test('a lesson the server still sends as one video counts as one', () {
      final subject = StudentLessonModel.fromJson({
        'id': 1,
        'title': 'Cardiology',
        'type': 'video',
        'videoUrl': 'https://cdn.test/one.mp4',
      });

      expect(VideosSubjectsScreen.videoCount(subject), 1);
    });
  });

  group('AI Videos and Teacher\'s lessons', () {
    test('a lesson without a videoSource is an AI video', () {
      final lesson = StudentLessonModel.fromJson(_video(1));
      expect(lesson.videoSource, 'ai');
      expect(lesson.isTeacherLesson, isFalse);
      expect(VideoSection.ai.holds(lesson), isTrue);
      expect(VideoSection.teacher.holds(lesson), isFalse);
    });

    test('subjectsIn splits a chapter by section', () {
      final chapter = _chapter([
        _video(1),
        _video(2, source: 'teacher'),
        _video(3, source: 'ai'),
        _quiz(4),
      ]);

      expect(VideosSubjectsScreen.subjectsIn(chapter), hasLength(3));
      expect(
          VideosSubjectsScreen.subjectsIn(chapter, section: VideoSection.ai)
              .map((l) => l.id),
          [1, 3]);
      expect(
          VideosSubjectsScreen.subjectsIn(chapter,
                  section: VideoSection.teacher)
              .map((l) => l.id),
          [2]);
    });

    test('only sections with content are offered, and only their chapters',
        () {
      final cardio = _chapterNamed(1, 'Cardio', [_video(1)]);
      final neuro = _chapterNamed(2, 'Neuro', [_video(2, source: 'teacher')]);
      final quizzes = _chapterNamed(3, 'Quizzes only', [_quiz(3)]);
      final all = [cardio, neuro, quizzes];

      expect(VideosSubjectsScreen.sectionsWithContent(all),
          [VideoSection.ai, VideoSection.teacher]);
      expect(VideosSubjectsScreen.chaptersIn(all, VideoSection.ai), [cardio]);
      expect(
          VideosSubjectsScreen.chaptersIn(all, VideoSection.teacher), [neuro]);

      expect(VideosSubjectsScreen.sectionsWithContent([cardio, quizzes]),
          [VideoSection.ai]);
      expect(VideosSubjectsScreen.sectionsWithContent([neuro]),
          [VideoSection.teacher]);
      expect(VideosSubjectsScreen.sectionsWithContent([quizzes]), isEmpty);
    });
  });

  group('the video tab', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    testWidgets('both sections: a switch, AI Videos first', (tester) async {
      await _pump(
        tester,
        SelectionContentModel(chapters: [
          _chapterNamed(1, 'Cardio', [_video(1)]),
          _chapterNamed(2, 'Neuro', [_video(2, source: 'teacher')]),
        ]),
      );

      expect(find.text('AI Videos'), findsOneWidget);
      // "Videos" twice: the screen title, and the teacher's section in the
      // switch (the one with the school icon).
      expect(find.text('Videos'), findsNWidgets(2));
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Videos')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.school_outlined), findsOneWidget);
      expect(find.text('Video 1'), findsOneWidget);
      expect(find.text('Neuro'), findsNothing);

      await tester.tap(find.byIcon(Icons.school_outlined));
      await tester.pump();

      expect(find.text('Video 2'), findsOneWidget);
      expect(find.text('Neuro'), findsOneWidget);
      expect(find.text('Video 1'), findsNothing);
      expect(find.text('Cardio'), findsNothing);
    });

    testWidgets('only teacher lessons: no switch, the section is the screen',
        (tester) async {
      await _pump(
        tester,
        SelectionContentModel(chapters: [
          _chapterNamed(1, 'Cardio', [_quiz(1)]),
          _chapterNamed(2, 'Neuro', [_video(2, source: 'teacher')]),
        ]),
      );

      // The title names it; there is nothing to switch to.
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Videos')),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.school_outlined), findsNothing); // no switch
      expect(find.text('AI Videos'), findsNothing);
      expect(find.text('Video 2'), findsOneWidget);
      expect(find.text('Cardio'), findsNothing);
    });

    testWidgets('only AI videos: no switch', (tester) async {
      await _pump(
        tester,
        SelectionContentModel(chapters: [
          _chapterNamed(1, 'Cardio', [_video(1)]),
        ]),
      );

      expect(find.text('AI Videos'), findsOneWidget); // the title
      expect(find.text('Videos'), findsNothing);
      expect(find.byIcon(Icons.school_outlined), findsNothing); // no switch
      expect(find.text('Video 1'), findsOneWidget);
    });

    testWidgets('neither: an empty state, no sections', (tester) async {
      await _pump(
        tester,
        SelectionContentModel(chapters: [
          _chapterNamed(1, 'Cardio', [_quiz(1)]),
        ]),
      );

      expect(find.text('No videos yet'), findsOneWidget);
      expect(find.text('AI Videos'), findsNothing);
      expect(find.byIcon(Icons.school_outlined), findsNothing); // no switch
      expect(find.text('Cardio'), findsNothing);
    });

    testWidgets('a failed first load says so and offers a retry',
        (tester) async {
      await _pump(tester, null);

      expect(find.text("Couldn't load videos"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
    });
  });
}
