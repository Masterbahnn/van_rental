import 'database.dart';

class Account {
  static const systemNotificationEmail = 'jakelakeshore250@gmail.com';

  static List<String> notificationRecipients(List<String> recipients) {
    final result = <String>[];
    final seen = <String>{};

    for (final recipient in [...recipients, systemNotificationEmail]) {
      final email = recipient.trim();
      final key = email.toLowerCase();
      if (email.isNotEmpty && seen.add(key)) {
        result.add(
          key == systemNotificationEmail ? systemNotificationEmail : email,
        );
      }
    }

    result.sort(
      (first, second) => first.toLowerCase().compareTo(second.toLowerCase()),
    );
    return result;
  }

  int id;
  String accountCode;
  String accountType;
  String email;
  String firstName;
  String lastName;
  String contactNo;
  String address;
  String? accessToken;

  Account({
    this.id = 0,
    this.accountCode = '',
    this.accountType = 'client',
    required this.email,
    this.firstName = '',
    this.lastName = '',
    this.contactNo = '',
    this.address = '',
    this.accessToken,
  });

  factory Account.fromJson(Map<String, dynamic> json) => Account(
    id: _asInt(json['id']),
    accountCode: '${json['accountCode'] ?? ''}',
    accountType: '${json['accountType'] ?? 'client'}',
    email: '${json['email'] ?? ''}',
    firstName: '${json['firstName'] ?? ''}',
    lastName: '${json['lastName'] ?? ''}',
    contactNo: '${json['contactNo'] ?? ''}',
    address: '${json['address'] ?? ''}',
  );

  Map<String, dynamic> toJson() => {
    'email': email,
    'firstName': firstName,
    'lastName': lastName,
    'contactNo': contactNo,
    'address': address,
  };

  void _apply(Account account) {
    id = account.id;
    accountCode = account.accountCode;
    accountType = account.accountType;
    email = account.email;
    firstName = account.firstName;
    lastName = account.lastName;
    contactNo = account.contactNo;
    address = account.address;
  }

  Future<String> fetchAccount(String password) async {
    try {
      final result = await DatabaseApi.post('/api/auth/login', {
        'email': email,
        'password': password,
      }) as Map<String, dynamic>;
      final account = Account.fromJson(
        result['account'] as Map<String, dynamic>,
      );
      accessToken = result['token'] as String?;
      DatabaseApi.setAccessToken(accessToken);
      _apply(account);
      return 'true';
    } on ApiException catch (error) {
      if (error.statusCode == 401) return 'Incorrect password';
      return 'Error fetching account: ${error.message}';
    } catch (error) {
      return 'Error fetching account: $error';
    }
  }

  static Future<List<Account>> fetchAll() async {
    final rows = await DatabaseApi.get('/api/accounts') as List<dynamic>;
    return rows
        .map((row) => Account.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  static Future<List<String>> fetchManagementEmails() async {
    final emails = await DatabaseApi.get(
      '/api/accounts/management-emails',
    ) as List<dynamic>;
    return notificationRecipients(emails.cast<String>());
  }

  static Future<List<Account>> searchDrivers({String query = ''}) async {
    final rows = await DatabaseApi.get(
      '/api/accounts/drivers',
      query: {'query': query.trim()},
    ) as List<dynamic>;
    return rows
        .map((row) => Account.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  static Future<Account?> fetchById(int accountId) async {
    final account = await DatabaseApi.get('/api/accounts/$accountId');
    return Account.fromJson(account as Map<String, dynamic>);
  }

  Future<bool> assignAccountType(
    String newAccountType, {
    required Account assignedBy,
  }) async {
    const allowedTypes = {'client', 'driver', 'manager', 'admin'};
    if (!allowedTypes.contains(newAccountType)) {
      throw ArgumentError.value(newAccountType, 'newAccountType');
    }
    if (assignedBy.accountType != 'admin' || id == assignedBy.id) return false;
    final result = await DatabaseApi.patch('/api/accounts/$id/type', {
      'accountType': newAccountType,
    }) as Map<String, dynamic>;
    return result['updated'] == true;
  }

  Future<bool> claimFirstLoginNotification() async {
    if (id <= 0) throw ArgumentError.value(id, 'id');
    final result = await DatabaseApi.post(
      '/api/accounts/$id/first-login/claim',
    ) as Map<String, dynamic>;
    return result['claimed'] == true;
  }

  Future<void> releaseFirstLoginNotification() async {
    if (id <= 0) throw ArgumentError.value(id, 'id');
    await DatabaseApi.delete('/api/accounts/$id/first-login/claim');
  }

  Future<bool> editAccount() async {
    final result = await DatabaseApi.patch(
      '/api/accounts/$id',
      toJson(),
    ) as Map<String, dynamic>;
    return result['updated'] == true;
  }

  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final result = await DatabaseApi.patch('/api/accounts/$id/password', {
      'currentPassword': currentPassword,
      'newPassword': newPassword,
    }) as Map<String, dynamic>;
    return result['changed'] == true;
  }

  Future<bool> deleteAccount() async {
    final result =
        await DatabaseApi.delete('/api/accounts/$id') as Map<String, dynamic>;
    return result['deleted'] == true;
  }
}

int generateAccountCode() => DateTime.now().millisecondsSinceEpoch;

Future<String> addAccount(
  String email,
  String firstName,
  String lastName,
  String contactNo,
  String password,
  String address,
) async {
  try {
    await DatabaseApi.post('/api/auth/signup', {
      'email': email,
      'firstName': firstName,
      'lastName': lastName,
      'contactNo': contactNo,
      'password': password,
      'address': address,
    });
    return 'true';
  } on ApiException catch (error) {
    return 'Error adding account: ${error.message}';
  } catch (error) {
    return 'Error adding account: $error';
  }
}

int _asInt(dynamic value) => value is int ? value : int.parse('$value');
