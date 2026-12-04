import '../../domain/models.dart';

class ExerciseCatalog {
  const ExerciseCatalog([this._exercises = _bundledExercises]);

  final List<Exercise> _exercises;

  List<Exercise> search(String query) {
    final normalizedQuery = _normalize(query);
    final words = normalizedQuery.split(' ').where((word) => word.isNotEmpty);
    final matches = _exercises.where((exercise) {
      final searchable = _normalize(
        '${exercise.name} ${exercise.aliases.join(' ')}',
      );
      return words.every(searchable.contains);
    }).toList();

    matches.sort((left, right) {
      final leftStarts = _normalize(left.name).startsWith(normalizedQuery);
      final rightStarts = _normalize(right.name).startsWith(normalizedQuery);
      if (leftStarts != rightStarts) return leftStarts ? -1 : 1;
      return left.name.toLowerCase().compareTo(right.name.toLowerCase());
    });
    return List.unmodifiable(matches);
  }

  Exercise? byId(String id) {
    for (final exercise in _exercises) {
      if (exercise.id == id) return exercise;
    }
    return null;
  }

  String nameOf(String id) {
    final exercise = byId(id);
    if (exercise != null) return exercise.name;
    return _normalize(id)
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  static String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim();
}

const _bundledExercises = <Exercise>[
  Exercise(
    id: 'bench_press',
    name: 'Bench Press',
    category: 'Chest',
    equipment: 'Barbell',
    aliases: ['flat bench', 'barbell bench press'],
  ),
  Exercise(
    id: 'incline_bench_press',
    name: 'Incline Bench Press',
    category: 'Chest',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'decline_bench_press',
    name: 'Decline Bench Press',
    category: 'Chest',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'dumbbell_bench_press',
    name: 'Dumbbell Bench Press',
    category: 'Chest',
    equipment: 'Dumbbell',
    aliases: ['db bench'],
  ),
  Exercise(
    id: 'incline_dumbbell_press',
    name: 'Incline Dumbbell Press',
    category: 'Chest',
    equipment: 'Dumbbell',
    aliases: ['incline db bench'],
  ),
  Exercise(
    id: 'dumbbell_fly',
    name: 'Dumbbell Fly',
    category: 'Chest',
    equipment: 'Dumbbell',
    aliases: ['chest fly', 'flyes'],
  ),
  Exercise(
    id: 'cable_fly',
    name: 'Cable Fly',
    category: 'Chest',
    equipment: 'Cable',
    aliases: ['cable crossover', 'flyes'],
  ),
  Exercise(
    id: 'chest_press_machine',
    name: 'Machine Chest Press',
    category: 'Chest',
    equipment: 'Machine',
  ),
  Exercise(
    id: 'pec_deck',
    name: 'Pec Deck',
    category: 'Chest',
    equipment: 'Machine',
    aliases: ['butterfly', 'machine chest fly'],
  ),
  Exercise(
    id: 'push_up',
    name: 'Push-Up',
    category: 'Chest',
    equipment: 'Bodyweight',
    aliases: ['pushup', 'push ups', 'pushups'],
  ),
  Exercise(
    id: 'weighted_push_up',
    name: 'Weighted Push-Up',
    category: 'Chest',
    equipment: 'Weight plate',
    aliases: ['weighted pushup', 'weighted pushups'],
  ),
  Exercise(
    id: 'chest_dip',
    name: 'Chest Dip',
    category: 'Chest',
    equipment: 'Parallel bars',
    aliases: ['dips'],
  ),
  Exercise(
    id: 'deadlift',
    name: 'Deadlift',
    category: 'Back',
    equipment: 'Barbell',
    aliases: ['conventional deadlift'],
  ),
  Exercise(
    id: 'romanian_deadlift',
    name: 'Romanian Deadlift',
    category: 'Back',
    equipment: 'Barbell',
    aliases: ['rdl'],
  ),
  Exercise(
    id: 'sumo_deadlift',
    name: 'Sumo Deadlift',
    category: 'Back',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'trap_bar_deadlift',
    name: 'Trap Bar Deadlift',
    category: 'Back',
    equipment: 'Trap bar',
    aliases: ['hex bar deadlift'],
  ),
  Exercise(
    id: 'barbell_row',
    name: 'Barbell Row',
    category: 'Back',
    equipment: 'Barbell',
    aliases: ['bent over row'],
  ),
  Exercise(
    id: 'pendlay_row',
    name: 'Pendlay Row',
    category: 'Back',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'dumbbell_row',
    name: 'Dumbbell Row',
    category: 'Back',
    equipment: 'Dumbbell',
    aliases: ['one arm row', 'single arm row', 'db row'],
  ),
  Exercise(
    id: 'chest_supported_row',
    name: 'Chest Supported Row',
    category: 'Back',
    equipment: 'Dumbbell',
  ),
  Exercise(
    id: 't_bar_row',
    name: 'T-Bar Row',
    category: 'Back',
    equipment: 'Barbell',
    aliases: ['tbar row', 'landmine row'],
  ),
  Exercise(
    id: 'seated_cable_row',
    name: 'Seated Cable Row',
    category: 'Back',
    equipment: 'Cable',
  ),
  Exercise(
    id: 'lat_pulldown',
    name: 'Lat Pulldown',
    category: 'Back',
    equipment: 'Cable',
    aliases: ['lat pull down'],
  ),
  Exercise(
    id: 'straight_arm_pulldown',
    name: 'Straight Arm Pulldown',
    category: 'Back',
    equipment: 'Cable',
    aliases: ['straight arm pull down'],
  ),
  Exercise(
    id: 'pull_up',
    name: 'Pull-Up',
    category: 'Back',
    equipment: 'Pull-up bar',
    aliases: ['pullup', 'pull ups', 'pullups'],
  ),
  Exercise(
    id: 'chin_up',
    name: 'Chin-Up',
    category: 'Back',
    equipment: 'Pull-up bar',
    aliases: ['chinup', 'chin ups', 'chinups'],
  ),
  Exercise(
    id: 'back_extension',
    name: 'Back Extension',
    category: 'Back',
    equipment: 'Roman chair',
    aliases: ['hyperextension'],
  ),
  Exercise(
    id: 'barbell_shrug',
    name: 'Barbell Shrug',
    category: 'Back',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'back_squat',
    name: 'Back Squat',
    category: 'Legs',
    equipment: 'Barbell',
    aliases: ['squat'],
  ),
  Exercise(
    id: 'front_squat',
    name: 'Front Squat',
    category: 'Legs',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'goblet_squat',
    name: 'Goblet Squat',
    category: 'Legs',
    equipment: 'Dumbbell',
  ),
  Exercise(
    id: 'hack_squat',
    name: 'Hack Squat',
    category: 'Legs',
    equipment: 'Machine',
  ),
  Exercise(
    id: 'bulgarian_split_squat',
    name: 'Bulgarian Split Squat',
    category: 'Legs',
    equipment: 'Dumbbell',
    aliases: ['rear foot elevated split squat'],
  ),
  Exercise(
    id: 'leg_press',
    name: 'Leg Press',
    category: 'Legs',
    equipment: 'Machine',
  ),
  Exercise(
    id: 'walking_lunge',
    name: 'Walking Lunge',
    category: 'Legs',
    equipment: 'Dumbbell',
    aliases: ['lunges'],
  ),
  Exercise(
    id: 'reverse_lunge',
    name: 'Reverse Lunge',
    category: 'Legs',
    equipment: 'Dumbbell',
    aliases: ['backward lunge'],
  ),
  Exercise(
    id: 'step_up',
    name: 'Step-Up',
    category: 'Legs',
    equipment: 'Dumbbell',
    aliases: ['stepup', 'step ups'],
  ),
  Exercise(
    id: 'leg_extension',
    name: 'Leg Extension',
    category: 'Legs',
    equipment: 'Machine',
  ),
  Exercise(
    id: 'leg_curl',
    name: 'Lying Leg Curl',
    category: 'Legs',
    equipment: 'Machine',
    aliases: ['hamstring curl'],
  ),
  Exercise(
    id: 'seated_leg_curl',
    name: 'Seated Leg Curl',
    category: 'Legs',
    equipment: 'Machine',
    aliases: ['seated hamstring curl'],
  ),
  Exercise(
    id: 'hip_thrust',
    name: 'Hip Thrust',
    category: 'Legs',
    equipment: 'Barbell',
    aliases: ['glute bridge'],
  ),
  Exercise(
    id: 'good_morning',
    name: 'Good Morning',
    category: 'Legs',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'calf_raise',
    name: 'Standing Calf Raise',
    category: 'Legs',
    equipment: 'Machine',
  ),
  Exercise(
    id: 'seated_calf_raise',
    name: 'Seated Calf Raise',
    category: 'Legs',
    equipment: 'Machine',
  ),
  Exercise(
    id: 'hip_abduction',
    name: 'Hip Abduction',
    category: 'Legs',
    equipment: 'Machine',
  ),
  Exercise(
    id: 'hip_adduction',
    name: 'Hip Adduction',
    category: 'Legs',
    equipment: 'Machine',
  ),
  Exercise(
    id: 'overhead_press',
    name: 'Overhead Press',
    category: 'Shoulders',
    equipment: 'Barbell',
    aliases: ['ohp', 'military press', 'shoulder press'],
  ),
  Exercise(
    id: 'dumbbell_shoulder_press',
    name: 'Dumbbell Shoulder Press',
    category: 'Shoulders',
    equipment: 'Dumbbell',
    aliases: ['db shoulder press'],
  ),
  Exercise(
    id: 'arnold_press',
    name: 'Arnold Press',
    category: 'Shoulders',
    equipment: 'Dumbbell',
  ),
  Exercise(
    id: 'lateral_raise',
    name: 'Lateral Raise',
    category: 'Shoulders',
    equipment: 'Dumbbell',
    aliases: ['side raise'],
  ),
  Exercise(
    id: 'cable_lateral_raise',
    name: 'Cable Lateral Raise',
    category: 'Shoulders',
    equipment: 'Cable',
  ),
  Exercise(
    id: 'front_raise',
    name: 'Front Raise',
    category: 'Shoulders',
    equipment: 'Dumbbell',
  ),
  Exercise(
    id: 'reverse_fly',
    name: 'Reverse Fly',
    category: 'Shoulders',
    equipment: 'Dumbbell',
    aliases: ['rear delt fly', 'flyes'],
  ),
  Exercise(
    id: 'face_pull',
    name: 'Face Pull',
    category: 'Shoulders',
    equipment: 'Cable',
  ),
  Exercise(
    id: 'upright_row',
    name: 'Upright Row',
    category: 'Shoulders',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'barbell_curl',
    name: 'Barbell Curl',
    category: 'Arms',
    equipment: 'Barbell',
    aliases: ['bicep curl', 'biceps curl'],
  ),
  Exercise(
    id: 'dumbbell_curl',
    name: 'Dumbbell Curl',
    category: 'Arms',
    equipment: 'Dumbbell',
    aliases: ['db curl', 'bicep curl', 'biceps curl'],
  ),
  Exercise(
    id: 'hammer_curl',
    name: 'Hammer Curl',
    category: 'Arms',
    equipment: 'Dumbbell',
  ),
  Exercise(
    id: 'incline_dumbbell_curl',
    name: 'Incline Dumbbell Curl',
    category: 'Arms',
    equipment: 'Dumbbell',
  ),
  Exercise(
    id: 'preacher_curl',
    name: 'Preacher Curl',
    category: 'Arms',
    equipment: 'EZ bar',
  ),
  Exercise(
    id: 'cable_curl',
    name: 'Cable Curl',
    category: 'Arms',
    equipment: 'Cable',
  ),
  Exercise(
    id: 'concentration_curl',
    name: 'Concentration Curl',
    category: 'Arms',
    equipment: 'Dumbbell',
  ),
  Exercise(
    id: 'triceps_pushdown',
    name: 'Triceps Pushdown',
    category: 'Arms',
    equipment: 'Cable',
    aliases: ['tricep pushdown', 'rope pushdown'],
  ),
  Exercise(
    id: 'skull_crusher',
    name: 'Skull Crusher',
    category: 'Arms',
    equipment: 'EZ bar',
    aliases: ['lying triceps extension'],
  ),
  Exercise(
    id: 'overhead_triceps_extension',
    name: 'Overhead Triceps Extension',
    category: 'Arms',
    equipment: 'Dumbbell',
    aliases: ['overhead tricep extension'],
  ),
  Exercise(
    id: 'close_grip_bench_press',
    name: 'Close Grip Bench Press',
    category: 'Arms',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'triceps_dip',
    name: 'Triceps Dip',
    category: 'Arms',
    equipment: 'Parallel bars',
    aliases: ['tricep dip', 'dips'],
  ),
  Exercise(
    id: 'wrist_curl',
    name: 'Wrist Curl',
    category: 'Arms',
    equipment: 'Dumbbell',
    aliases: ['forearm curl'],
  ),
  Exercise(
    id: 'cable_crunch',
    name: 'Cable Crunch',
    category: 'Core',
    equipment: 'Cable',
  ),
  Exercise(
    id: 'weighted_crunch',
    name: 'Weighted Crunch',
    category: 'Core',
    equipment: 'Weight plate',
  ),
  Exercise(
    id: 'hanging_leg_raise',
    name: 'Hanging Leg Raise',
    category: 'Core',
    equipment: 'Pull-up bar',
  ),
  Exercise(
    id: 'hanging_knee_raise',
    name: 'Hanging Knee Raise',
    category: 'Core',
    equipment: 'Pull-up bar',
  ),
  Exercise(
    id: 'ab_wheel_rollout',
    name: 'Ab Wheel Rollout',
    category: 'Core',
    equipment: 'Ab wheel',
    aliases: ['ab roller'],
  ),
  Exercise(
    id: 'russian_twist',
    name: 'Russian Twist',
    category: 'Core',
    equipment: 'Weight plate',
  ),
  Exercise(
    id: 'cable_woodchop',
    name: 'Cable Woodchop',
    category: 'Core',
    equipment: 'Cable',
    aliases: ['wood chop'],
  ),
  Exercise(
    id: 'kettlebell_swing',
    name: 'Kettlebell Swing',
    category: 'Full body',
    equipment: 'Kettlebell',
    aliases: ['kb swing'],
  ),
  Exercise(
    id: 'clean_and_press',
    name: 'Clean and Press',
    category: 'Full body',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'power_clean',
    name: 'Power Clean',
    category: 'Full body',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'thruster',
    name: 'Thruster',
    category: 'Full body',
    equipment: 'Barbell',
  ),
  Exercise(
    id: 'snatch',
    name: 'Snatch',
    category: 'Full body',
    equipment: 'Barbell',
  ),
];
