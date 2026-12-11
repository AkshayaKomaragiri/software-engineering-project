// Author: Anshika
//
// Workout Logging tests (FR-01, FR-02, FR-03, UC-01, UC-02, ADR-02). Each
// name starts with its test ID and the requirement its oracle comes from,
// so the names go straight into the P3 test inventory (§4.3).
//
// Expected values come from the requirement text and the shared build
// rules, never from running the code and copying what it printed.

import 'package:flutter_test/flutter_test.dart';
import 'package:rep_rank/workout/components/exercise/exercise_catalog.dart';
import 'package:rep_rank/workout/components/local_store/workout_store.dart';
import 'package:rep_rank/workout/components/logging/entry_validation.dart';
import 'package:rep_rank/workout/components/logging/rep_rank_workout_logging_service.dart';
import 'package:rep_rank/workout/components/sync/sync_record.dart';
import 'package:rep_rank/workout/domain/models.dart';

const _user = 'user-a';

class _DiskFull implements Exception {
  const _DiskFull();
}

/// A store whose saves can be made to fail, for UC-01 A4.
class FlakyStore extends InMemoryWorkoutStore {
  bool failSaves = false;

  @override
  Future<void> save(SyncRecord record) async {
    if (failSaves) throw const _DiskFull();
    return super.save(record);
  }
}

EntryInput input(String weight, String sets, String reps) =>
    EntryInput(weight: weight, sets: sets, reps: reps);

void main() {
  // Tuesday 1 December 2026, 10:00 local time.
  var now = DateTime(2026, 12, 1, 10);
  late FlakyStore store;
  late RepRankWorkoutLoggingService logging;
  var ids = 0;

  setUp(() {
    now = DateTime(2026, 12, 1, 10);
    ids = 0;
    store = FlakyStore();
    logging = RepRankWorkoutLoggingService(
      userId: _user,
      records: store,
      catalog: const ExerciseCatalog(),
      clock: () => now,
      newId: () => 'id-${++ids}',
    );
  });

  tearDown(() => logging.dispose());

  test(
    'saving a session groups exercises without merging same-day visits',
    () async {
      const catalog = ExerciseCatalog();
      final bench = (
        exercise: catalog.byId('bench_press')!,
        sets: [(weight: 135.0, reps: 8)],
      );
      final squat = (
        exercise: catalog.byId('back_squat')!,
        sets: [(weight: 185.0, reps: 5)],
      );
      final morning = await logging.recordSession([bench, squat]);
      now = now.add(const Duration(hours: 6));
      final evening = await logging.recordSession([squat]);

      expect((await logging.history()).map((item) => item.id), [
        evening.id,
        morning.id,
      ]);
      expect(morning.entries.map((entry) => entry.sessionId), [
        morning.id,
        morning.id,
      ]);
      expect((await logging.workout(morning.id))!.entries, hasLength(2));
    },
  );

  test('T-LOG-01 FR-01 the saved weight, sets and reps match what was '
      'entered, decimals included', () async {
    final result = await logging.recordEntry(
      'bench_press',
      input('135', '3', '8'),
    );
    now = now.add(const Duration(minutes: 5));
    await logging.recordEntry('back_squat', input(' 102.5 ', '5', '5'));

    expect(result, isA<SavedEntry>());
    final session = (await logging.history()).single;
    expect(session.userId, _user);
    final bench = session.entries.first;
    expect(
      (bench.exerciseId, bench.weight, bench.sets, bench.reps),
      ('bench_press', 135.0, 3, 8),
    );
    final squat = session.entries.last;
    expect((squat.weight, squat.sets, squat.reps), (102.5, 5, 5));
  });

  test('T-LOG-02 UC-01 step 8 the first entry of a day starts today\'s '
      'session; later entries that day join it', () async {
    await logging.recordEntry('bench_press', input('135', '3', '8'));
    now = now.add(const Duration(minutes: 5));
    await logging.recordEntry('back_squat', input('185', '3', '5'));
    final today = await logging.todaysWorkout();
    expect(today!.entries, hasLength(2));
    expect(today.sessionDate, DateTime(2026, 12, 1));

    now = DateTime(2026, 12, 2, 9);
    expect(await logging.todaysWorkout(), isNull);
    await logging.recordEntry('deadlift', input('225', '1', '5'));
    final history = await logging.history();
    expect(history, hasLength(2));
    expect(history.first.id, isNot(today.id));
  });

  test('T-LOG-03 UC-01 A3 each bad field is named, a good field is not, '
      'and nothing is saved', () async {
    final result = await logging.recordEntry(
      'bench_press',
      input('', '0', '8'),
    );

    expect(result, isA<InvalidEntry>());
    final errors = (result as InvalidEntry).errors;
    expect(errors.keys, unorderedEquals(['weight', 'sets']));
    expect(errors['weight'], weightError);
    expect(errors['sets'], setsError);
    expect(await logging.history(), isEmpty);
  });

  test('T-LOG-04 UC-01 A3 validation boundaries: weight above 0 up to 2000, '
      'sets 1–50, reps 1–100, whole numbers only', () {
    // Weight (decimals allowed).
    expect(parseWeight('0'), isNull);
    expect(parseWeight('-5'), isNull);
    expect(parseWeight('0.5'), 0.5);
    expect(parseWeight('2000'), 2000);
    expect(parseWeight('2000.01'), isNull);
    expect(parseWeight('abc'), isNull);
    expect(parseWeight('NaN'), isNull);
    // Sets.
    expect(parseWholeNumber('0', max: maxSets), isNull);
    expect(parseWholeNumber('1', max: maxSets), 1);
    expect(parseWholeNumber('50', max: maxSets), 50);
    expect(parseWholeNumber('51', max: maxSets), isNull);
    expect(parseWholeNumber('2.5', max: maxSets), isNull);
    // Reps.
    expect(parseWholeNumber('100', max: maxReps), 100);
    expect(parseWholeNumber('101', max: maxReps), isNull);
  });

  test('T-LOG-05 UC-01 A4 a save that cannot be stored is reported and '
      'leaves nothing behind; the retry saves exactly one entry', () async {
    store.failSaves = true;
    final failed = await logging.recordEntry(
      'bench_press',
      input('135', '3', '8'),
    );
    expect(failed, isA<StorageFailed>());
    expect(await logging.history(), isEmpty);

    store.failSaves = false;
    final retried = await logging.recordEntry(
      'bench_press',
      input('135', '3', '8'),
    );
    expect(retried, isA<SavedEntry>());
    expect((await logging.history()).single.entries, hasLength(1));
  });

  test('T-LOG-06 FR-03 previous performance is the most recent entry for '
      'that exercise, across workouts on different days', () async {
    now = DateTime(2026, 11, 28, 9);
    await logging.recordEntry('bench_press', input('100', '3', '5'));
    now = DateTime(2026, 11, 30, 9);
    await logging.recordEntry('bench_press', input('110', '3', '5'));
    now = DateTime(2026, 12, 1, 9);
    await logging.recordEntry('back_squat', input('185', '3', '5'));

    final previous = await logging.previousPerformance('bench_press');
    expect(previous!.entry.weight, 110);
    expect(previous.date, DateTime(2026, 11, 30));
  });

  test(
    'T-LOG-07 UC-01 A2 an exercise never logged has no previous record',
    () async {
      await logging.recordEntry('back_squat', input('185', '3', '5'));
      expect(await logging.previousPerformance('bench_press'), isNull);
    },
  );

  test(
    'T-LOG-08 ADR-02 an edit keeps the entry and session, gets a newer '
    'updated_at even if the clock has not moved, and waits for sync',
    () async {
      final saved = (await logging.recordEntry(
        'bench_press',
        input('135', '3', '8'),
      )) as SavedEntry;
      await store.markSynced((await store.pendingRecords()).single);

      final edited = (await logging.updateEntry(
        saved.entry,
        input('140', '3', '8'),
      )) as SavedEntry;

      expect(edited.entry.id, saved.entry.id);
      expect(edited.entry.sessionId, saved.entry.sessionId);
      expect(edited.entry.weight, 140);
      expect(edited.entry.updatedAt.isAfter(saved.entry.updatedAt), isTrue);
      final pending = await store.pendingRecords();
      expect(pending.single.entry.weight, 140);
    },
  );

  test('T-LOG-09 ADR-02 UC-02 a delete is soft: the entry disappears from '
      'every view but is kept, marked deleted, for sync', () async {
    final saved = (await logging.recordEntry(
      'bench_press',
      input('135', '3', '8'),
    )) as SavedEntry;

    await logging.deleteEntry(saved.entry);

    expect(await logging.history(), isEmpty);
    expect(await logging.todaysWorkout(), isNull);
    expect(await logging.previousPerformance('bench_press'), isNull);
    final stored = await store.entryById(saved.entry.id);
    expect(stored!.deleted, isTrue);
    expect((await store.pendingRecords()).single.entry.deleted, isTrue);
  });

  test(
    'T-LOG-10 UC-02 step 2 history lists past workouts newest first',
    () async {
      for (final day in [3, 1, 2]) {
        now = DateTime(2026, 11, day, 9);
        await logging.recordEntry('back_squat', input('185', '3', '5'));
      }
      final dates = [
        for (final s in await logging.history()) s.sessionDate.day,
      ];
      expect(dates, [3, 2, 1]);
    },
  );

  test('T-LOG-11 UC-01 an exercise not in the catalog is refused', () async {
    await expectLater(
      logging.recordEntry('made_up', input('135', '3', '8')),
      throwsA(isA<ServiceFailure>()),
    );
    expect(await logging.history(), isEmpty);
  });
}
