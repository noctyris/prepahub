import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepahub/api/parse.dart';
import 'package:prepahub/notes_overview.dart';
import 'package:shared_preferences/shared_preferences.dart';

Semaine _week() => Semaine(
  numero: 12,
  debut: '12 janvier',
  fin: '18 janvier',
  notes: [
    Note(
      matiere: 'Maths',
      note: 15,
      professeur: 'Mme Martin',
      rang: Rang(rang: 2, total: 36),
      moyenne: 12.67,
      ecartType: 1.62,
    ),
    Note(
      matiere: 'Physique',
      note: 11,
      professeur: 'M. Durand',
      rang: Rang(rang: 18, total: 36),
      moyenne: 12,
      ecartType: 2.1,
    ),
  ],
);

Future<void> _pumpOverview(WidgetTester tester, {int histogramStep = 4}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF3F51B5)),
        useMaterial3: true,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: NotesOverview(
            semaines: [_week()],
            histogramStep: histogramStep,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('affiche les trois blocs de l’aperçu sans débordement', (
    tester,
  ) async {
    await _pumpOverview(tester);

    expect(find.text('Moyenne pondérée'), findsOneWidget);
    expect(find.text('Répartition'), findsOneWidget);
    expect(find.text('Évolution'), findsOneWidget);
    expect(find.text('Tes notes par tranche de 4 points'), findsOneWidget);
  });

  testWidgets('affiche un histogramme fin sans débordement', (tester) async {
    await _pumpOverview(tester, histogramStep: 1);

    expect(find.text('Répartition'), findsOneWidget);
    expect(find.text('Tes notes par tranche de 1 point'), findsOneWidget);
  });
}
