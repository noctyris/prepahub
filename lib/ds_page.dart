import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'api/parse.dart';
import 'grade_detail.dart';
import 'notes_stats.dart';
import 'notes_store.dart';
import 'subject_colors.dart';
import 'subjects.dart';

String _fmt(double? value) {
  if (value == null) return '—';
  return value
      .toStringAsFixed(2)
      .replaceAll(RegExp(r'\.?0+$'), '')
      .replaceAll('.', ',');
}

String _rankLabel(int rank) => rank == 1 ? '1er' : '${rank}e';

enum _DsAction { edit, delete }

/// Page réservée aux DS : saisie des notes et des données de classement,
/// distribution de la classe et estimation du rang.
class DsPage extends StatefulWidget {
  final List<String> subjects;
  final Map<String, int> subjectSeeds;

  const DsPage({
    super.key,
    this.subjects = const [],
    this.subjectSeeds = const {},
  });

  @override
  State<DsPage> createState() => _DsPageState();
}

class _DsPageState extends State<DsPage> {
  List<Note>? _allNotes;

  List<Note> get _dsNotes => [
    for (final note in _allNotes ?? const <Note>[])
      if (note.ds) note,
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final notes = await NotesStore.loadLocalNotes();
    if (!mounted) return;
    setState(() => _allNotes = notes);
  }

  Future<void> _persist(List<Note> notes) async {
    setState(() => _allNotes = notes);
    await NotesStore.saveLocalNotes(notes);
  }

  List<String> _subjectOptions() {
    final values = <String>{
      for (final subject in widget.subjects)
        if (canonicalSubject(subject).isNotEmpty) canonicalSubject(subject),
      for (final note in _dsNotes)
        if (canonicalSubject(note.matiere).isNotEmpty)
          canonicalSubject(note.matiere),
    }.toList();
    values.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return values;
  }

  bool _same(Note a, Note b) =>
      a.id != null && b.id != null ? a.id == b.id : identical(a, b);

  Color _accentFor(String matiere, ColorScheme cs) {
    final seed = widget.subjectSeeds[canonicalSubject(matiere)];
    return seed == null
        ? cs.primary
        : subjectPalette(seed, cs.brightness).accent;
  }

  Future<void> _add() async {
    final current = _allNotes;
    if (current == null) return;
    final note = await showDsGradeDialog(context, subjects: _subjectOptions());
    if (note == null || !mounted) return;
    await _persist([...current, note]);
  }

  Future<void> _edit(Note note) async {
    final current = _allNotes;
    if (current == null) return;
    final updated = await showDsGradeDialog(
      context,
      subjects: _subjectOptions(),
      initial: note,
    );
    if (updated == null || !mounted) return;
    await _persist([
      for (final item in current)
        if (_same(item, note)) updated else item,
    ]);
  }

  Future<void> _delete(Note note) async {
    final current = _allNotes;
    if (current == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce DS ?'),
        content: Text('${note.matiere} · ${_fmt(note.note)}/20'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _persist([
      for (final item in current)
        if (!_same(item, note)) item,
    ]);
  }

  Future<void> _openDetail(Note note) async {
    final cs = Theme.of(context).colorScheme;
    final action = await showModalBottomSheet<_DsAction>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) =>
          _DsDetailSheet(note: note, accent: _accentFor(note.matiere, cs)),
    );
    if (!mounted || action == null) return;
    switch (action) {
      case _DsAction.edit:
        await _edit(note);
      case _DsAction.delete:
        await _delete(note);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notes = _dsNotes;
    final ordered = notes.reversed.toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _allNotes == null ? null : () => unawaited(_add()),
        icon: const Icon(Icons.add),
        label: const Text('Ajouter un DS'),
      ),
      body: CustomScrollView(
        slivers: [
          const SliverAppBar.large(title: Text('DS')),
          if (_allNotes == null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (notes.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _EmptyDs(onAdd: () => unawaited(_add())),
            )
          else ...[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverToBoxAdapter(child: _DsSummary(notes: notes)),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              sliver: SliverList.separated(
                itemCount: ordered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final note = ordered[index];
                  return _DsTile(
                    note: note,
                    accent: _accentFor(
                      note.matiere,
                      Theme.of(context).colorScheme,
                    ),
                    onTap: () => unawaited(_openDetail(note)),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyDs extends StatelessWidget {
  final VoidCallback onAdd;

  const _EmptyDs({required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 0, 32, 80),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                Icons.assignment_outlined,
                size: 34,
                color: cs.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 18),
            Text('Aucun DS enregistré', style: tt.titleLarge),
            const SizedBox(height: 8),
            Text(
              'Saisis tes notes de DS et les données de classe pour suivre '
              'ta progression et estimer ton rang.',
              textAlign: TextAlign.center,
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un DS'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DsSummary extends StatelessWidget {
  final List<Note> notes;

  const _DsSummary({required this.notes});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final values = [
      for (final note in notes)
        if (note.note != null) note.note!,
    ];
    final average = values.isEmpty
        ? null
        : values.reduce((a, b) => a + b) / values.length;
    final best = values.isEmpty ? null : values.reduce((a, b) => a > b ? a : b);
    final ranked = notes.where((note) => estimatedDsRank(note) != null).length;

    return Container(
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
                      'Moyenne aux DS',
                      style: tt.labelMedium?.copyWith(
                        color: cs.onPrimaryContainer.withValues(alpha: 0.72),
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          _fmt(average),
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
                            color: cs.onPrimaryContainer.withValues(alpha: 0.7),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: cs.surface.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Icons.assignment_outlined,
                  color: cs.onPrimaryContainer,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _SummaryStat(
                  label: 'DS',
                  value: '${notes.length}',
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
                  label: 'Meilleure',
                  value: _fmt(best),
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
                  label: 'Rangs estimés',
                  value: '$ranked',
                  color: cs.onPrimaryContainer,
                ),
              ),
            ],
          ),
        ],
      ),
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

class _DsTile extends StatelessWidget {
  final Note note;
  final Color accent;
  final VoidCallback onTap;

  const _DsTile({
    required this.note,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final initial = note.matiere.trim().isEmpty
        ? '?'
        : note.matiere.trim().substring(0, 1).toUpperCase();
    final mode = dsStatsMode(note);
    final rank = estimatedDsRank(note);
    final stats = switch (mode) {
      DsStatsMode.meanStd => [
        'Moy. ${_fmt(note.moyenne)}',
        'σ ${_fmt(note.ecartType)}',
      ],
      DsStatsMode.meanQuartiles => [
        'Q1 ${_fmt(note.q1)}',
        'Méd. ${_fmt(note.median)}',
        'Q3 ${_fmt(note.q3)}',
      ],
      DsStatsMode.none => const <String>[],
    };
    final teacher = note.professeur.trim();

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  initial,
                  style: tt.titleMedium?.copyWith(
                    color: accent,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(note.matiere, style: tt.titleSmall),
                    if (teacher.isNotEmpty)
                      Text(
                        teacher,
                        style: tt.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        for (final label in stats) _Pill(label: label),
                        if (rank != null)
                          _Pill(
                            label: '≈ ${_rankLabel(rank)} / ${note.effectif}',
                            color: accent,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
                decoration: BoxDecoration(
                  color: cs.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _fmt(note.note),
                      style: tt.titleMedium?.copyWith(
                        color: cs.onPrimaryContainer,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '/20',
                      style: tt.labelSmall?.copyWith(
                        color: cs.onPrimaryContainer.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(width: 1),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: cs.onPrimaryContainer.withValues(alpha: 0.7),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String label;
  final Color? color;

  const _Pill({required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tint = color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint == null
            ? cs.surfaceContainerHighest.withValues(alpha: 0.55)
            : tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: tint == null
              ? cs.outlineVariant.withValues(alpha: 0.45)
              : tint.withValues(alpha: 0.3),
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: tint ?? cs.onSurfaceVariant,
          fontWeight: tint == null ? FontWeight.w500 : FontWeight.w700,
        ),
      ),
    );
  }
}

class _DsDetailSheet extends StatelessWidget {
  final Note note;
  final Color accent;

  const _DsDetailSheet({required this.note, required this.accent});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final mode = dsStatsMode(note);
    final rank = estimatedDsRank(note);
    final percentile = notePercentile(note);
    final subject = note.matiere.trim().isEmpty ? 'DS' : note.matiere;
    final teacher = note.professeur.trim();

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
                    _SubjectMark(subject: subject, color: accent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(subject, style: tt.titleLarge),
                          if (teacher.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                teacher,
                                style: tt.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.only(top: 7),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.assignment_outlined,
                                  size: 13,
                                  color: cs.onSurfaceVariant,
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    'DS · note saisie à la main',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                    _GradeBadge(value: note.note),
                  ],
                ),
                const SizedBox(height: 20),
                if (mode == DsStatsMode.none)
                  _NoStatsHint(accent: accent)
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: 'Rang estimé',
                          value: rank == null ? '—' : _rankLabel(rank),
                          hint: rank == null
                              ? 'effectif ?'
                              : 'sur ${note.effectif}',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _StatCard(
                          label: 'Moyenne',
                          value: _fmt(note.moyenne),
                          hint: 'classe',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: mode == DsStatsMode.meanQuartiles
                            ? _StatCard(
                                label: 'Médiane',
                                value: _fmt(note.median),
                                hint:
                                    'Q1 ${_fmt(note.q1)} · Q3 ${_fmt(note.q3)}',
                              )
                            : _StatCard(
                                label: 'Écart type',
                                value: _fmt(note.ecartType),
                                hint: 'σ',
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _ClassDistribution(
                    note: note,
                    mode: mode,
                    percentile: percentile,
                    accent: accent,
                  ),
                  if (note.effectif == null) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 16,
                          color: accent,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Renseigne l’effectif de la classe pour estimer '
                            'ton rang.',
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () => Navigator.pop(context, _DsAction.edit),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Modifier'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: cs.error,
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        onPressed: () =>
                            Navigator.pop(context, _DsAction.delete),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Supprimer'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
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

class _GradeBadge extends StatelessWidget {
  final double? value;

  const _GradeBadge({required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
      decoration: BoxDecoration(
        color: cs.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            _fmt(value),
            style: tt.headlineMedium?.copyWith(
              color: cs.primary,
              fontWeight: FontWeight.w800,
              height: 1,
            ),
          ),
          const SizedBox(width: 3),
          Text(
            '/20',
            style: tt.labelSmall?.copyWith(
              color: cs.primary.withValues(alpha: 0.8),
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

class _NoStatsHint extends StatelessWidget {
  final Color accent;

  const _NoStatsHint({required this.accent});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 19, color: accent),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Aucune donnée de classe', style: tt.titleSmall),
                const SizedBox(height: 3),
                Text(
                  'La distribution et le rang estimé restent masqués. Modifie '
                  'le DS pour ajouter une moyenne et un écart type, ou des '
                  'quartiles.',
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassDistribution extends StatelessWidget {
  final Note note;
  final DsStatsMode mode;
  final double? percentile;
  final Color accent;

  const _ClassDistribution({
    required this.note,
    required this.mode,
    required this.percentile,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final below = percentile == null ? null : (percentile! * 100).round();
    final value = note.note ?? note.moyenne ?? 0;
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
                child: Text('Distribution de la classe', style: tt.titleSmall),
              ),
              if (below != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    'devant $below %',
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
            mode == DsStatsMode.meanStd
                ? 'Estimation à partir de la moyenne et de l’écart type du DS.'
                : 'Estimation à partir de la moyenne et des quartiles du DS.',
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          if (mode == DsStatsMode.meanStd)
            NormalDistributionChart(
              mean: note.moyenne!,
              standardDeviation: note.ecartType!,
              value: value,
              color: accent,
            )
          else
            _QuartileDistributionChart(
              value: value,
              mean: note.moyenne ?? note.median ?? 10,
              q1: note.q1!,
              median: note.median!,
              q3: note.q3!,
              color: accent,
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            runSpacing: 5,
            children: [
              _LegendItem(
                color: cs.outline,
                label: 'Moyenne ${_fmt(note.moyenne)}',
              ),
              _LegendItem(color: accent, label: 'Ta note ${_fmt(note.note)}'),
              if (mode == DsStatsMode.meanStd)
                _LegendItem(
                  color: cs.onSurfaceVariant,
                  label: 'σ ${_fmt(note.ecartType)}',
                )
              else ...[
                _LegendItem(
                  color: cs.onSurfaceVariant,
                  label: 'Q1 ${_fmt(note.q1)}',
                ),
                _LegendItem(
                  color: cs.onSurfaceVariant,
                  label: 'Méd. ${_fmt(note.median)}',
                ),
                _LegendItem(
                  color: cs.onSurfaceVariant,
                  label: 'Q3 ${_fmt(note.q3)}',
                ),
              ],
            ],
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

class _QuartileDistributionChart extends StatelessWidget {
  final double value;
  final double mean;
  final double q1;
  final double median;
  final double q3;
  final Color color;

  const _QuartileDistributionChart({
    required this.value,
    required this.mean,
    required this.q1,
    required this.median,
    required this.q3,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      label:
          'Distribution de la classe selon les quartiles, Q1 ${_fmt(q1)}, '
          'médiane ${_fmt(median)}, Q3 ${_fmt(q3)}, note ${_fmt(value)}.',
      child: SizedBox(
        height: 132,
        child: CustomPaint(
          painter: _QuartileDistributionPainter(
            value: value,
            mean: mean,
            q1: q1,
            median: median,
            q3: q3,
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

class _QuartileDistributionPainter extends CustomPainter {
  final double value;
  final double mean;
  final double q1;
  final double median;
  final double q3;
  final Color color;
  final Color labelColor;
  final Color gridColor;

  const _QuartileDistributionPainter({
    required this.value,
    required this.mean,
    required this.q1,
    required this.median,
    required this.q3,
    required this.color,
    required this.labelColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const left = 8.0;
    const right = 8.0;
    const top = 27.0;
    const bottom = 23.0;
    final chartWidth = size.width - left - right;
    final chartHeight = size.height - top - bottom;
    if (chartWidth <= 0 || chartHeight <= 0) return;

    double clampGrade(double grade) => grade.clamp(0.0, 20.0).toDouble();
    var firstQuartile = clampGrade(q1);
    var middle = clampGrade(median);
    var thirdQuartile = clampGrade(q3);
    if (middle < firstQuartile) middle = firstQuartile;
    if (thirdQuartile < middle) thirdQuartile = middle;

    final segments = <({double start, double end, double share})>[
      (start: 0, end: firstQuartile, share: 0.25),
      (start: firstQuartile, end: middle, share: 0.25),
      (start: middle, end: thirdQuartile, share: 0.25),
      (start: thirdQuartile, end: 20, share: 0.25),
    ];
    double density(({double start, double end, double share}) segment) {
      final width = segment.end - segment.start;
      return width <= 0 ? 0 : segment.share / width;
    }

    var maxDensity = 0.0;
    for (final segment in segments) {
      maxDensity = math.max(maxDensity, density(segment));
    }
    if (maxDensity <= 0) return;

    final baseline = top + chartHeight;
    double xForGrade(double grade) =>
        left + chartWidth * clampGrade(grade) / 20;
    double yForDensity(double value) =>
        baseline - chartHeight * 0.9 * value / maxDensity;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.25)
      ..strokeWidth = 1;
    for (var tick = 0; tick <= 20; tick += 5) {
      final x = xForGrade(tick.toDouble());
      canvas.drawLine(Offset(x, top), Offset(x, baseline), gridPaint);
    }

    final area = Path()..moveTo(xForGrade(0), baseline);
    final outline = Path()..moveTo(xForGrade(0), baseline);
    for (final segment in segments) {
      if (segment.end <= segment.start) continue;
      final y = yForDensity(density(segment));
      final startX = xForGrade(segment.start);
      final endX = xForGrade(segment.end);
      area
        ..lineTo(startX, y)
        ..lineTo(endX, y);
      outline
        ..lineTo(startX, y)
        ..lineTo(endX, y);
    }
    area
      ..lineTo(xForGrade(20), baseline)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.18),
            color.withValues(alpha: 0.02),
          ],
        ).createShader(Rect.fromLTWH(left, top, chartWidth, chartHeight)),
    );
    canvas.drawPath(
      outline,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    final meanX = xForGrade(mean);
    final meanPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.8)
      ..strokeWidth = 1;
    for (var y = top; y < baseline; y += 6) {
      canvas.drawLine(
        Offset(meanX, y),
        Offset(meanX, math.min(y + 3, baseline)),
        meanPaint,
      );
    }

    canvas.drawLine(
      Offset(left, baseline),
      Offset(size.width - right, baseline),
      Paint()
        ..color = gridColor.withValues(alpha: 0.7)
        ..strokeWidth = 1,
    );

    final grade = clampGrade(value);
    final markerX = xForGrade(grade);
    var markerDensity = 0.0;
    for (final segment in segments) {
      if (segment.end <= segment.start) continue;
      if (grade >= segment.start && grade <= segment.end) {
        markerDensity = density(segment);
        break;
      }
    }
    final markerY = yForDensity(markerDensity);
    canvas.drawLine(
      Offset(markerX, top),
      Offset(markerX, baseline),
      Paint()
        ..color = color
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(Offset(markerX, markerY), 3.2, Paint()..color = color);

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
            center.dy - painter.height / 2 - 2,
            painter.width + 10,
            painter.height + 4,
          ),
          const Radius.circular(6),
        );
        canvas.drawRRect(rect, Paint()..color = background);
      }
      painter.paint(canvas, Offset(x, center.dy - painter.height / 2));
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
      _fmt(value),
      Offset(markerX, 9),
      background: color,
      foreground: markerLabelColor,
    );
  }

  @override
  bool shouldRepaint(covariant _QuartileDistributionPainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.mean != mean ||
      oldDelegate.q1 != q1 ||
      oldDelegate.median != median ||
      oldDelegate.q3 != q3 ||
      oldDelegate.color != color ||
      oldDelegate.labelColor != labelColor ||
      oldDelegate.gridColor != gridColor;
}

Future<Note?> showDsGradeDialog(
  BuildContext context, {
  required List<String> subjects,
  Note? initial,
}) {
  return showDialog<Note>(
    context: context,
    builder: (_) => DsGradeDialog(subjects: subjects, initial: initial),
  );
}

/// Saisie d'un DS et du niveau de détail disponible sur la classe.
class DsGradeDialog extends StatefulWidget {
  final List<String> subjects;
  final Note? initial;

  const DsGradeDialog({super.key, required this.subjects, this.initial});

  @override
  State<DsGradeDialog> createState() => _DsGradeDialogState();
}

class _DsGradeDialogState extends State<DsGradeDialog> {
  static const _otherSubject = '__prepahub_other_subject__';

  String? _matiere;
  late bool _manual;
  late DsStatsMode _mode;
  late final TextEditingController _customMatiere;
  final _note = TextEditingController();
  final _professeur = TextEditingController();
  final _moyenne = TextEditingController();
  final _ecartType = TextEditingController();
  final _q1 = TextEditingController();
  final _median = TextEditingController();
  final _q3 = TextEditingController();
  final _effectif = TextEditingController();
  String? _subjectError;
  String? _noteError;
  String? _moyenneError;
  String? _ecartTypeError;
  String? _quartilesError;
  String? _effectifError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    final subject = initial == null ? '' : canonicalSubject(initial.matiere);
    final known = <String>{
      for (final item in widget.subjects)
        if (canonicalSubject(item).isNotEmpty) canonicalSubject(item),
    };
    _manual = subject.isEmpty || !known.contains(subject);
    _matiere = _manual ? null : subject;
    _customMatiere = TextEditingController(text: _manual ? subject : '');
    _mode = initial == null ? DsStatsMode.none : dsStatsMode(initial);
    _note.text = _initialValue(initial?.note);
    _professeur.text = initial?.professeur.trim() ?? '';
    _moyenne.text = _initialValue(initial?.moyenne);
    _ecartType.text = _initialValue(initial?.ecartType);
    _q1.text = _initialValue(initial?.q1);
    _median.text = _initialValue(initial?.median);
    _q3.text = _initialValue(initial?.q3);
    _effectif.text = initial?.effectif?.toString() ?? '';
  }

  String _initialValue(double? value) => value == null ? '' : _fmt(value);

  @override
  void dispose() {
    _customMatiere.dispose();
    _note.dispose();
    _professeur.dispose();
    _moyenne.dispose();
    _ecartType.dispose();
    _q1.dispose();
    _median.dispose();
    _q3.dispose();
    _effectif.dispose();
    super.dispose();
  }

  void _selectSubject(String? value) {
    if (value == null) return;
    setState(() {
      _subjectError = null;
      if (value == _otherSubject) {
        _manual = true;
        _matiere = null;
      } else {
        _manual = false;
        _matiere = value;
      }
    });
  }

  double? _parseGrade(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  void _submit() {
    final matiere = (_manual ? _customMatiere.text : _matiere)?.trim() ?? '';
    final value = _parseGrade(_note);
    if (matiere.isEmpty) {
      setState(
        () => _subjectError = _manual
            ? 'Indique une matière'
            : 'Choisis une matière',
      );
      return;
    }
    if (value == null || value < 0 || value > 20) {
      setState(() => _noteError = 'Indique une note entre 0 et 20');
      return;
    }

    double? moyenne;
    double? ecartType;
    double? q1;
    double? median;
    double? q3;
    int? effectif;
    if (_mode != DsStatsMode.none) {
      moyenne = _parseGrade(_moyenne);
      if (moyenne == null || moyenne < 0 || moyenne > 20) {
        setState(() => _moyenneError = 'Moyenne entre 0 et 20');
        return;
      }
      if (_mode == DsStatsMode.meanStd) {
        ecartType = _parseGrade(_ecartType);
        if (ecartType == null || ecartType <= 0) {
          setState(() => _ecartTypeError = 'Écart type positif attendu');
          return;
        }
      } else {
        q1 = _parseGrade(_q1);
        median = _parseGrade(_median);
        q3 = _parseGrade(_q3);
        if (q1 == null ||
            q1 < 0 ||
            q1 > 20 ||
            median == null ||
            median < 0 ||
            median > 20 ||
            q3 == null ||
            q3 < 0 ||
            q3 > 20) {
          setState(() => _quartilesError = 'Quartiles entre 0 et 20');
          return;
        }
        if (q1 > median || median > q3) {
          setState(() => _quartilesError = 'Il faut Q1 ≤ médiane ≤ Q3');
          return;
        }
      }
      final rawEffectif = _effectif.text.trim();
      if (rawEffectif.isNotEmpty) {
        effectif = int.tryParse(rawEffectif);
        if (effectif == null || effectif <= 0) {
          setState(() => _effectifError = 'Effectif entier positif attendu');
          return;
        }
      }
    }

    Navigator.pop(
      context,
      Note(
        id: widget.initial?.id ?? 'ds-${DateTime.now().microsecondsSinceEpoch}',
        matiere: canonicalSubject(matiere),
        note: value,
        professeur: _professeur.text.trim(),
        rang: Rang(),
        moyenne: _mode == DsStatsMode.none ? null : moyenne,
        ecartType: _mode == DsStatsMode.meanStd ? ecartType : null,
        local: true,
        ds: true,
        q1: _mode == DsStatsMode.meanQuartiles ? q1 : null,
        median: _mode == DsStatsMode.meanQuartiles ? median : null,
        q3: _mode == DsStatsMode.meanQuartiles ? q3 : null,
        effectif: _mode == DsStatsMode.none ? null : effectif,
      ),
    );
  }

  String _modeLabel(DsStatsMode mode) => switch (mode) {
    DsStatsMode.none => 'Aucune',
    DsStatsMode.meanStd => 'Moy. + σ',
    DsStatsMode.meanQuartiles => 'Quartiles',
  };

  String get _modeHelp => switch (_mode) {
    DsStatsMode.none =>
      'Sans données de classe, la distribution et le rang restent masqués.',
    DsStatsMode.meanStd =>
      'Distribution normale à partir de la moyenne et de l’écart type.',
    DsStatsMode.meanQuartiles =>
      'Distribution estimée à partir de la moyenne et des quartiles.',
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return AlertDialog(
      title: Text(widget.initial == null ? 'Ajouter un DS' : 'Modifier le DS'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Ce DS reste sur cet appareil : il n’est pas publié sur le '
              'portail.',
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            if (widget.subjects.isNotEmpty)
              InputDecorator(
                isEmpty: !_manual && _matiere == null,
                decoration: InputDecoration(
                  labelText: 'Matière',
                  border: const OutlineInputBorder(),
                  errorText: _manual ? null : _subjectError,
                  helperText: 'D’après les notes déjà reçues',
                  helperMaxLines: 2,
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _matiere,
                    isExpanded: true,
                    hint: Text(
                      _manual ? 'Autre matière' : 'Choisir une matière',
                    ),
                    items: [
                      for (final subject in widget.subjects)
                        DropdownMenuItem(value: subject, child: Text(subject)),
                      const DropdownMenuItem(
                        value: _otherSubject,
                        child: Text('Autre matière…'),
                      ),
                    ],
                    onChanged: _selectSubject,
                  ),
                ),
              ),
            if (widget.subjects.isNotEmpty && _manual)
              const SizedBox(height: 12),
            if (_manual)
              TextField(
                key: const Key('ds-subject'),
                controller: _customMatiere,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Matière',
                  border: const OutlineInputBorder(),
                  errorText: _subjectError,
                  helperText: widget.subjects.isEmpty
                      ? 'Aucune note reçue : saisis la matière.'
                      : 'Saisis la matière absente de la liste.',
                  helperMaxLines: 2,
                ),
                onChanged: (_) {
                  if (_subjectError != null) {
                    setState(() => _subjectError = null);
                  }
                },
              ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('ds-note'),
              controller: _note,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Note sur 20',
                border: const OutlineInputBorder(),
                errorText: _noteError,
              ),
              onChanged: (_) {
                if (_noteError != null) setState(() => _noteError = null);
              },
            ),
            const SizedBox(height: 18),
            Text('Données de classe', style: tt.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in DsStatsMode.values)
                  ChoiceChip(
                    label: Text(_modeLabel(mode)),
                    selected: _mode == mode,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() {
                      _mode = mode;
                      _moyenneError = null;
                      _ecartTypeError = null;
                      _quartilesError = null;
                      _effectifError = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _modeHelp,
              style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
            if (_mode != DsStatsMode.none) ...[
              const SizedBox(height: 12),
              TextField(
                key: const Key('ds-moyenne'),
                controller: _moyenne,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Moyenne de classe',
                  border: const OutlineInputBorder(),
                  errorText: _moyenneError,
                ),
                onChanged: (_) {
                  if (_moyenneError != null) {
                    setState(() => _moyenneError = null);
                  }
                },
              ),
              if (_mode == DsStatsMode.meanStd) ...[
                const SizedBox(height: 12),
                TextField(
                  key: const Key('ds-ecart-type'),
                  controller: _ecartType,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Écart type',
                    border: const OutlineInputBorder(),
                    errorText: _ecartTypeError,
                  ),
                  onChanged: (_) {
                    if (_ecartTypeError != null) {
                      setState(() => _ecartTypeError = null);
                    }
                  },
                ),
              ] else ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('ds-q1'),
                        controller: _q1,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Q1',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_quartilesError != null) {
                            setState(() => _quartilesError = null);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('ds-median'),
                        controller: _median,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Médiane',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_quartilesError != null) {
                            setState(() => _quartilesError = null);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('ds-q3'),
                        controller: _q3,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Q3',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_quartilesError != null) {
                            setState(() => _quartilesError = null);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                if (_quartilesError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _quartilesError!,
                      style: tt.bodySmall?.copyWith(color: cs.error),
                    ),
                  ),
              ],
              const SizedBox(height: 12),
              TextField(
                key: const Key('ds-effectif'),
                controller: _effectif,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Effectif de la classe (facultatif)',
                  border: const OutlineInputBorder(),
                  errorText: _effectifError,
                  helperText: 'Pour estimer ton rang.',
                ),
                onChanged: (_) {
                  if (_effectifError != null) {
                    setState(() => _effectifError = null);
                  }
                },
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              key: const Key('ds-professeur'),
              controller: _professeur,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Professeur (facultatif)',
                border: OutlineInputBorder(),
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
        FilledButton(
          onPressed: _submit,
          child: Text(widget.initial == null ? 'Ajouter' : 'Enregistrer'),
        ),
      ],
    );
  }
}
