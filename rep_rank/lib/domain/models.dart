/// Supabase identity used to scope local storage and synchronization.
class Account {
  const Account({required this.id, this.email});

  final String id;
  final String? email;
}

class ExerciseEntry {
  const ExerciseEntry({
    required this.id,
    required this.userId,
    required this.sessionId,
    required this.exerciseId, 
    required this.weight,
    required this.sets,
    required this.reps,
    required this.createdAt,
    required this.updatedAt,
    this.deleted = false,
  });

  final String id;
  final String userId;
  final String sessionId;
  final String exerciseId;
  final double weight;
  final int sets;
  final int reps;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool deleted;
}
