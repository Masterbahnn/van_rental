import 'package:flutter/material.dart';

import '../../database/unit.dart';
import '../../services/app_errors.dart';
import '../../services/unit_image_storage.dart';
import 'unit_form.dart';
import 'unit_picture.dart';

class UnitManagement extends StatefulWidget {
  final Future<List<Unit>> Function()? loadUnits;

  const UnitManagement({super.key, this.loadUnits});

  @override
  State<UnitManagement> createState() => _UnitManagementState();
}

class _UnitManagementState extends State<UnitManagement> {
  final _imageStorage = UnitImageStorage();
  final TextEditingController _searchController = TextEditingController();
  late Future<List<Unit>> _units;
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
    return widget.loadUnits?.call() ?? Unit.fetchAll();
  }

  void _reload() {
    setState(() {
      _units = _fetchUnits();
    });
  }

  Future<void> _openForm([Unit? unit]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => UnitForm(unit: unit)),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _delete(Unit unit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete unit?'),
        content: Text('Delete ${unit.name} (${unit.plateNumber})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final deleted = await unit.delete();
      if (!mounted) return;
      if (!deleted) {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.unitDelete,
            message: 'Unit was not found or could not be deleted.',
          ),
        );
        return;
      }
      try {
        await _imageStorage.deleteIfManaged(unit.pictureRef);
      } catch (error) {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.unitImageCleanup,
            message: 'Unit deleted, but its picture could not be removed.',
            error: error,
          ),
        );
      }
      _reload();
    } catch (error) {
      if (mounted) {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.unitDelete,
            message: 'Unable to delete the unit.',
            error: error,
          ),
          isError: true,
        );
      }
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppErrorMessage(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Widget _buildList(List<Unit> units) {
    final filteredUnits = _searchUnits(units);
    return RefreshIndicator(
      onRefresh: () async {
        _reload();
        await _units;
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: filteredUnits.isEmpty ? 2 : filteredUnits.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index == 0) {
            return TextField(
              key: const ValueKey('unit-management-search'),
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                labelText: 'Search units',
                hintText: 'Name, plate number, code or status',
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
                      ? 'No units have been added.'
                      : 'No units match your search.',
                ),
              ),
            );
          }

          final unit = filteredUnits[index - 1];
          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(10),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: UnitPicture(
                  pictureRef: unit.pictureRef,
                  width: 96,
                  height: 78,
                ),
              ),
              title: Text(unit.name),
              subtitle: Text(
                '${unit.plateNumber} · ${unit.passengerMax} passengers · ${unit.price.toStringAsFixed(2)}\n${unit.status} · ${unit.code}',
              ),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                onSelected: (action) {
                  if (action == 'edit') _openForm(unit);
                  if (action == 'delete') _delete(unit);
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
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
        unit.status,
        unit.passengerMax.toString(),
        unit.price.toString(),
      ].whereType<String>().join(' ').toLowerCase();
      return searchableText.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Unit Management')),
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
                      message: 'Unable to load units.',
                      error: snapshot.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _reload, child: const Text('Retry')),
                ],
              ),
            );
          }
          return _buildList(snapshot.data ?? const []);
        },
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'unit-management-add',
        onPressed: () => _openForm(),
        tooltip: 'Add unit',
        child: const Icon(Icons.add),
      ),
    );
  }
}
