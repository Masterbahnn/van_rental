import 'database.dart';

class DriverRating {
  final int id;
  final int raterAccountId;
  final int driverAccountId;
  final int rating;
  final String? description;

  DriverRating({
    this.id = 0,
    required this.raterAccountId,
    required this.driverAccountId,
    required this.rating,
    this.description,
  });

  Map<String, dynamic> toJson() => {
    'raterAccountId': raterAccountId,
    'driverAccountId': driverAccountId,
    'rating': rating,
    'description': description,
  };

  static Future<List<DriverFeedbackDetails>> fetchAll() => _fetch();

  static Future<List<DriverSummary>> fetchDriverSummaries({
    String query = '',
  }) async {
    final rows = await DatabaseApi.get(
      '/api/driver-ratings',
      query: {'summaries': 'true', 'query': query.trim()},
    ) as List<dynamic>;
    return rows.map((item) {
      final row = item as Map<String, dynamic>;
      final firstName = row['first_name']?.toString() ?? '';
      final lastName = row['last_name']?.toString() ?? '';
      return DriverSummary(
        id: _int(row['account_id']),
        accountCode: row['account_code']?.toString() ?? '',
        accountType: row['account_type']?.toString() ?? 'driver',
        firstName: firstName,
        lastName: lastName,
        name: '$firstName $lastName'.trim(),
        email: row['account_email']?.toString() ?? '',
        contactNo: row['contact_no']?.toString() ?? '',
        address: row['address']?.toString() ?? '',
        ratingCount: _int(row['rating_count']),
        averageRating: _nullableDouble(row['average_rating']),
      );
    }).toList();
  }

  static Future<List<DriverFeedbackDetails>> fetchForDriver(int driverId) {
    if (driverId <= 0) throw ArgumentError.value(driverId, 'driverId');
    return _fetch(driverId: driverId);
  }

  static Future<List<DriverFeedbackDetails>> _fetch({int? driverId}) async {
    final rows = await DatabaseApi.get(
      '/api/driver-ratings',
      query: driverId == null ? null : {'driverId': '$driverId'},
    ) as List<dynamic>;
    return rows.map((item) {
      final row = item as Map<String, dynamic>;
      final raterName = [
        row['rater_first_name']?.toString(),
        row['rater_last_name']?.toString(),
      ].whereType<String>().where((name) => name.isNotEmpty).join(' ');
      final driverName = [
        row['driver_first_name']?.toString(),
        row['driver_last_name']?.toString(),
      ].whereType<String>().where((name) => name.isNotEmpty).join(' ');
      return DriverFeedbackDetails(
        id: _int(row['rd_id']),
        raterAccountId: _int(row['rater_account_id']),
        raterName: raterName,
        raterEmail: row['rater_email']?.toString() ?? '',
        driverAccountId: _int(row['driver_account_id']),
        driverName: driverName,
        rating: _int(row['rating']),
        description: row['rd_description']?.toString(),
      );
    }).toList();
  }

  Future<void> add() async {
    if (raterAccountId <= 0 || driverAccountId <= 0) {
      throw ArgumentError('Rater and driver account IDs must be positive.');
    }
    if (rating < 1 || rating > 5) {
      throw ArgumentError.value(rating, 'rating');
    }
    await DatabaseApi.post('/api/driver-ratings', toJson());
  }

  Future<bool> edit() async {
    final result = await DatabaseApi.put(
      '/api/driver-ratings/$id',
      toJson(),
    ) as Map<String, dynamic>;
    return result['updated'] == true;
  }

  Future<bool> delete() async {
    final result = await DatabaseApi.delete(
      '/api/driver-ratings/$id',
    ) as Map<String, dynamic>;
    return result['deleted'] == true;
  }
}

int _int(dynamic value) => value is int ? value : int.parse('$value');

double? _nullableDouble(dynamic value) => value == null
    ? null
    : value is num
    ? value.toDouble()
    : double.tryParse('$value');

class DriverSummary {
  final int id;
  final String accountCode;
  final String accountType;
  final String firstName;
  final String lastName;
  final String name;
  final String email;
  final String contactNo;
  final String address;
  final int ratingCount;
  final double? averageRating;

  const DriverSummary({
    required this.id,
    required this.accountCode,
    this.accountType = 'driver',
    this.firstName = '',
    this.lastName = '',
    required this.name,
    required this.email,
    this.contactNo = '',
    this.address = '',
    required this.ratingCount,
    required this.averageRating,
  });

  String get displayName => name.isNotEmpty ? name : email;
}

class DriverFeedbackDetails {
  final int id;
  final int raterAccountId;
  final String raterName;
  final String raterEmail;
  final int driverAccountId;
  final String driverName;
  final int rating;
  final String? description;

  const DriverFeedbackDetails({
    required this.id,
    required this.raterAccountId,
    required this.raterName,
    required this.raterEmail,
    required this.driverAccountId,
    required this.driverName,
    required this.rating,
    required this.description,
  });
}
