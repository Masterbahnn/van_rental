import 'database.dart';

class RentRequest {
  final int id;
  final String code;
  final int accountId;
  final int unitId;
  final int destinationId;
  final int driverAccountId;
  final int passengerCount;
  final int days;
  final double rate;

  RentRequest({
    this.id = 0,
    String? code,
    required this.accountId,
    required this.unitId,
    required this.destinationId,
    required this.driverAccountId,
    required this.passengerCount,
    required this.days,
    required this.rate,
  }) : code = code ?? generateRecordCode('REQ');

  Map<String, dynamic> toJson() => {
    'code': code,
    'accountId': accountId,
    'unitId': unitId,
    'destinationId': destinationId,
    'driverAccountId': driverAccountId,
    'passengerCount': passengerCount,
    'days': days,
    'rate': rate,
  };

  static Future<List<RentRequestDetails>> fetchForAccount(int accountId) {
    if (accountId <= 0) {
      throw ArgumentError.value(accountId, 'accountId');
    }
    return _fetchDetails();
  }

  static Future<List<RentRequestDetails>> fetchForManagement() =>
      _fetchDetails(scope: 'management');

  static Future<List<RentRequestDetails>> fetchForDriver() =>
      _fetchDetails(scope: 'driver');

  static Future<List<RentRequestDetails>> _fetchDetails({String? scope}) async {
    final rows = await DatabaseApi.get(
      '/api/rent-requests',
      query: scope == null ? null : {'scope': scope},
    ) as List<dynamic>;
    return rows
        .map((row) => RentRequestDetails.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> add() async {
    if (driverAccountId <= 0) {
      throw ArgumentError.value(driverAccountId, 'driverAccountId');
    }
    await DatabaseApi.post('/api/rent-requests', toJson());
  }

  Future<bool> edit() async {
    if (driverAccountId <= 0) {
      throw ArgumentError.value(driverAccountId, 'driverAccountId');
    }
    final result = await DatabaseApi.patch(
      '/api/rent-requests/$id',
      toJson()..remove('code'),
    ) as Map<String, dynamic>;
    return result['updated'] == true;
  }

  Future<bool> delete() async {
    final result = await DatabaseApi.delete(
      '/api/rent-requests/$id',
    ) as Map<String, dynamic>;
    return result['deleted'] == true;
  }
}

String _driverName(String? firstName, String? lastName) {
  final name = '${firstName ?? ''} ${lastName ?? ''}'.trim();
  return name.isEmpty ? '' : name;
}

int? _integer(dynamic value) => value == null
    ? null
    : value is int
    ? value
    : int.tryParse('$value');

double? _decimal(dynamic value) => value == null
    ? null
    : value is num
    ? value.toDouble()
    : double.tryParse('$value');

class RentRequestDetails {
  final int id;
  final String code;
  final DateTime? createdAt;
  final DateTime? completedAt;
  final int passengerCount;
  final int days;
  final double rate;
  final int? unitId;
  final String? customerName;
  final String? customerEmail;
  final String? customerContact;
  final int? driverAccountId;
  final String? driverName;
  final double? driverAverageRating;
  final int driverRatingCount;
  final String? unitName;
  final String? unitCode;
  final String? plateNumber;
  final String? destinationFrom;
  final String? destinationTo;
  final int? kilometers;
  final String status;
  final double? amountTendered;
  final int? discount;
  final double? change;
  final String? rentNotes;
  final String? driverFirstName;
  final String? driverLastName;
  final String? driverEmail;
  final String? driverContact;

  const RentRequestDetails({
    required this.id,
    required this.code,
    this.createdAt,
    this.completedAt,
    required this.passengerCount,
    required this.days,
    required this.rate,
    this.unitId,
    this.customerName,
    this.customerEmail,
    this.customerContact,
    this.driverAccountId,
    this.driverName,
    this.driverAverageRating,
    this.driverRatingCount = 0,
    required this.unitName,
    required this.unitCode,
    required this.plateNumber,
    required this.destinationFrom,
    required this.destinationTo,
    required this.kilometers,
    this.status = 'Pending',
    this.amountTendered,
    this.discount,
    this.change,
    this.rentNotes,
    this.driverFirstName,
    this.driverLastName,
    this.driverEmail,
    this.driverContact,
  });

  factory RentRequestDetails.fromJson(Map<String, dynamic> row) {
    final createdAt = row['request_created_at'];
    final completedAt = row['rent_created_at'];
    return RentRequestDetails(
      id: _integer(row['req_id']) ?? 0,
      code: '${row['req_code'] ?? ''}',
      createdAt: createdAt == null
          ? null
          : DateTime.parse(createdAt.toString()),
      completedAt: completedAt == null
          ? null
          : DateTime.parse(completedAt.toString()),
      driverAccountId: _integer(row['req_driver']),
      driverName: _driverName(
        row['driver_first_name']?.toString(),
        row['driver_last_name']?.toString(),
      ),
      driverFirstName: row['driver_first_name']?.toString(),
      driverLastName: row['driver_last_name']?.toString(),
      driverEmail: row['driver_email']?.toString(),
      driverContact: row['driver_contact']?.toString(),
      driverAverageRating: _decimal(row['driver_average_rating']),
      driverRatingCount: _integer(row['driver_rating_count']) ?? 0,
      passengerCount: _integer(row['req_passenger_count']) ?? 0,
      days: _integer(row['req_days']) ?? 0,
      rate: _decimal(row['req_rate']) ?? 0,
      unitId: _integer(row['unit_id']),
      customerName: '${row['first_name'] ?? ''} ${row['last_name'] ?? ''}'
          .trim(),
      customerEmail: row['account_email']?.toString(),
      customerContact: row['contact_no']?.toString(),
      unitName: row['unit_name']?.toString(),
      unitCode: row['unit_code']?.toString(),
      plateNumber: row['unit_plate_number']?.toString(),
      destinationFrom: row['destination_from']?.toString(),
      destinationTo: row['destination_to']?.toString(),
      kilometers: _integer(row['destination_kilometers']),
      status: row['request_status']?.toString() ?? 'Pending',
      amountTendered: _decimal(row['rent_amount_tendered']),
      discount: _integer(row['rent_discount']),
      change: _decimal(row['rent_change']),
      rentNotes: row['rent_notes']?.toString(),
    );
  }
}
