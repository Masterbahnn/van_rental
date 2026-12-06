import 'package:flutter/material.dart';

import '../../auth_page.dart';
import '../../database/account.dart';
import '../../database/unit.dart';
import '../management/unit_picture.dart';
import 'util.dart';

class UnitInfoScreen extends StatelessWidget {
  final Unit unit;
  final Account account;

  const UnitInfoScreen({super.key, required this.unit, required this.account});

  Widget _detail(BuildContext context, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  Future<void> _requestRent(BuildContext context) async {
    final requested = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => RentRequestScreen(unit: unit, account: account),
      ),
    );
    if (requested == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rental request submitted.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Unit information')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: UnitPicture(
              pictureRef: unit.pictureRef,
              width: double.infinity,
              height: 230,
            ),
          ),
          const SizedBox(height: 12),
          AuthFormCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  unit.name,
                  style: Theme.of(context).textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                _detail(context, 'Unit code', unit.code),
                _detail(context, 'Plate number', unit.plateNumber),
                _detail(context, 'Status', unit.status),
                _detail(context, 'Maximum passengers', '${unit.passengerMax}'),
                _detail(context, 'Rate per day', unit.price.toStringAsFixed(2)),
                _detail(
                  context,
                  'Description',
                  unit.description?.trim().isNotEmpty == true
                      ? unit.description!
                      : 'No description provided.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          AuthActionButton(
            onPressed: unit.status == 'active'
                ? () => _requestRent(context)
                : null,
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.car_rental),
                SizedBox(width: 8),
                Text('Request rent'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
