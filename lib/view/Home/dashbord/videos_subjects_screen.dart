// lib/view/Home/dashbord/videos_subjects_screen.dart
//
// "Videos — learn anytime, at your own pace."
//
// The top of the video section, as the design draws it: the chapters as
// chips across the top, and the subjects under the chosen one as cards, each
// saying how many videos are inside it.
//
// The section is split in two: "AI Videos" and "Videos" (teacher's), told
// apart by each lesson's `videoSource`. A section is shown only when it has
// something in it. With both, a switch at the top picks one; with one, that
// one is the whole screen (no switch, its name in the title); with neither,
// an empty state.
//
// A subject is a lesson. A lesson used to be one video and is a container of
// them now, which is exactly what a card promising "8 Videos" needs.
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/refresh_on_visible.dart';
import '../../../models/selection_content_model.dart';
import '../../../repository/selection_content_provider.dart';
import '../../../widget/app_loading.dart';
import '../../../widget/app_refresh.dart';
import 'lesson_videos_screen.dart';

const Color _kBg = Color(0xFFEFF4E2);
const Color _kPrimary = Color(0xFF87986B);

/// The two halves of the video tab, in the order they are offered.
enum VideoSection {
  ai('AI Videos'),
  teacher('Videos');

  final String label;
  const VideoSection(this.label);

  bool holds(StudentLessonModel lesson) =>
      lesson.isTeacherLesson == (this == VideoSection.teacher);
}

class VideosSubjectsScreen extends StatefulWidget {
  const VideosSubjectsScreen({super.key});

  /// The lessons of a chapter that belong in the video section: videos and
  /// notes, never quizzes — those live in QBank. With [section], only that
  /// section's lessons.
  static List<StudentLessonModel> subjectsIn(
    StudentChapterModel chapter, {
    VideoSection? section,
  }) => chapter.lessons
      .where(
        (l) =>
            l.isWatchable &&
            l.videoParts.isNotEmpty &&
            (section == null || section.holds(l)),
      )
      .toList();

  /// The chapters that have at least one subject in [section]. A chapter
  /// with nothing in this section is not offered as a chip, so a section
  /// never opens on an empty subject.
  static List<StudentChapterModel> chaptersIn(
    List<StudentChapterModel> chapters,
    VideoSection section,
  ) => chapters
      .where((c) => subjectsIn(c, section: section).isNotEmpty)
      .toList();

  /// The sections that have something to show, in order. Empty when the
  /// course has no videos at all.
  static List<VideoSection> sectionsWithContent(
    List<StudentChapterModel> chapters,
  ) => VideoSection.values
      .where((s) => chaptersIn(chapters, s).isNotEmpty)
      .toList();

  /// How many videos a subject holds. One for a lesson the server still
  /// sends as a single video, which is what [videoParts] stands in.
  static int videoCount(StudentLessonModel lesson) => lesson.videoParts.length;

  @override
  State<VideosSubjectsScreen> createState() => _VideosSubjectsScreenState();
}

class _VideosSubjectsScreenState extends State<VideosSubjectsScreen>
    with RefreshOnVisible<VideosSubjectsScreen> {
  int _chapter = 0;
  String _query = '';

  /// The section the student picked. Null until they pick one; then the
  /// first section with content is shown.
  VideoSection? _picked;

  @override
  Future<void> onRefresh() async {
    if (!mounted) return;
    await context.read<SelectionContentProvider>().loadContent();
  }

  void _pickSection(VideoSection section) {
    setState(() {
      _picked = section;
      // Chapter indexes belong to the section's own chip list, and the
      // search box is cleared with it.
      _chapter = 0;
      _query = '';
    });
  }

  List<StudentLessonModel> _subjects(
    List<StudentChapterModel> chapters,
    VideoSection section,
  ) {
    if (chapters.isEmpty) return const [];
    final chapter = chapters[_chapter.clamp(0, chapters.length - 1)];
    final subjects = VideosSubjectsScreen.subjectsIn(chapter, section: section);

    if (_query.isEmpty) return subjects;
    return subjects
        .where((l) => l.title.toLowerCase().contains(_query))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final content = context.watch<SelectionContentProvider>();
    final allChapters =
        content.content?.chapters ?? const <StudentChapterModel>[];
    final sections = VideosSubjectsScreen.sectionsWithContent(allChapters);

    // The picked section while it still has content; otherwise the first
    // one that does (a refresh can empty the one the student was on).
    final VideoSection? section = sections.isEmpty
        ? null
        : (_picked != null && sections.contains(_picked))
        ? _picked
        : sections.first;

    final chapters = section == null
        ? const <StudentChapterModel>[]
        : VideosSubjectsScreen.chaptersIn(allChapters, section);
    final subjects = section == null
        ? const <StudentLessonModel>[]
        : _subjects(chapters, section);
    final selectedChapter = chapters.isEmpty
        ? 0
        : _chapter.clamp(0, chapters.length - 1);

    // Only one section: it is the whole screen, so it names it.
    final String title = sections.length == 1
        ? sections.single.label
        : 'Videos';

    final Widget body;
    if (content.isLoading && content.content == null) {
      body = const AppLoading();
    } else if (content.content == null && content.errorMessage != null) {
      // Nothing cached and the fetch failed. With a cached tree the cached
      // sections stay up instead.
      body = AppRefresh.fill(
        onRefresh: onRefresh,
        child: _VideosMessage(
          icon: Icons.wifi_off_rounded,
          title: "Couldn't load videos",
          message: content.errorMessage!,
          onRetry: onRefresh,
        ),
      );
    } else if (section == null) {
      body = AppRefresh.fill(
        onRefresh: onRefresh,
        child: const _VideosMessage(
          icon: Icons.video_library_outlined,
          title: 'No videos yet',
          message: 'Videos for your course will appear here. Check back soon.',
        ),
      );
    } else {
      body = AppRefresh(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 24.h),
          children: [
            if (sections.length > 1) ...[
              _SectionSwitch(
                sections: sections,
                selected: section,
                onSelected: _pickSection,
              ),
              SizedBox(height: 14.h),
            ],
            _SubjectSearch(
              // A new key per section clears the box when the section
              // changes, along with the query it filtered by.
              key: ValueKey(section),
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
            ),
            SizedBox(height: 18.h),
            Text(
              'Subjects',
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 10.h),
            SizedBox(
              height: 36.h,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: chapters.length,
                separatorBuilder: (_, _) => SizedBox(width: 8.w),
                itemBuilder: (context, i) => _ChapterChip(
                  title: chapters[i].title,
                  selected: i == selectedChapter,
                  onTap: () => setState(() => _chapter = i),
                ),
              ),
            ),
            SizedBox(height: 14.h),
            if (subjects.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 44.h),
                child: Text(
                  _query.isEmpty
                      ? 'No videos in this subject yet. Check back soon.'
                      : 'No subjects match "$_query".',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey.shade600,
                  ),
                ),
              )
            else
              for (final subject in subjects) ...[
                _SubjectCard(
                  subject: subject,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => LessonVideosScreen(lesson: subject),
                    ),
                  ),
                ),
                SizedBox(height: 10.h),
              ],
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kBg,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18.sp,
            color: Colors.black87,
          ),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 17.sp,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
            ),
            Text(
              'Learn anytime, at your own pace',
              style: TextStyle(fontSize: 11.5.sp, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
      body: body,
    );
  }
}

/// "AI Videos | Videos". Only built when both have content.
class _SectionSwitch extends StatelessWidget {
  final List<VideoSection> sections;
  final VideoSection selected;
  final ValueChanged<VideoSection> onSelected;

  const _SectionSwitch({
    required this.sections,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          for (final s in sections)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelected(s),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: EdgeInsets.symmetric(
                    vertical: 10.h,
                    horizontal: 6.w,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: s == selected ? _kPrimary : Colors.transparent,
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        s == VideoSection.ai
                            ? Icons.auto_awesome_rounded
                            : Icons.school_outlined,
                        size: 16.sp,
                        color: s == selected ? Colors.white : _kPrimary,
                      ),
                      SizedBox(width: 6.w),
                      Flexible(
                        child: Text(
                          s.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5.sp,
                            fontWeight: s == selected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: s == selected
                                ? Colors.white
                                : Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The whole screen when there is nothing to list: no videos in either
/// section, or the first load failed.
class _VideosMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Future<void> Function()? onRetry;

  const _VideosMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 24.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64.w,
              height: 64.w,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30.sp, color: _kPrimary),
            ),
            SizedBox(height: 14.h),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.w800,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.sp, color: Colors.grey.shade600),
            ),
            if (onRetry != null) ...[
              SizedBox(height: 16.h),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(foregroundColor: _kPrimary),
                child: Text(
                  'Try again',
                  style: TextStyle(
                    fontSize: 13.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SubjectSearch extends StatelessWidget {
  final ValueChanged<String> onChanged;

  const _SubjectSearch({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46.h,
      padding: EdgeInsets.symmetric(horizontal: 14.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 19.sp, color: Colors.grey.shade500),
          SizedBox(width: 9.w),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              style: TextStyle(fontSize: 13.sp, color: Colors.black87),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'Search videos',
                hintStyle: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.grey.shade500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChapterChip extends StatelessWidget {
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const _ChapterChip({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        decoration: BoxDecoration(
          color: selected ? _kPrimary : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(
            color: selected ? _kPrimary : Colors.grey.shade300,
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 12.5.sp,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? Colors.white : Colors.black87,
          ),
        ),
      ),
    );
  }
}

/// One subject: its name, how many videos are in it, and the way in.
class _SubjectCard extends StatelessWidget {
  final StudentLessonModel subject;
  final VoidCallback onTap;

  const _SubjectCard({required this.subject, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final count = VideosSubjectsScreen.videoCount(subject);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.fromLTRB(14.w, 13.h, 10.w, 13.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Row(
          children: [
            // The organ icon, which the admin uploads as the lesson's cover.
            // Clipped to the disc rather than fitted into it: the artwork is
            // square and the design's icon is round.
            Container(
              width: 44.w,
              height: 44.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                shape: BoxShape.circle,
              ),
              clipBehavior: Clip.antiAlias,
              child: subject.thumbnailUrl != null
                  ? Image.network(
                      subject.thumbnailUrl!,
                      fit: BoxFit.cover,
                      width: 44.w,
                      height: 44.w,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.play_circle_outline_rounded,
                        size: 21.sp,
                        color: _kPrimary,
                      ),
                    )
                  : Icon(
                      Icons.play_circle_outline_rounded,
                      size: 21.sp,
                      color: _kPrimary,
                    ),
            ),
            SizedBox(width: 13.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.sp,
                      height: 1.3,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(height: 3.h),
                  // Just the count. The design marks nothing else here —
                  // what is open and what is not is on each row inside.
                  Text(
                    '$count ${count == 1 ? 'video' : 'videos'}',
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 22.sp,
              color: Colors.grey.shade500,
            ),
          ],
        ),
      ),
    );
  }
}
