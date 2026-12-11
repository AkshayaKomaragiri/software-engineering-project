// Author: Anshika
//
// UC-01 A3 validation, written as pure functions so each boundary can be
// tested on its own (§4.2). Limits come from the shared build rules:
// weight above 0 and up to 2000 lb (decimals allowed), sets a whole number
// from 1 to 50, reps a whole number from 1 to 100.

import '../../domain/models.dart';

const maxWeight = 2000.0;
const maxSets = 50;
const maxReps = 100;

const weightError = 'Enter a weight above 0 and up to 2000 lb.';
const setsError = 'Enter a whole number of sets from 1 to 50.';
const repsError = 'Enter a whole number of reps from 1 to 100.';

/// Weight, sets and reps that passed validation.
typedef EntryValues = ({double weight, int sets, int reps});
typedef SetCheck = ({List<WorkoutSet>? values, Map<String, String> errors});

/// Either the parsed values, or one error per bad field keyed by the field
/// name the record screen uses ('weight', 'sets', 'reps'). Never both.
typedef EntryCheck = ({EntryValues? values, Map<String, String> errors});

EntryCheck checkEntry(EntryInput input) {
  final weight = parseWeight(input.weight);
  final sets = parseWholeNumber(input.sets, max: maxSets);
  final reps = parseWholeNumber(input.reps, max: maxReps);
  final errors = <String, String>{
    if (weight == null) 'weight': weightError,
    if (sets == null) 'sets': setsError,
    if (reps == null) 'reps': repsError,
  };
  if (errors.isNotEmpty) return (values: null, errors: errors);
  return (values: (weight: weight!, sets: sets!, reps: reps!), errors: errors);
}

SetCheck checkSets(EntryInput input) {
  final details = input.setDetails;
  if (details == null) {
    final checked = checkEntry(input);
    final values = checked.values;
    return (
      values: values == null
          ? null
          : List.filled(values.sets, (
              weight: values.weight,
              reps: values.reps,
            )),
      errors: checked.errors,
    );
  }
  return _checkIndividualSets(details);
}

SetCheck _checkIndividualSets(List<SetInput> details) {
  if (details.isEmpty || details.length > maxSets) {
    return (values: null, errors: {'sets': setsError});
  }
  final values = <WorkoutSet>[];
  final errors = <String, String>{};
  for (final (index, inputSet) in details.indexed) {
    final weight = parseWeight(inputSet.weight);
    final reps = parseWholeNumber(inputSet.reps, max: maxReps);
    if (weight == null) errors['weight-$index'] = weightError;
    if (reps == null) errors['reps-$index'] = repsError;
    if (weight != null && reps != null) {
      values.add((weight: weight, reps: reps));
    }
  }
  return (
    values: errors.isEmpty ? List.unmodifiable(values) : null,
    errors: errors,
  );
}

/// The weight in lb, or null if it is missing, not a number, 0 or less, or
/// above [maxWeight].
double? parseWeight(String text) {
  final value = double.tryParse(text.trim());
  if (value == null || !value.isFinite) return null;
  if (value <= 0 || value > maxWeight) return null;
  return value;
}

/// A whole number from 1 to [max], or null. "3.0" and "3.5" are rejected:
/// sets and reps are counts.
int? parseWholeNumber(String text, {required int max}) {
  final value = int.tryParse(text.trim());
  if (value == null || value < 1 || value > max) return null;
  return value;
}
