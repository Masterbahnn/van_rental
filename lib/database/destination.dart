import 'database.dart';

class Destination {
  final int id;
  final String code;
  final String from;
  final String to;
  final int kilometers;

  Destination({
    this.id = 0,
    String? code,
    required this.from,
    required this.to,
    required this.kilometers,
  }) : code = code ?? generateRecordCode('DES');

  factory Destination.fromJson(Map<String, dynamic> json) => Destination(
    id: _number(json['destination_id']),
    code: '${json['destination_code'] ?? ''}',
    from: '${json['destination_from'] ?? ''}',
    to: '${json['destination_to'] ?? ''}',
    kilometers: _number(json['destination_kilometers']),
  );

  Map<String, dynamic> toJson() => {
    'code': code,
    'from': from,
    'to': to,
    'kilometers': kilometers,
  };

  static Future<List<Destination>> fetchAll({String query = ''}) async {
    final rows = await DatabaseApi.get(
      '/api/destinations',
      query: {'query': query.trim()},
    ) as List<dynamic>;
    return rows
        .map((row) => Destination.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  Future<void> add() async {
    await DatabaseApi.post('/api/destinations', toJson());
  }

  Future<bool> edit() async {
    final result = await DatabaseApi.patch(
      '/api/destinations/$id',
      toJson()..remove('code'),
    ) as Map<String, dynamic>;
    return result['updated'] == true;
  }

  Future<bool> delete() async {
    final result = await DatabaseApi.delete(
      '/api/destinations/$id',
    ) as Map<String, dynamic>;
    return result['deleted'] == true;
  }
}

int _number(dynamic value) => value is int ? value : int.parse('$value');
