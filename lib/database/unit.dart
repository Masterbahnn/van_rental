import 'database.dart';

class Unit {
  final int id;
  final String code;
  final String plateNumber;
  final String name;
  final String? description;
  final String status;
  final int passengerMax;
  final double price;
  final String pictureRef;

  Unit({
    this.id = 0,
    String? code,
    required this.plateNumber,
    required this.name,
    this.description,
    this.status = 'active',
    required this.passengerMax,
    required this.price,
    required this.pictureRef,
  }) : code = code ?? generateRecordCode('UNIT');

  factory Unit.fromJson(Map<String, dynamic> json) => Unit(
    id: _number(json['unit_id']),
    code: '${json['unit_code'] ?? ''}',
    plateNumber: '${json['unit_plate_number'] ?? ''}',
    name: '${json['unit_name'] ?? ''}',
    description: json['unit_description']?.toString(),
    status: '${json['unit_status'] ?? 'active'}',
    passengerMax: _number(json['unit_passenger_max']),
    price: _double(json['unit_price']),
    pictureRef: '${json['unit_picture_ref'] ?? ''}',
  );

  Map<String, dynamic> toJson() => {
    'code': code,
    'plateNumber': plateNumber,
    'name': name,
    'description': description,
    'status': status,
    'passengerMax': passengerMax,
    'price': price,
    'pictureRef': pictureRef,
  };

  static Future<List<Unit>> fetchAll({bool availableOnly = false}) async {
    final rows = await DatabaseApi.get(
      '/api/units',
      query: {'availableOnly': '$availableOnly'},
    ) as List<dynamic>;
    return rows
        .map((row) => Unit.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> add() async {
    await DatabaseApi.post('/api/units', toJson());
  }

  Future<bool> edit() async {
    final result = await DatabaseApi.patch(
      '/api/units/$id',
      toJson()..remove('code'),
    ) as Map<String, dynamic>;
    return result['updated'] == true;
  }

  Future<bool> delete() async {
    final result =
        await DatabaseApi.delete('/api/units/$id') as Map<String, dynamic>;
    return result['deleted'] == true;
  }
}

int _number(dynamic value) => value is int ? value : int.parse('$value');

double _double(dynamic value) =>
    value is num ? value.toDouble() : double.parse('$value');
