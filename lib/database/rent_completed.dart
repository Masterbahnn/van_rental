import 'database.dart';

class RentCompleted {
  static const statuses = [
    'Denied',
    'Occupied',
    'Returned',
    'On situation',
    'Waiting Driver Confirmation',
  ];
  static const driverStatuses = ['Occupied', 'Returned', 'On situation'];

  final int id;
  final int requestId;
  final double amountTendered;
  final int discount;
  final double change;
  final String unitStatus;
  final String notes;

  RentCompleted({
    this.id = 0,
    required this.requestId,
    required this.amountTendered,
    this.discount = 0,
    this.change = 0,
    this.unitStatus = 'Occupied',
    this.notes = '',
  });

  static Future<List<RentCompletedDetails>> fetchAll() => _fetchDetails();

  static Future<List<RentCompletedDetails>> fetchForDriver(
    int driverAccountId,
  ) {
    if (driverAccountId <= 0) {
      throw ArgumentError.value(driverAccountId, 'driverAccountId');
    }
    return _fetchDetails();
  }

  static Future<List<RentCompletedDetails>> fetchPendingConfirmations(
    int driverAccountId,
  ) {
    if (driverAccountId <= 0) {
      throw ArgumentError.value(driverAccountId, 'driverAccountId');
    }
    return _fetchDetails(scope: 'confirmations');
  }

  static Future<List<RentCompletedDetails>> _fetchDetails({
    String? scope,
  }) async {
    final rows = await DatabaseApi.get(
      '/api/rent-completed',
      query: scope == null ? null : {'scope': scope},
    ) as List<dynamic>;
    return rows
        .map(
          (item) => RentCompletedDetails.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  static Future<void> recordDecision({
    required int requestId,
    required int unitId,
    required String status,
    int? driverAccountId,
    double amountTendered = 0,
    int discount = 0,
    double change = 0,
    String notes = '',
  }) async {
    if (status != 'Denied' &&
        status != 'Occupied' &&
        status != 'Waiting Driver Confirmation') {
      throw ArgumentError.value(status, 'status');
    }
    if (status == 'Denied' && driverAccountId != null) {
      throw ArgumentError.value(
        driverAccountId,
        'driverAccountId',
        'A denied request cannot change its assigned driver.',
      );
    }
    if (status == 'Waiting Driver Confirmation' && driverAccountId == null) {
      throw ArgumentError.value(
        driverAccountId,
        'driverAccountId',
        'A driver must be assigned before requesting confirmation.',
      );
    }
    if (driverAccountId != null && driverAccountId <= 0) {
      throw ArgumentError.value(driverAccountId, 'driverAccountId');
    }
    if (amountTendered < 0 || !amountTendered.isFinite) {
      throw ArgumentError.value(amountTendered, 'amountTendered');
    }
    if (discount < 0 || discount > 100) {
      throw ArgumentError.value(discount, 'discount');
    }
    if (change < 0 || !change.isFinite) {
      throw ArgumentError.value(change, 'change');
    }
    final normalizedNotes = notes.trim();
    _validateRentNotes(normalizedNotes);
    await DatabaseApi.post('/api/rent-completed/decision', {
      'requestId': requestId,
      'unitId': unitId,
      'status': status,
      'driverAccountId': driverAccountId,
      'amountTendered': amountTendered,
      'discount': discount,
      'change': change,
      'notes': normalizedNotes,
    });
  }

  Future<void> updateUnitStatus(String status) async {
    if (!statuses.contains(status) || status == 'Waiting Driver Confirmation') {
      throw ArgumentError.value(status, 'status');
    }
    if (unitStatus == 'Returned' && status != unitStatus) {
      throw StateError('A returned rental cannot be changed.');
    }
    await DatabaseApi.patch('/api/rent-completed/$id/status', {
      'status': status,
    });
  }

  Future<bool> updateAssignedDriverStatus({
    required int driverAccountId,
    required String status,
  }) async {
    if (driverAccountId <= 0) {
      throw ArgumentError.value(driverAccountId, 'driverAccountId');
    }
    if (!driverStatuses.contains(status)) {
      throw ArgumentError.value(status, 'status');
    }
    if (unitStatus == 'Returned' && status != unitStatus) {
      throw StateError('A returned rental cannot be changed.');
    }
    final response = await DatabaseApi.patch('/api/rent-completed/$id/status', {
      'status': status,
    });
    return response is! Map || response['notificationQueued'] != false;
  }

  Future<bool> confirmByDriver({
    required int driverAccountId,
    required bool accepted,
  }) async {
    if (id <= 0) throw ArgumentError.value(id, 'id');
    if (driverAccountId <= 0) {
      throw ArgumentError.value(driverAccountId, 'driverAccountId');
    }
    if (unitStatus != 'Waiting Driver Confirmation') {
      throw StateError('This rental is not waiting for driver confirmation.');
    }
    final response = await DatabaseApi.patch(
      '/api/rent-completed/$id/driver-confirmation',
      {'accepted': accepted},
    );
    return response is! Map || response['notificationQueued'] != false;
  }
}

void _validateRentNotes(String notes) {
  if (notes.runes.length > 255) {
    throw ArgumentError.value(
      notes,
      'notes',
      'Must be 255 characters or fewer.',
    );
  }
}

int _integer(dynamic value) =>
    value is int ? value : int.parse(value.toString());

double _decimal(dynamic value) =>
    value is num ? value.toDouble() : double.parse(value.toString());

double? _optionalDouble(dynamic value) =>
    value == null ? null : _decimal(value);

DateTime? _date(dynamic value) =>
    value == null ? null : DateTime.parse(value.toString());

class RentCompletedDetails {
  final int id;
  final DateTime? createdAt;
  final DateTime? requestCreatedAt;
  final int requestId;
  final String requestCode;
  final int unitId;
  final String unitName;
  final String unitCode;
  final String plateNumber;
  final String customerName;
  final String? customerContact;
  final String driverName;
  final String? driverFirstName;
  final String? driverLastName;
  final String? driverEmail;
  final String? driverContact;
  final double? driverAverageRating;
  final int driverRatingCount;
  final int days;
  final int passengerCount;
  final double rate;
  final String? destinationFrom;
  final String? destinationTo;
  final double amountTendered;
  final int discount;
  final double change;
  final String unitStatus;
  final String notes;

  const RentCompletedDetails({
    required this.id,
    this.createdAt,
    this.requestCreatedAt,
    required this.requestId,
    required this.requestCode,
    required this.unitId,
    required this.unitName,
    required this.unitCode,
    required this.plateNumber,
    required this.customerName,
    this.customerContact,
    required this.driverName,
    this.driverFirstName,
    this.driverLastName,
    this.driverEmail,
    this.driverContact,
    required this.driverAverageRating,
    required this.driverRatingCount,
    required this.days,
    this.passengerCount = 0,
    required this.rate,
    this.destinationFrom,
    this.destinationTo,
    required this.amountTendered,
    required this.discount,
    required this.change,
    required this.unitStatus,
    this.notes = '',
  });

  factory RentCompletedDetails.fromJson(Map<String, dynamic> row) =>
      RentCompletedDetails(
        id: _integer(row['rent_id']),
        createdAt: _date(row['rent_created_at']),
        requestCreatedAt: _date(row['request_created_at']),
        requestId: _integer(row['req_id']),
        requestCode: '${row['req_code'] ?? ''}',
        unitId: _integer(row['unit_id']),
        unitName: row['unit_name']?.toString() ?? 'Unavailable',
        unitCode: row['unit_code']?.toString() ?? 'Unavailable',
        plateNumber: row['unit_plate_number']?.toString() ?? 'Unavailable',
        customerName: '${row['first_name'] ?? ''} ${row['last_name'] ?? ''}'
            .trim(),
        customerContact: row['customer_contact']?.toString(),
        driverName:
            '${row['driver_first_name'] ?? ''} ${row['driver_last_name'] ?? ''}'
                .trim(),
        driverFirstName: row['driver_first_name']?.toString(),
        driverLastName: row['driver_last_name']?.toString(),
        driverEmail: row['driver_email']?.toString(),
        driverContact: row['driver_contact']?.toString(),
        driverAverageRating: _optionalDouble(row['driver_average_rating']),
        driverRatingCount: _integer(row['driver_rating_count'] ?? 0),
        days: _integer(row['req_days']),
        passengerCount: _integer(row['req_passenger_count']),
        rate: _decimal(row['req_rate']),
        destinationFrom: row['destination_from']?.toString(),
        destinationTo: row['destination_to']?.toString(),
        amountTendered: _decimal(row['rent_amount_tendered']),
        discount: _integer(row['rent_discount']),
        change: _decimal(row['rent_change']),
        unitStatus: row['rent_unit_status']?.toString() ?? 'Pending',
        notes: row['rent_notes']?.toString() ?? '',
      );

  double get total => rate * days;

  List<String> get driverStatusOptions => unitStatus == 'Returned'
      ? const ['Returned']
      : RentCompleted.driverStatuses;
}
