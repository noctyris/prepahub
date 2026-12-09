import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepahub/api/parse.dart';
import 'package:prepahub/ds_page.dart';
import 'package:prepahub/grade_detail.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpDsPage(WidgetTester tester) async {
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
      home: const DsPage(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapField(WidgetTester tester, String key, String text) async {
  final field = find.byKey(Key(key));
  await tester.ensureVisible(field);
  await tester.pumpAndSettle();
  await tester.enterText(field, text);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('ajoute un DS et estime son rang', (tester) async {
    await _pumpDsPage(tester);

    expect(find.text('Aucun DS enregistré'), findsOneWidget);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();

    await _tapField(tester, 'ds-subject', 'Maths');
    await tester.enterText(find.byKey(const Key('ds-note')), '15');
    await tester.tap(find.text('Moy. + σ'));
    await tester.pumpAndSettle();
    await _tapField(tester, 'ds-moyenne', '10');
    await _tapField(tester, 'ds-ecart-type', '5');
    await _tapField(tester, 'ds-effectif', '30');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Ajouter'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Ajouter'));
    await tester.pumpAndSettle();

    expect(find.text('Maths'), findsOneWidget);
    expect(find.text('≈ 5e / 30'), findsOneWidget);

    await tester.tap(find.text('Maths'));
    await tester.pumpAndSettle();

    expect(find.text('Rang estimé'), findsOneWidget);
    expect(find.text('5e'), findsOneWidget);
    expect(find.text('sur 30'), findsOneWidget);
    expect(find.byType(NormalDistributionChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('masque la distribution sans données de classe', (tester) async {
    final note = Note(
      id: 'ds-sans-stats',
      matiere: 'Physique',
      note: 14,
      professeur: '',
      rang: Rang(),
      local: true,
      ds: true,
    );
    SharedPreferences.setMockInitialValues({
      'notes_locales': jsonEncode([note.toJson()]),
    });

    await _pumpDsPage(tester);
    await tester.tap(find.text('Physique'));
    await tester.pumpAndSettle();

    expect(find.text('Aucune donnée de classe'), findsOneWidget);
    expect(find.text('Rang estimé'), findsNothing);
    expect(find.byType(NormalDistributionChart), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('affiche la distribution des quartiles et le rang', (
    tester,
  ) async {
    final note = Note(
      id: 'ds-quartiles',
      matiere: 'Physique',
      note: 13,
      professeur: '',
      rang: Rang(),
      moyenne: 11.5,
      q1: 8,
      median: 11.5,
      q3: 15,
      effectif: 40,
      local: true,
      ds: true,
    );
    SharedPreferences.setMockInitialValues({
      'notes_locales': jsonEncode([note.toJson()]),
    });

    await _pumpDsPage(tester);
    await tester.tap(find.text('Physique'));
    await tester.pumpAndSettle();

    expect(find.text('Distribution de la classe'), findsOneWidget);
    expect(find.text('Q1 8'), findsWidgets);
    expect(find.text('Méd. 11,5'), findsWidgets);
    expect(find.text('Q3 15'), findsWidgets);
    expect(find.text('devant 61 %'), findsOneWidget);
    expect(find.text('16e'), findsOneWidget);
    expect(find.text('sur 40'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
