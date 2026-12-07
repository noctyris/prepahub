import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api/parse.dart';
import 'notes_stats.dart';
import 'subject_colors.dart';

String _fmt(double? value) {
  if (value == null) return '—';
  return value
      .toStringAsFixed(2)
      .replaceAll(RegExp(r'\.?0+$'), '')
      .replaceAll('.', ',');
}

class NotesOverview extends StatefulWidget {
  final List<Semaine> semaines;
  final List<Note> extraNotes;
  final Map<String, int> subjectSeeds;
  final int histogramStep;

  const NotesOverview({
    super.key,
    required this.semaines,
    this.extraNotes = const [],
    this.subjectSeeds = const {},
    this.histogramStep = 4,
  });

  @override
  State<NotesOverview> createState() => _NotesOverviewState();
}

class _NotesOverviewState extends State<NotesOverview> {
  Map<String, double> _coefficients = const {};
  String? _subjectFilter;

  @override
  void initState() {
    super.initState();
    _loadCoefficients();
  }

  Future<void> _loadCoefficients() async {
    final coefficients = await SubjectCoefficientsStore.load();
    if (!mounted) return;
    setState(() => _coefficients = coefficients);
  }

  NotesAnalytics get _analytics =>
      NotesAnalytics(widget.semaines, widget.extraNotes);

  Color _subjectColor(String subject, ColorScheme cs) {
    final seed = widget.subjectSeeds[subject];
    return seed == null
        ? cs.primary
        : subjectPalette(seed, cs.brightness).accent;
  }

  Future<void> _editCoefficients() async {
    final analytics = _analytics;
    final result = await showDialog<Map<String, double>>(
      context: context,
      builder: (_) => _CoefficientDialog(
        subjects: analytics.subjects,
        coefficients: _coefficients,
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _coefficients = result);
    await SubjectCoefficientsStore.save(result);
  }

  Future<void> _simulate() async {
    await showDialog<void>(
      context: context,
      builder: (_) => _SimulatorDialog(
        analytics: _analytics,
        coefficients: _coefficients,
        initialSubject: _subjectFilter,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final analytics = _analytics;
    if (analytics.allNotes.isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final simple = analytics.simpleAverage();
    final weighted = analytics.weightedAverage(_coefficients) ?? simple;
    final filtered = _subjectFilter;
    final subjectColor = filtered == null
        ? cs.primary
        : _subjectColor(filtered, cs);
    final myBucket = gradeBucket(
      filtered == null ? weighted : analytics.simpleAverage(subject: filtered),
      step: widget.histogramStep,
    );

    final series = <_ChartSeries>[
      if (filtered == null)
        _ChartSeries(
          label: 'Toutes les matières',
          values: analytics.weeklySeries(),
          color: cs.primary,
          strong: true,
        ),
      if (filtered == null)
        for (final subject in analytics.subjects)
          _ChartSeries(
            label: subject,
            values: analytics.weeklySeries(subject: subject),
            color: _subjectColor(subject, cs),
          )
      else
        _ChartSeries(
          label: filtered,
          values: analytics.weeklySeries(subject: filtered),
          color: subjectColor,
          strong: true,
        ),
    ];

    final noteCount = analytics
        .distribution(subject: filtered, step: widget.histogramStep)
        .fold(0, (total, count) => total + count);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                cs.primaryContainer,
                Color.alphaBlend(
                  cs.tertiaryContainer.withValues(alpha: 0.35),
                  cs.surfaceContainerLow,
                ),
              ],
            ),
            border: Border.all(color: cs.primary.withValues(alpha: 0.16)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Moyenne pondérée',
                          style: tt.labelMedium?.copyWith(
                            color: cs.onPrimaryContainer.withValues(
                              alpha: 0.72,
                            ),
                            letterSpacing: 0.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              _fmt(weighted),
                              style: tt.displaySmall?.copyWith(
                                color: cs.onPrimaryContainer,
                                fontSize: 48,
                                height: 0.95,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '/20',
                              style: tt.labelLarge?.copyWith(
                                color: cs.onPrimaryContainer.withValues(
                                  alpha: 0.7,
                                ),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: 'Coefficients des matières',
                    style: IconButton.styleFrom(
                      backgroundColor: cs.surface.withValues(alpha: 0.55),
                      foregroundColor: cs.onSurface,
                      minimumSize: const Size(40, 40),
                      padding: EdgeInsets.zero,
                    ),
                    icon: const Icon(Icons.tune, size: 19),
                    onPressed: _editCoefficients,
                  ),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                    tooltip: 'Simuler une note',
                    style: IconButton.styleFrom(
                      backgroundColor: cs.surface.withValues(alpha: 0.55),
                      foregroundColor: cs.onSurface,
                      minimumSize: const Size(40, 40),
                      padding: EdgeInsets.zero,
                    ),
                    icon: const Icon(Icons.calculate_outlined, size: 19),
                    onPressed: _simulate,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _SummaryStat(
                      label: 'Brute',
                      value: _fmt(simple),
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 27,
                    color: cs.onPrimaryContainer.withValues(alpha: 0.14),
                  ),
                  Expanded(
                    child: _SummaryStat(
                      label: 'Notes',
                      value: '${analytics.allNotes.length}',
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 27,
                    color: cs.onPrimaryContainer.withValues(alpha: 0.14),
                  ),
                  Expanded(
                    child: _SummaryStat(
                      label: 'Matières',
                      value: '${analytics.subjects.length}',
                      color: cs.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 34,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.grid_view_rounded, size: 14),
                            SizedBox(width: 6),
                            Text('Toutes'),
                          ],
                        ),
                        visualDensity: VisualDensity.compact,
                        selectedColor: cs.surface,
                        selected: filtered == null,
                        onSelected: (_) =>
                            setState(() => _subjectFilter = null),
                      ),
                    ),
                    for (final subject in analytics.subjects)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  color: _subjectColor(subject, cs),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(subject),
                            ],
                          ),
                          visualDensity: VisualDensity.compact,
                          selectedColor: cs.surface,
                          selected: filtered == subject,
                          onSelected: (_) =>
                              setState(() => _subjectFilter = subject),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _OverviewCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionHeader(
                icon: Icons.bar_chart_rounded,
                accent: subjectColor,
                title: 'Répartition',
                subtitle: filtered == null
                    ? 'Tes notes par tranche de ${widget.histogramStep} '
                          'point${widget.histogramStep > 1 ? 's' : ''}'
                    : 'Tes notes en $filtered',
                trailing: _CountPill(
                  label: '$noteCount note${noteCount > 1 ? 's' : ''}',
                ),
              ),
              const SizedBox(height: 18),
              _DistributionChart(
                counts: analytics.distribution(
                  subject: filtered,
                  step: widget.histogramStep,
                ),
                step: widget.histogramStep,
                color: subjectColor,
                highlightBucket: myBucket,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _OverviewCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SectionHeader(
                icon: Icons.show_chart_rounded,
                accent: subjectColor,
                title: 'Évolution',
                subtitle: filtered == null
                    ? 'Moyenne par semaine'
                    : 'Moyenne en $filtered',
              ),
              const SizedBox(height: 14),
              _EvolutionChart(series: series, labels: analytics.weekLabels),
              if (series.length > 1) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 7,
                  runSpacing: 6,
                  children: [
                    for (final item in series)
                      _LegendPill(color: item.color, label: item.label),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SummaryStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: tt.labelSmall?.copyWith(color: color.withValues(alpha: 0.65)),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: tt.titleMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  final Widget child;

  const _OverviewCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        child: child,
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final Widget? trailing;

  const _SectionHeader({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, size: 20, color: accent),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: tt.titleSmall),
              const SizedBox(height: 1),
              Text(
                subtitle,
                style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

class _CountPill extends StatelessWidget {
  final String label;

  const _CountPill({required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: cs.onSurfaceVariant, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _LegendPill extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendPill({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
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
                ?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _CoefficientDialog extends StatefulWidget {
  final List<String> subjects;
  final Map<String, double> coefficients;

  const _CoefficientDialog({
    required this.subjects,
    required this.coefficients,
  });

  @override
  State<_CoefficientDialog> createState() => _CoefficientDialogState();
}

class _CoefficientDialogState extends State<_CoefficientDialog> {
  late final Map<String, TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final subject in widget.subjects)
        subject: TextEditingController(
          text: _fmt(widget.coefficients[subject] ?? 1),
        ),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    final result = <String, double>{};
    for (final entry in _controllers.entries) {
      final raw = entry.value.text.trim().replaceAll(',', '.');
      final value = double.tryParse(raw);
      result[entry.key] = value == null || value < 0
          ? 1
          : value.clamp(0.0, 20.0).toDouble();
    }
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Coefficients'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pondère chaque matière. Une valeur plus élevée lui donne plus '
              'de poids dans la moyenne.',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: widget.subjects.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final subject = widget.subjects[index];
                  return Row(
                    children: [
                      Expanded(child: Text(subject, style: tt.bodyMedium)),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 84,
                        child: TextField(
                          controller: _controllers[subject],
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            isDense: true,
                            suffixText: '×',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _save, child: const Text('Enregistrer')),
      ],
    );
  }
}

class _SimulatorDialog extends StatefulWidget {
  final NotesAnalytics analytics;
  final Map<String, double> coefficients;
  final String? initialSubject;

  const _SimulatorDialog({
    required this.analytics,
    required this.coefficients,
    this.initialSubject,
  });

  @override
  State<_SimulatorDialog> createState() => _SimulatorDialogState();
}

class _SimulatorDialogState extends State<_SimulatorDialog> {
  late String? _subject;
  late final TextEditingController _target;

  @override
  void initState() {
    super.initState();
    final subjects = widget.analytics.subjects;
    _subject =
        widget.initialSubject != null &&
            subjects.contains(widget.initialSubject)
        ? widget.initialSubject
        : (subjects.isEmpty ? null : subjects.first);
    final current =
        widget.analytics.weightedAverage(widget.coefficients) ??
        widget.analytics.simpleAverage() ??
        10;
    _target = TextEditingController(
      text: (current + 0.5).clamp(0.0, 20.0).toStringAsFixed(1),
    );
  }

  @override
  void dispose() {
    _target.dispose();
    super.dispose();
  }

  double? get _targetValue {
    final raw = _target.text.trim().replaceAll(',', '.');
    final value = double.tryParse(raw);
    if (value == null) return null;
    return value.clamp(0.0, 20.0).toDouble();
  }

  double? get _required {
    final subject = _subject;
    final target = _targetValue;
    if (subject == null || target == null) return null;
    return widget.analytics.requiredGrade(
      subject: subject,
      target: target,
      coefficients: widget.coefficients,
    );
  }

  String get _resultText {
    final subject = _subject;
    final target = _targetValue;
    final required = _required;
    if (subject == null) return 'Ajoute d’abord une note.';
    if (target == null) return 'Indique une moyenne cible entre 0 et 20.';
    if (required == null) return 'Calcul indisponible pour cette matière.';
    if (required <= 0) {
      return 'Objectif déjà atteint : même un 0 ne ferait pas passer sous '
          '${_fmt(target)}.';
    }
    if (required > 20) {
      return 'Impossible avec une seule note : il faudrait '
          '${_fmt(required)}/20, au-delà de 20.';
    }
    return 'Il te faudrait environ ${_fmt(required)}/20 à la prochaine note '
        'de $subject.';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final subjects = widget.analytics.subjects;
    final current = widget.analytics.weightedAverage(widget.coefficients);
    return AlertDialog(
      title: const Text('Simuler une note'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Moyenne pondérée actuelle : ${_fmt(current)}',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Matière',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _subject,
                  isExpanded: true,
                  isDense: true,
                  items: [
                    for (final subject in subjects)
                      DropdownMenuItem(value: subject, child: Text(subject)),
                  ],
                  onChanged: (value) => setState(() => _subject = value),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _target,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Moyenne visée',
                suffixText: '/20',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            Card.filled(
              margin: EdgeInsets.zero,
              color: cs.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  _resultText,
                  style: tt.bodyMedium?.copyWith(
                    color: cs.onSecondaryContainer,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    );
  }
}

class _DistributionChart extends StatelessWidget {
  final List<int> counts;
  final Color color;
  final int step;
  final int? highlightBucket;

  const _DistributionChart({
    required this.counts,
    required this.color,
    required this.step,
    this.highlightBucket,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    var maxCount = 0;
    for (final count in counts) {
      if (count > maxCount) maxCount = count;
    }
    final highlight = highlightBucket;
    // Au-delà de six tranches, les libellés de plage deviennent trop étroits :
    // on n'affiche plus que quelques bornes sur l'axe.
    final manyBuckets = counts.length > 6;
    final labelEvery = manyBuckets ? (counts.length / 5).ceil() : 1;
    final boundaries = <int>[
      for (var i = 0; i <= counts.length; i += labelEvery) i,
      if (counts.length % labelEvery != 0) counts.length,
    ];

    return SizedBox(
      height: manyBuckets ? 125 : 116,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < counts.length; i++)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: manyBuckets ? 1.5 : 4,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '${counts[i]}',
                            style: tt.labelSmall?.copyWith(
                              color: highlight == i
                                  ? cs.primary
                                  : cs.onSurfaceVariant,
                              fontWeight: highlight == i
                                  ? FontWeight.w800
                                  : null,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Container(
                            height: 72,
                            width: double.infinity,
                            alignment: Alignment.bottomCenter,
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(
                                alpha: 0.3,
                              ),
                              borderRadius: BorderRadius.circular(10),
                              border: highlight == i
                                  ? Border.all(
                                      color: color.withValues(alpha: 0.45),
                                    )
                                  : null,
                            ),
                            child: FractionallySizedBox(
                              heightFactor: counts[i] == 0 || maxCount == 0
                                  ? 0
                                  : 0.08 + 0.92 * counts[i] / maxCount,
                              child: Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      color,
                                      color.withValues(alpha: 0.55),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                          if (!manyBuckets) ...[
                            const SizedBox(height: 6),
                            Text(
                              '${i * step}–${(i + 1) * step}',
                              style: tt.labelSmall?.copyWith(
                                color: highlight == i
                                    ? cs.primary
                                    : cs.onSurfaceVariant,
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (manyBuckets) ...[
            const SizedBox(height: 5),
            SizedBox(
              height: 12,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final boundary in boundaries)
                    Align(
                      alignment: Alignment(boundary / counts.length * 2 - 1, 0),
                      child: Text(
                        '${boundary * step}',
                        style: tt.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontSize: 9,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChartSeries {
  final String label;
  final List<double?> values;
  final Color color;
  final bool strong;

  const _ChartSeries({
    required this.label,
    required this.values,
    required this.color,
    this.strong = false,
  });
}

class _EvolutionChart extends StatelessWidget {
  final List<_ChartSeries> series;
  final List<String> labels;

  const _EvolutionChart({required this.series, required this.labels});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    if (labels.length < 2) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(
          labels.isEmpty
              ? 'Pas encore de note à suivre.'
              : 'Une seule semaine notée pour le moment.',
          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
        ),
      );
    }
    return Semantics(
      label: 'Évolution des moyennes par semaine',
      child: SizedBox(
        height: 150,
        child: CustomPaint(
          painter: _EvolutionPainter(
            series: series,
            labels: labels,
            grid: cs.outlineVariant.withValues(alpha: 0.45),
            labelStyle:
                tt.labelSmall?.copyWith(
                  color: cs.onSurfaceVariant,
                  fontSize: 9,
                ) ??
                const TextStyle(fontSize: 9),
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _EvolutionPainter extends CustomPainter {
  final List<_ChartSeries> series;
  final List<String> labels;
  final Color grid;
  final TextStyle labelStyle;

  const _EvolutionPainter({
    required this.series,
    required this.labels,
    required this.grid,
    required this.labelStyle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const leftGutter = 25.0;
    const bottomGutter = 18.0;
    const topPadding = 8.0;
    final chartWidth = size.width - leftGutter;
    final chartHeight = size.height - bottomGutter - topPadding;
    if (chartWidth <= 0 || chartHeight <= 0 || labels.isEmpty) return;

    double yFor(double value) {
      final clamped = value.clamp(0.0, 20.0).toDouble();
      return topPadding + chartHeight * (1 - clamped / 20);
    }

    double xFor(int index) =>
        leftGutter +
        (labels.length == 1
            ? chartWidth / 2
            : chartWidth * index / (labels.length - 1));

    void drawText(String text, Offset center) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: labelStyle),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final x = (center.dx - painter.width / 2)
          .clamp(0.0, size.width - painter.width)
          .toDouble();
      painter.paint(canvas, Offset(x, center.dy - painter.height / 2));
    }

    final chartRect = Rect.fromLTWH(
      leftGutter,
      topPadding,
      chartWidth,
      chartHeight,
    );

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final value in const [0.0, 10.0, 20.0]) {
      final y = yFor(value);
      canvas.drawLine(Offset(leftGutter, y), Offset(size.width, y), gridPaint);
      drawText('${value.toInt()}', Offset(leftGutter / 2, y));
    }

    canvas.save();
    canvas.clipRect(chartRect.inflate(3));

    for (final item in series) {
      final points = <Offset>[];
      for (var i = 0; i < item.values.length && i < labels.length; i++) {
        final value = item.values[i];
        if (value == null) continue;
        points.add(Offset(xFor(i), yFor(value)));
      }
      if (points.isEmpty) continue;

      if (item.strong && points.length > 1) {
        final area = Path()
          ..moveTo(points.first.dx, yFor(0))
          ..lineTo(points.first.dx, points.first.dy);
        for (final point in points.skip(1)) {
          area.lineTo(point.dx, point.dy);
        }
        area
          ..lineTo(points.last.dx, yFor(0))
          ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                item.color.withValues(alpha: 0.2),
                item.color.withValues(alpha: 0.01),
              ],
            ).createShader(chartRect),
        );
      }

      final linePaint = Paint()
        ..color = item.color.withValues(alpha: item.strong ? 1 : 0.68)
        ..style = PaintingStyle.stroke
        ..strokeWidth = item.strong ? 2.5 : 1.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      final dotPaint = Paint()..color = item.color;

      final path = Path();
      for (var i = 0; i < points.length; i++) {
        if (i == 0) {
          path.moveTo(points[i].dx, points[i].dy);
        } else {
          path.lineTo(points[i].dx, points[i].dy);
        }
      }
      canvas.drawPath(path, linePaint);

      for (final point in points) {
        canvas.drawCircle(point, item.strong ? 2.7 : 1.9, dotPaint);
      }
      if (item.strong) {
        final last = points.last;
        canvas.drawCircle(
          last,
          6.5,
          Paint()..color = item.color.withValues(alpha: 0.14),
        );
        canvas.drawCircle(last, 3.4, dotPaint);
      }
    }

    canvas.restore();

    final labelY = size.height - bottomGutter / 2;
    drawText(labels.first, Offset(xFor(0), labelY));
    if (labels.length > 1) {
      drawText(labels.last, Offset(xFor(labels.length - 1), labelY));
    }
  }

  @override
  bool shouldRepaint(_EvolutionPainter oldDelegate) =>
      oldDelegate.series != series ||
      oldDelegate.labels != labels ||
      oldDelegate.grid != grid ||
      oldDelegate.labelStyle != labelStyle;
}
