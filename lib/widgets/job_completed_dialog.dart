import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_strings.dart';
import '../theme/app_theme.dart';

/// Celebratory dialog shown when a technician submits a mandatory work report.
/// Adapts between `completed` ("Job Completed!" + confetti) and `in_progress`
/// ("Shift Report Saved!" + teal/gold sparkle burst) with pulse ring + elastic pop.
class JobCompletedDialog extends StatefulWidget {
  const JobCompletedDialog({
    super.key,
    required this.jobCode,
    this.isCompleted = true,
  });

  final String jobCode;
  final bool isCompleted;

  @override
  State<JobCompletedDialog> createState() => _JobCompletedDialogState();
}

class _JobCompletedDialogState extends State<JobCompletedDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _iconScale;
  late final Animation<double> _ringScale;
  late final Animation<double> _ringOpacity;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    _iconScale = Tween<double>(begin: 0.42, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.55, curve: Curves.elasticOut),
      ),
    );
    _ringScale = Tween<double>(begin: 0.72, end: 1.65).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.65, curve: Curves.easeOutCubic),
      ),
    );
    _ringOpacity = Tween<double>(begin: 0.55, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.10, 0.65, curve: Curves.easeOut),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _controller.value = 1.0;
    } else {
      HapticFeedback.mediumImpact();
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final completed = widget.isCompleted;
    final accentColor = completed ? AppColors.success : AppColors.secondary;
    final accentContainer = completed
        ? AppColors.successContainer
        : AppColors.secondary.withValues(alpha: 0.16);
    final burstColors = completed
        ? <Color>[
            AppColors.secondary,
            AppColors.success,
            const Color(0xFFF5B73B),
            AppColors.neutral,
          ]
        : <Color>[
            AppColors.secondary,
            const Color(0xFF0F766E),
            const Color(0xFFF5B73B),
            AppColors.neutral,
          ];

    return AlertDialog(
      key: const Key('job-completed-dialog'),
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.surface),
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 18, 24, 16),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RepaintBoundary(
            child: SizedBox(
              height: 118,
              width: 228,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (context, _) => CustomPaint(
                      size: const Size(228, 118),
                      painter: _ConfettiBurstPainter(
                        progress: _controller.value,
                        colors: burstColors,
                        sparkleMode: !completed,
                      ),
                    ),
                  ),
                  FadeTransition(
                    opacity: _ringOpacity,
                    child: ScaleTransition(
                      scale: _ringScale,
                      child: Container(
                        width: 68,
                        height: 68,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: accentColor, width: 3.0),
                        ),
                      ),
                    ),
                  ),
                  ScaleTransition(
                    scale: _iconScale,
                    child: Container(
                      width: 66,
                      height: 66,
                      decoration: BoxDecoration(
                        color: accentContainer,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        completed
                            ? Icons.celebration_rounded
                            : Icons.rocket_launch_rounded,
                        color: accentColor,
                        size: 34,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            completed
                ? AppStrings.t(
                    'Job Completed!',
                    'ยินดีด้วย! จบงานเรียบร้อยแล้ว',
                    'Tahniah! Kerja Selesai',
                  )
                : AppStrings.t(
                    'Shift Report Saved!',
                    'บันทึกรายงานประจำรอบแล้ว!',
                    'Laporan Syif Disimpan!',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.neutral,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            completed
                ? AppStrings.t(
                    '${widget.jobCode} is completed and your work report has been submitted. Great work!',
                    'งาน ${widget.jobCode} เสร็จสมบูรณ์และส่งรายงานเรียบร้อยแล้ว เก่งมากครับ!',
                    '${widget.jobCode} telah selesai dan laporan kerja dihantar. Syabas!',
                  )
                : AppStrings.t(
                    'Great work today on ${widget.jobCode}! This job stays In Progress and is ready for your next shift.',
                    'ขอบคุณสำหรับวันนี้! บันทึกรายงาน ${widget.jobCode} เรียบร้อยแล้ว งานยังคงสถานะกำลังทำ พร้อมลุยต่อในรอบถัดไป',
                    'Kerja hebat hari ini untuk ${widget.jobCode}! Kerja ini kekal Sedang Berjalan untuk syif seterusnya.',
                  ),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('job-completed-ok-button'),
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.neutral,
              foregroundColor: AppColors.onNeutral,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            child: Text(
              completed
                  ? AppStrings.t('Great!', 'เยี่ยมเลย', 'Bagus!')
                  : AppStrings.t('Got It', 'รับทราบ', 'Faham'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

class _ConfettiBurstPainter extends CustomPainter {
  const _ConfettiBurstPainter({
    required this.progress,
    required this.colors,
    this.sparkleMode = false,
  });

  final double progress;
  final List<Color> colors;
  final bool sparkleMode;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final ease = Curves.easeOutCubic.transform(progress);
    final opacity = progress < 0.65
        ? 1.0
        : (1.0 - (progress - 0.65) / 0.35).clamp(0.0, 1.0);
    if (opacity <= 0.0) return;

    final paint = Paint()..style = PaintingStyle.fill;
    const count = 28;
    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2 + (i.isEven ? 0.14 : -0.11);
      final radius = (32.0 + (i % 4) * 18.0) * ease;
      final gravityY = (sparkleMode ? 8.0 : 18.0) * progress * progress;
      final dx = center.dx + math.cos(angle) * radius;
      final dy = center.dy + math.sin(angle) * radius * 0.72 + gravityY;

      paint.color = colors[i % colors.length].withValues(alpha: opacity * 0.9);
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate(angle + progress * (sparkleMode ? 2.0 : 3.4));
      if (sparkleMode || i % 3 == 0) {
        canvas.drawCircle(Offset.zero, sparkleMode && i.isEven ? 3.2 : 2.6, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-3.8, -2.0, 7.6, 4.0),
            const Radius.circular(1.2),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiBurstPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.sparkleMode != sparkleMode;
}
