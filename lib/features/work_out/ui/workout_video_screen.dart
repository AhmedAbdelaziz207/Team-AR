import 'package:flutter/material.dart';
import 'package:team_ar/core/utils/safe_tr.dart';
import 'package:team_ar/features/workout_v2/widgets/universal_inline_video_player.dart';

class WorkoutVideoScreen extends StatelessWidget {
  const WorkoutVideoScreen({super.key, this.videoUrl, this.title});

  final String? videoUrl;
  final String? title;

  static const String _defaultVideoUrl =
      'https://youtu.be/_aHyBEPIXSs?si=1JH2Ox28Pfo_aXKx';

  @override
  Widget build(BuildContext context) {
    final effectiveUrl = (videoUrl != null && videoUrl!.trim().isNotEmpty)
        ? videoUrl!.trim()
        : _defaultVideoUrl;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: UniversalInlineVideoPlayer(
              videoUrl: effectiveUrl,
              exerciseName: title ??
                  safeTr(
                    'workout.workoutVideoDefault',
                    fallback: 'فيديو التمرين',
                    context: context,
                  ),
              isLightMode: false,
            ),
          ),
        ),
      ),
    );
  }
}
