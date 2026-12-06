import 'database.dart';

class ExperienceRating {
  static const experienceTypes = [
    'experience',
    'van unit',
    'transaction',
    'visit',
    'development',
  ];

  final int id;
  final int raterAccountId;
  final int rating;
  final String experienceType;
  final String? description;

  ExperienceRating({
    this.id = 0,
    required this.raterAccountId,
    required this.rating,
    required this.experienceType,
    this.description,
  });

  void _validate() {
    if (raterAccountId <= 0) {
      throw ArgumentError.value(raterAccountId, 'raterAccountId');
    }
    if (rating < 1 || rating > 5) {
      throw ArgumentError.value(rating, 'rating');
    }
    if (!experienceTypes.contains(experienceType)) {
      throw ArgumentError.value(experienceType, 'experienceType');
    }
    if (description != null && description!.length > 255) {
      throw ArgumentError.value(description, 'description');
    }
  }

  Map<String, dynamic> toJson() => {
    'raterAccountId': raterAccountId,
    'rating': rating,
    'experienceType': experienceType,
    'description': description,
  };

  static Future<List<ExperienceFeedback>> fetchAll() async {
    final rows =
        await DatabaseApi.get('/api/experience-ratings') as List<dynamic>;
    return rows.map((item) {
      final row = item as Map<String, dynamic>;
      final firstName = row['first_name']?.toString() ?? '';
      final lastName = row['last_name']?.toString() ?? '';
      return ExperienceFeedback(
        id: _int(row['feedback_id']),
        raterAccountId: _int(row['rater_account_id']),
        raterName: '$firstName $lastName'.trim(),
        raterEmail: row['account_email']?.toString() ?? '',
        rating: _int(row['rating']),
        experienceType: row['experience_type']?.toString() ?? '',
        description: row['feedback_description']?.toString(),
      );
    }).toList();
  }

  Future<void> add() async {
    _validate();
    await DatabaseApi.post('/api/experience-ratings', toJson());
  }

  Future<bool> edit() async {
    _validate();
    final result = await DatabaseApi.put(
      '/api/experience-ratings/$id',
      toJson(),
    ) as Map<String, dynamic>;
    return result['updated'] == true;
  }

  Future<bool> delete() async {
    final result = await DatabaseApi.delete(
      '/api/experience-ratings/$id',
    ) as Map<String, dynamic>;
    return result['deleted'] == true;
  }
}

int _int(dynamic value) => value is int ? value : int.parse('$value');

class ExperienceFeedback {
  final int id;
  final int raterAccountId;
  final String raterName;
  final String raterEmail;
  final int rating;
  final String experienceType;
  final String? description;

  const ExperienceFeedback({
    required this.id,
    required this.raterAccountId,
    required this.raterName,
    required this.raterEmail,
    required this.rating,
    required this.experienceType,
    required this.description,
  });
}
