import 'dart:convert';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import 'api/parse.dart';
import 'subjects.dart';

/// Coefficients appliqués à chaque matière pour le calcul de la moyenne
/// pondérée. Une valeur absente vaut 1.
class SubjectCoefficientsStore {
  static const _key = 'notes_coefficients';

  static Future<Map<String, double>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return {};
      final data = jsonDecode(raw);
      if (data is! Map) return {};
      final result = <String, double>{};
      for (final entry in data.entries) {
        final value = entry.value;
        if (value is num && value >= 0) {
          result[canonicalSubject(entry.key.toString())] = value.toDouble();
        }
      }
      return result;
    } catch (_) {
      return {};
    }
  }

  static Future<void> save(Map<String, double> coefficients) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({
          for (final entry in coefficients.entries)
            if (entry.value > 0) entry.key: entry.value,
        }),
      );
    } catch (_) {}
  }
}

class WeekNotes {
  final String label;
  final List<Note> notes;

  const WeekNotes(this.label, this.notes);
}

/// Tranche de [step] points contenant [value], ou `null` si la valeur manque.
int? gradeBucket(double? value, {int step = 4}) {
  if (value == null || !value.isFinite || step <= 0) return null;
  final count = (20 / step).ceil();
  var bucket = (value / step).floor();
  if (bucket < 0) bucket = 0;
  if (bucket >= count) bucket = count - 1;
  return bucket;
}

/// Position d'une note dans la distribution de sa classe, à partir des
/// informations fournies par le portail pour cette note uniquement.
({double moyenne, double ecartType, double ecart, double z})? noteNormalStats(
  Note note,
) {
  final value = note.note;
  final moyenne = note.moyenne;
  final ecartType = note.ecartType;
  if (value == null ||
      moyenne == null ||
      ecartType == null ||
      !value.isFinite ||
      !moyenne.isFinite ||
      !ecartType.isFinite ||
      ecartType <= 0) {
    return null;
  }
  final ecart = value - moyenne;
  return (
    moyenne: moyenne,
    ecartType: ecartType,
    ecart: ecart,
    z: ecart / ecartType,
  );
}

/// Données de classement disponibles pour un DS.
enum DsStatsMode { none, meanStd, meanQuartiles }

/// Détermine les statistiques de classe exploitables pour un DS : moyenne et
/// écart type d'abord, quartiles ensuite.
DsStatsMode dsStatsMode(Note note) {
  if (note.moyenne != null &&
      note.ecartType != null &&
      note.ecartType!.isFinite &&
      note.ecartType! > 0) {
    return DsStatsMode.meanStd;
  }
  if (note.q1 != null && note.median != null && note.q3 != null) {
    return DsStatsMode.meanQuartiles;
  }
  return DsStatsMode.none;
}

/// Fonction de répartition de la loi normale centrée réduite.
double normalCdf(double z) {
  // Approximation d’Abramowitz et Stegun (formule 7.1.26).
  final x = z.abs() / math.sqrt2;
  final t = 1 / (1 + 0.3275911 * x);
  final poly =
      ((((1.061405429 * t - 1.453152027) * t + 1.421413741) * t - 0.284496736) *
          t +
      0.254829592);
  final erf = 1 - poly * t * math.exp(-x * x);
  return z >= 0 ? 0.5 * (1 + erf) : 0.5 * (1 - erf);
}

/// Part de la classe située sous la note du DS, d'après la moyenne et l'écart
/// type ou les quartiles saisis.
double? notePercentile(Note note) {
  final value = note.note;
  if (value == null || !value.isFinite) return null;
  switch (dsStatsMode(note)) {
    case DsStatsMode.meanStd:
      return normalCdf((value - note.moyenne!) / note.ecartType!);
    case DsStatsMode.meanQuartiles:
      return _quartilePercentile(value, note.q1!, note.median!, note.q3!);
    case DsStatsMode.none:
      return null;
  }
}

/// Rang estimé dans la classe, quand l'effectif et les statistiques de
/// classement sont disponibles.
int? estimatedDsRank(Note note) {
  final percentile = notePercentile(note);
  final total = note.effectif;
  if (percentile == null || total == null || total <= 0) return null;
  final rank = (total * (1 - percentile)).round();
  return rank.clamp(1, total);
}

double _quartilePercentile(double value, double q1, double median, double q3) {
  final anchors = <({double grade, double percentile})>[
    (grade: 0, percentile: 0),
    (grade: q1.clamp(0, 20).toDouble(), percentile: 0.25),
    (grade: median.clamp(0, 20).toDouble(), percentile: 0.5),
    (grade: q3.clamp(0, 20).toDouble(), percentile: 0.75),
    (grade: 20, percentile: 1),
  ];
  // Corrige une saisie incohérente (Q3 sous la médiane, par exemple).
  for (var i = 1; i < anchors.length; i++) {
    if (anchors[i].grade < anchors[i - 1].grade) {
      anchors[i] = (
        grade: anchors[i - 1].grade,
        percentile: anchors[i].percentile,
      );
    }
  }
  final target = value.clamp(0.0, 20.0).toDouble();
  for (var i = 1; i < anchors.length; i++) {
    final previous = anchors[i - 1];
    final current = anchors[i];
    if (target <= current.grade) {
      final width = current.grade - previous.grade;
      if (width <= 0) return current.percentile;
      final ratio = (target - previous.grade) / width;
      return previous.percentile +
          (current.percentile - previous.percentile) * ratio;
    }
  }
  return 1;
}

/// Agrège les notes du portail, les notes locales et les semaines pour les
/// graphiques et la moyenne pondérée.
class NotesAnalytics {
  final List<WeekNotes> weeks;
  final List<Note> localNotes;

  NotesAnalytics(List<Semaine> semaines, [List<Note> localNotes = const []])
    : weeks = [
        for (var i = 0; i < semaines.length; i++)
          WeekNotes(
            semaines[i].numero != null ? 'S${semaines[i].numero}' : 'S${i + 1}',
            semaines[i].notes,
          ),
      ],
      localNotes = List.unmodifiable(localNotes);

  List<Note> get allNotes => [
    for (final week in weeks)
      for (final note in week.notes)
        if (note.note != null) note,
    for (final note in localNotes)
      if (note.note != null) note,
  ];

  List<Note> notesFor(String? subject) {
    if (subject == null) return allNotes;
    return [
      for (final note in allNotes)
        if (canonicalSubject(note.matiere) == subject) note,
    ];
  }

  List<String> get subjects {
    final values = <String>{
      for (final note in allNotes)
        if (canonicalSubject(note.matiere).isNotEmpty)
          canonicalSubject(note.matiere),
    }.toList();
    values.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return values;
  }

  List<String> get weekLabels => [for (final week in weeks) week.label];

  double? _average(Iterable<Note> notes) {
    final values = [
      for (final note in notes)
        if (note.note != null) note.note!,
    ];
    if (values.isEmpty) return null;
    return values.reduce((a, b) => a + b) / values.length;
  }

  double? averageForWeek(WeekNotes week, {String? subject}) {
    if (subject == null) return _average(week.notes);
    return _average(
      week.notes.where((note) => canonicalSubject(note.matiere) == subject),
    );
  }

  double subjectAverage(String subject) => _average(notesFor(subject)) ?? 0;

  List<double?> weeklySeries({String? subject}) => [
    for (final week in weeks) averageForWeek(week, subject: subject),
  ];

  List<({String label, double moyenne})> weeklyAverages({String? subject}) => [
    for (final week in weeks)
      if (averageForWeek(week, subject: subject) case final average?)
        (label: week.label, moyenne: average),
  ];

  double? simpleAverage({String? subject}) => _average(notesFor(subject));

  /// Répartition par tranches de [step] points, de 0 à 20.
  List<int> distribution({String? subject, int step = 4}) {
    final width = step <= 0 ? 4 : step;
    final counts = List<int>.filled((20 / width).ceil(), 0);
    for (final note in notesFor(subject)) {
      counts[gradeBucket(note.note, step: width)!]++;
    }
    return counts;
  }

  ({double sum, double weight}) _weightedTotals(
    Map<String, double> coefficients,
  ) {
    var sum = 0.0;
    var weight = 0.0;
    for (final subject in subjects) {
      final notes = notesFor(subject);
      if (notes.isEmpty) continue;
      final coefficient = coefficients[subject] ?? 1;
      if (coefficient <= 0) continue;
      sum += coefficient * _average(notes)!;
      weight += coefficient;
    }
    return (sum: sum, weight: weight);
  }

  double? weightedAverage(Map<String, double> coefficients) {
    final totals = _weightedTotals(coefficients);
    if (totals.weight <= 0) return null;
    return totals.sum / totals.weight;
  }

  /// Note nécessaire dans [subject] pour atteindre [target] de moyenne
  /// pondérée. Peut sortir de 0–20 : l'écran appelant explique alors que
  /// l'objectif est déjà atteint ou hors de portée.
  double? requiredGrade({
    required String subject,
    required double target,
    required Map<String, double> coefficients,
  }) {
    final coefficient = coefficients[subject] ?? 1;
    if (coefficient <= 0) return null;
    final notes = notesFor(subject);
    final totals = _weightedTotals(coefficients);
    if (notes.isEmpty) {
      final weight = totals.weight + coefficient;
      if (weight <= 0) return null;
      return (target * weight - totals.sum) / coefficient;
    }
    final count = notes.length;
    final average = _average(notes)!;
    final numerator =
        target * totals.weight - totals.sum + coefficient * average;
    return numerator * (count + 1) / coefficient - count * average;
  }
}
