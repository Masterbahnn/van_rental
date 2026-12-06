import '../database/account.dart';
import '../database/destination.dart';
import '../database/rent_request.dart';
import '../database/unit.dart';

String buildRentRequestEmailBody({
  required Account requester,
  required RentRequest request,
  required Unit unit,
  required Destination destination,
  required String driverName,
}) {
  final requesterName = '${requester.firstName} ${requester.lastName}'.trim();
  return [
    'A new rental request has been submitted.',
    '',
    'Request code: ${request.code}',
    'Requested by: ${requesterName.isEmpty ? requester.email : requesterName}',
    'Email: ${requester.email}',
    if (requester.contactNo.isNotEmpty) 'Contact: ${requester.contactNo}',
    'Unit: ${unit.name} (${unit.code})',
    'Driver: ${driverName.isEmpty ? 'Unavailable' : driverName}',
    'Route: ${destination.from} to ${destination.to}',
    'Passengers: ${request.passengerCount}',
    'Rental days: ${request.days}',
    'Rate per day: ${request.rate.toStringAsFixed(2)}',
  ].join('\n');
}

Uri buildRentRequestEmailUri({
  required Account requester,
  required List<String> managementEmails,
  required RentRequest request,
  required Unit unit,
  required Destination destination,
  required String driverName,
}) {
  final body = buildRentRequestEmailBody(
    requester: requester,
    request: request,
    unit: unit,
    destination: destination,
    driverName: driverName,
  );

  return Uri(
    scheme: 'mailto',
    path: requester.email,
    queryParameters: {
      'cc': managementEmails.join(','),
      'subject': 'Rental request ${request.code}',
      'body': body,
    },
  );
}

({String subject, String body}) buildRentRequestDecisionEmail({
  required RentRequestDetails request,
  required bool approved,
  String notes = '',
  String? assignedDriverName,
}) {
  final decision = approved ? 'approved' : 'denied';
  final customerName = request.customerName?.trim();
  final greeting = customerName == null || customerName.isEmpty
      ? 'Hello,'
      : 'Hello $customerName,';
  final route = [
    request.destinationFrom,
    request.destinationTo,
  ].whereType<String>().join(' to ');
  final driverName = (assignedDriverName ?? request.driverName)?.trim();

  return (
    subject: 'Rental request ${request.code} $decision',
    body: [
      greeting,
      '',
      'Your rental request ${request.code} has been $decision.',
      if (request.unitName?.isNotEmpty == true)
        'Unit: ${request.unitName}'
            '${request.unitCode?.isNotEmpty == true ? ' (${request.unitCode})' : ''}',
      if (route.isNotEmpty) 'Route: $route',
      'Rental days: ${request.days}',
      'Rate per day: ${request.rate.toStringAsFixed(2)}',
      if (approved)
        'Rental total: ${(request.rate * request.days).toStringAsFixed(2)}',
      if (approved && driverName?.isNotEmpty == true)
        'Assigned driver: $driverName',
      if (notes.trim().isNotEmpty) 'Notes: ${notes.trim()}',
    ].join('\n'),
  );
}
