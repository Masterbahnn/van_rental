import 'package:flutter/material.dart';

import '../database/account.dart';
import '../database/unit.dart';
import '../services/app_errors.dart';
import 'management/unit_picture.dart';
import 'unit_info/info.dart';

class UnitScreen extends StatefulWidget {
  final Account account;
  final Future<List<Unit>> Function()? loadUnits;

  const UnitScreen({super.key, required this.account, this.loadUnits});

  @override
  UnitScreenState createState() => UnitScreenState();
}

class UnitScreenState extends State<UnitScreen> {
  late Future<List<Unit>> _units;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _units = _fetchUnits();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<List<Unit>> _fetchUnits() {
    return widget.loadUnits?.call() ?? Unit.fetchAll(availableOnly: true);
  }

  Future<void> reload() async {
    final request = _fetchUnits();
    setState(() {
      _units = request;
    });
    try {
      await request;
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: AppErrorMessage(
              formatAppError(
                code: AppErrorCodes.unitRefresh,
                message: 'Unable to refresh available units.',
                error: error,
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _openUnit(Unit unit) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            UnitInfoScreen(unit: unit, account: widget.account),
      ),
    );
  }

  Widget _buildUnits(List<Unit> units) {
    final filteredUnits = _searchUnits(units);

    return RefreshIndicator(
      onRefresh: reload,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: filteredUnits.isEmpty ? 2 : filteredUnits.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return TextField(
              key: const ValueKey('available-unit-search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                labelText: 'Search available units',
                hintText: 'Name, plate number or unit code',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                      ),
              ),
            );
          }
          if (filteredUnits.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: Text(
                  units.isEmpty
                      ? 'No units are currently available.'
                      : 'No available units match your search.',
                ),
              ),
            );
          }

          final unit = filteredUnits[index - 1];
          return LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 380;
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openUnit(unit),
                  child: Padding(
                    padding: EdgeInsets.all(compact ? 8 : 12),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: UnitPicture(
                            pictureRef: unit.pictureRef,
                            width: compact ? 76 : 92,
                            height: compact ? 92 : 104,
                          ),
                        ),
                        SizedBox(width: compact ? 8 : 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      unit.name,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                unit.plateNumber,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _UnitInfoTag(
                                    icon: Icons.people_outline,
                                    label: '${unit.passengerMax} passengers',
                                  ),
                                  _UnitInfoTag(
                                    icon: Icons.check_circle_outline,
                                    label: 'Available',
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Icon(
                                    Icons.payments_outlined,
                                    size: 17,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    unit.price.toStringAsFixed(2),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'per day',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  List<Unit> _searchUnits(List<Unit> units) {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return units;
    return units.where((unit) {
      final searchableText = [
        unit.name,
        unit.plateNumber,
        unit.code,
        unit.description,
        unit.passengerMax.toString(),
        unit.price.toString(),
      ].whereType<String>().join(' ').toLowerCase();
      return searchableText.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Available units'),
        actions: [
          IconButton(
            onPressed: reload,
            tooltip: 'Refresh units',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<Unit>>(
        future: _units,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppErrorMessage(
                    formatAppError(
                      code: AppErrorCodes.unitLoad,
                      message: 'Unable to load available units.',
                      error: snapshot.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: reload, child: const Text('Retry')),
                ],
              ),
            );
          }
          return _buildUnits(snapshot.data ?? const []);
        },
      ),
    );
  }
}

class _UnitInfoTag extends StatelessWidget {
  final IconData icon;
  final String label;

  const _UnitInfoTag({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
