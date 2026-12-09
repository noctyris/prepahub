import 'package:flutter_test/flutter_test.dart';
import 'package:prepahub/api/parse.dart';
import 'package:prepahub/notes_store.dart';

void main() {
  test('une semaine et ses notes survivent à un aller-retour JSON', () {
    final semaine = Semaine(
      numero: 12,
      debut: '23/11',
      fin: '28/11',
      notes: [
        Note(
          matiere: 'Maths',
          note: 14.5,
          professeur: 'Mme Martin',
          rang: Rang(rang: 3, total: 42),
          moyenne: 11.2,
          ecartType: 4.1,
        ),
      ],
    );

    final copy = Semaine.fromJson(semaine.toJson());

    expect(copy.numero, 12);
    expect(copy.debut, '23/11');
    expect(copy.notes, hasLength(1));
    expect(copy.notes.first.matiere, 'Maths');
    expect(copy.notes.first.note, 14.5);
    expect(copy.notes.first.professeur, 'Mme Martin');
    expect(copy.notes.first.rang.rang, 3);
    expect(copy.notes.first.rang.total, 42);
    expect(copy.notes.first.moyenne, 11.2);
    expect(copy.notes.first.local, isFalse);
    expect(copy.notes.first.ds, isFalse);
  });

  test('une note locale conserve son identifiant', () {
    final note = Note(
      id: 'local-1',
      matiere: 'Physique',
      note: 12,
      professeur: '',
      rang: Rang(),
      local: true,
    );

    final copy = Note.fromJson(note.toJson());

    expect(copy.id, 'local-1');
    expect(copy.local, isTrue);
    expect(copy.note, 12);
  });

  test('une note de DS conserve ses statistiques de classe', () {
    final note = Note(
      id: 'local-ds-1',
      matiere: 'Maths',
      note: 15,
      professeur: '',
      rang: Rang(),
      moyenne: 12.67,
      ecartType: 1.62,
      local: true,
      ds: true,
      effectif: 36,
    );

    final copy = Note.fromJson(note.toJson());

    expect(copy.ds, isTrue);
    expect(copy.moyenne, 12.67);
    expect(copy.ecartType, 1.62);
    expect(copy.effectif, 36);
  });

  test('un DS conserve aussi ses quartiles', () {
    final note = Note(
      id: 'ds-2',
      matiere: 'Physique',
      note: 13,
      professeur: '',
      rang: Rang(),
      moyenne: 11.5,
      q1: 8,
      median: 11.5,
      q3: 15,
      effectif: 42,
      local: true,
      ds: true,
    );

    final copy = Note.fromJson(note.toJson());

    expect(copy.q1, 8);
    expect(copy.median, 11.5);
    expect(copy.q3, 15);
    expect(copy.effectif, 42);
  });

  test('les signatures ignorent les notes locales et suivent la semaine', () {
    final semaine = Semaine(
      numero: 3,
      debut: '01/12',
      fin: '06/12',
      notes: [
        Note(
          matiere: 'Anglais',
          note: 15,
          professeur: 'M. Durand',
          rang: Rang(),
        ),
        Note(
          id: 'local-2',
          matiere: 'Anglais',
          note: 15,
          professeur: '',
          rang: Rang(),
          local: true,
        ),
      ],
    );

    final signatures = NotesStore.signatures([semaine]);

    expect(signatures, hasLength(1));
    expect(signatures.first, contains('3|01/12|anglais|15.00'));
  });
}
