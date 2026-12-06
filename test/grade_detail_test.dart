import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:prepahub/api/parse.dart';
import 'package:prepahub/grade_detail.dart';

Note _mathNote() => Note(
  matiere: 'Maths',
  note: 15,
  professeur: 'Mme Martin',
  rang: Rang(rang: 2, total: 36),
  moyenne: 12.67,
  ecartType: 1.62,
);

Future<void> _pumpDetail(
  WidgetTester tester, {
  bool showNormalDistribution = true,
}) async {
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
        body: GradeDetailSheet(
          note: _mathNote(),
          weekLabel: 'Semaine 12',
          weekDates: '12 → 18 janvier',
          showNormalDistribution: showNormalDistribution,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('affiche le rang et la distribution propre à la note', (
    tester,
  ) async {
    await _pumpDetail(tester);

    expect(find.text('Maths'), findsOneWidget);
    expect(find.text('2e'), findsOneWidget);
    expect(find.text('sur 36'), findsOneWidget);
    expect(find.text('12,67'), findsOneWidget);
    expect(find.text('1,62'), findsOneWidget);
    expect(find.text('+1,44 σ'), findsOneWidget);
    expect(find.byType(NormalDistributionChart), findsOneWidget);
    expect(find.text('Ta place dans la classe'), findsOneWidget);
  });

  testWidgets('masque la distribution quand le réglage est désactivé', (
    tester,
  ) async {
    await _pumpDetail(tester, showNormalDistribution: false);

    expect(find.byType(NormalDistributionChart), findsNothing);
    expect(find.text('Ta place dans la classe'), findsNothing);
    expect(find.text('2e'), findsOneWidget);
  });
}
