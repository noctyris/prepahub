import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'api/parse.dart';
import 'notes_stats.dart';

String _fmtNumber(double? value) {
  if (value == null) return '—';
  return value
      .toStringAsFixed(2)
      .replaceAll(RegExp(r'\.?0+$'), '')
      .replaceAll('.', ',');
}

String _fmtSigned(double value) {
  final sign = value >= 0 ? '+' : '−';
  return '$sign${_fmtNumber(value.abs())}';
}

String _rankLabel(int rank) => rank == 1 ? '1er' : '${rank}e';

Future<void> showGradeDetail(
  BuildContext context, {
  required Note note,
  bool showNormalDistribution = true,
  String? weekLabel,
  String? weekDates,
  Color? accent,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => GradeDetailSheet(
      note: note,
      showNormalDistribution: showNormalDistribution,
      weekLabel: weekLabel,
      weekDates: weekDates,
      accent: accent,
    ),
  );
}

class GradeDetailSheet extends StatelessWidget {
  final Note note;
  final bool showNormalDistribution;
  final String? weekLabel;
  final String? weekDates;
  final Color? accent;

  const GradeDetailSheet({
    super.key,
    required this.note,
    this.showNormalDistribution = true,
    this.weekLabel,
    this.weekDates,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final stats = noteNormalStats(note);
    final subject = note.matiere.trim().isEmpty ? 'Note' : note.matiere;
    final subjectAccent = accent ?? cs.primary;
    final gradeColor = stats == null || stats.ecart >= 0
        ? cs.primary
        : cs.error;
    final period = [
      if (weekLabel != null && weekLabel!.isNotEmpty) weekLabel!,
      if (weekDates != null && weekDates!.isNotEmpty) weekDates!,
    ].join(' · ');

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SubjectMark(subject: subject, color: subjectAccent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(subject, style: tt.titleLarge),
                          if (note.professeur.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                note.professeur,
                                style: tt.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          if (period.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 7),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.calendar_today_outlined,
                                    size: 13,
                                    color: cs.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      period,
                                      style: tt.labelSmall?.copyWith(
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    _GradeMark(
                      value: note.note,
                      color: gradeColor,
                      container: gradeColor.withValues(alpha: 0.12),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        label: 'Rang',
                        value: note.rang.rang == null
                            ? '—'
                            : _rankLabel(note.rang.rang!),
                        hint: note.rang.total == null
                            ? null
                            : 'sur ${note.rang.total}',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatCard(
                        label: 'Moyenne',
                        value: _fmtNumber(stats?.moyenne),
                        hint: 'de la classe',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StatCard(
                        label: 'Écart type',
                        value: _fmtNumber(stats?.ecartType),
                        hint: 'σ',
                      ),
                    ),
                  ],
                ),
                if (showNormalDistribution) ...[
                  const SizedBox(height: 16),
                  if (stats != null)
                    _DistributionPanel(
                      note: note,
                      stats: stats,
                      accent: subjectAccent,
                    )
                  else if (note.note != null)
                    _MissingDistribution(accent: subjectAccent),
                ],
                const SizedBox(height: 20),
                FilledButton.tonal(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Fermer'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SubjectMark extends StatelessWidget {
  final String subject;
  final Color color;

  const _SubjectMark({required this.subject, required this.color});

  @override
  Widget build(BuildContext context) {
    final initial = subject.trim().isEmpty
        ? '?'
        : subject.trim().substring(0, 1).toUpperCase();
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(16),
      ),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(color: color, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _GradeMark extends StatelessWidget {
  final double? value;
  final Color color;
  final Color container;

  const _GradeMark({
    required this.value,
    required this.color,
    required this.container,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
      decoration: BoxDecoration(
        color: container,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            _fmtNumber(value),
            style: tt.headlineMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          const SizedBox(width: 3),
          Text(
            '/20',
            style: tt.labelSmall?.copyWith(
              color: color.withValues(alpha: 0.8),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final String? hint;

  const _StatCard({required this.label, required this.value, this.hint});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 5),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (hint != null) ...[
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    hint!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _DistributionPanel extends StatelessWidget {
  final Note note;
  final ({double moyenne, double ecartType, double ecart, double z}) stats;
  final Color accent;

  const _DistributionPanel({
    required this.note,
    required this.stats,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.multiline_chart_rounded, size: 20, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Ta place dans la classe', style: tt.titleSmall),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '${_fmtSigned(stats.z)} σ',
                  style: tt.labelSmall?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            'Distribution estimée avec la moyenne et l’écart type de cette '
            'note.',
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          NormalDistributionChart(
            mean: stats.moyenne,
            standardDeviation: stats.ecartType,
            value: note.note ?? stats.moyenne,
            color: accent,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 5,
            children: [
              _LegendItem(
                color: cs.outline,
                label: 'Moyenne ${_fmtNumber(stats.moyenne)}',
              ),
              _LegendItem(
                color: accent,
                label: 'Ta note ${_fmtNumber(note.note)}',
              ),
              _LegendItem(
                color: cs.onSurfaceVariant,
                label: 'σ ${_fmtNumber(stats.ecartType)}',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MissingDistribution extends StatelessWidget {
  final Color accent;

  const _MissingDistribution({required this.accent});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 18, color: accent),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              'La classe n’a pas fourni de moyenne ou d’écart type pour cette '
              'note.',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class NormalDistributionChart extends StatelessWidget {
  final double mean;
  final double standardDeviation;
  final double value;
  final Color color;

  const NormalDistributionChart({
    super.key,
    required this.mean,
    required this.standardDeviation,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final z = standardDeviation > 0 ? (value - mean) / standardDeviation : 0.0;
    return Semantics(
      label:
          'Distribution de la classe sur 20, moyenne ${_fmtNumber(mean)}, '
          'écart type ${_fmtNumber(standardDeviation)}, note '
          '${_fmtNumber(value)}, soit ${_fmtSigned(z)} écart type.',
      child: SizedBox(
        height: 132,
        child: CustomPaint(
          painter: _NormalDistributionPainter(
            mean: mean,
            standardDeviation: standardDeviation,
            value: value,
            color: color,
            labelColor: cs.onSurfaceVariant,
            gridColor: cs.outlineVariant,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _NormalDistributionPainter extends CustomPainter {
  final double mean;
  final double standardDeviation;
  final double value;
  final Color color;
  final Color labelColor;
  final Color gridColor;

  const _NormalDistributionPainter({
    required this.mean,
    required this.standardDeviation,
    required this.value,
    required this.color,
    required this.labelColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (!standardDeviation.isFinite || standardDeviation <= 0) return;
    const left = 8.0;
    const right = 8.0;
    const top = 27.0;
    const bottom = 23.0;
    final chartWidth = size.width - left - right;
    final chartHeight = size.height - top - bottom;
    if (chartWidth <= 0 || chartHeight <= 0) return;

    // L'axe reste calé sur la notation française : 0 à 20.
    const minGrade = 0.0;
    const maxGrade = 20.0;
    final grade = value.isFinite ? value.clamp(minGrade, maxGrade) : mean;
    final meanGrade = mean.clamp(minGrade, maxGrade);

    double xForGrade(double gradeValue) =>
        left + chartWidth * (gradeValue - minGrade) / (maxGrade - minGrade);
    double yForGrade(double gradeValue) {
      final zValue = (gradeValue - mean) / standardDeviation;
      return top + chartHeight * (1 - math.exp(-0.5 * zValue * zValue));
    }

    final baseline = top + chartHeight;

    Path curveTo(double endGrade) {
      final path = Path();
      for (var i = 0; i <= 160; i++) {
        final pointGrade = minGrade + (endGrade - minGrade) * i / 160;
        final point = Offset(xForGrade(pointGrade), yForGrade(pointGrade));
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      return path;
    }

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.25)
      ..strokeWidth = 1;
    for (var tick = 0; tick <= 20; tick += 5) {
      final x = xForGrade(tick.toDouble());
      canvas.drawLine(Offset(x, top), Offset(x, baseline), gridPaint);
    }

    final meanX = xForGrade(meanGrade);
    canvas.drawLine(
      Offset(meanX, top),
      Offset(meanX, baseline),
      Paint()
        ..color = gridColor.withValues(alpha: 0.8)
        ..strokeWidth = 1,
    );

    final fullCurve = curveTo(maxGrade);
    final fullFill = Path.from(fullCurve)
      ..lineTo(xForGrade(maxGrade), baseline)
      ..lineTo(xForGrade(minGrade), baseline)
      ..close();
    canvas.drawPath(
      fullFill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.14),
            color.withValues(alpha: 0.01),
          ],
        ).createShader(Rect.fromLTWH(left, top, chartWidth, chartHeight)),
    );

    final leftCurve = curveTo(grade);
    final leftFill = Path.from(leftCurve)
      ..lineTo(xForGrade(grade), baseline)
      ..lineTo(xForGrade(minGrade), baseline)
      ..close();
    canvas.drawPath(leftFill, Paint()..color = color.withValues(alpha: 0.17));

    canvas.drawPath(
      fullCurve,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawLine(
      Offset(left, baseline),
      Offset(size.width - right, baseline),
      Paint()
        ..color = gridColor.withValues(alpha: 0.7)
        ..strokeWidth = 1,
    );

    final markerX = xForGrade(grade);
    canvas.drawLine(
      Offset(markerX, top),
      Offset(markerX, baseline),
      Paint()
        ..color = color
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(
      Offset(markerX, yForGrade(grade)),
      3.2,
      Paint()..color = color,
    );

    final labelStyle = TextStyle(
      fontSize: 9,
      fontWeight: FontWeight.w600,
      color: labelColor,
    );
    void drawText(
      String text,
      Offset center, {
      Color? background,
      Color? foreground,
      double verticalOffset = 0,
    }) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: labelStyle.copyWith(color: foreground ?? labelColor),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final x = (center.dx - painter.width / 2)
          .clamp(left, size.width - right - painter.width)
          .toDouble();
      if (background != null) {
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            x - 5,
            center.dy - painter.height / 2 - 2 + verticalOffset,
            painter.width + 10,
            painter.height + 4,
          ),
          const Radius.circular(6),
        );
        canvas.drawRRect(rect, Paint()..color = background);
      }
      painter.paint(
        canvas,
        Offset(x, center.dy - painter.height / 2 + verticalOffset),
      );
    }

    final axisY = baseline + 12;
    for (var tick = 0; tick <= 20; tick += 5) {
      drawText('$tick', Offset(xForGrade(tick.toDouble()), axisY));
    }

    final markerLabelColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black;
    drawText(
      _fmtNumber(value),
      Offset(markerX, 9),
      background: color,
      foreground: markerLabelColor,
    );
  }

  @override
  bool shouldRepaint(covariant _NormalDistributionPainter oldDelegate) =>
      oldDelegate.mean != mean ||
      oldDelegate.standardDeviation != standardDeviation ||
      oldDelegate.value != value ||
      oldDelegate.color != color ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.gridColor != gridColor;
}
