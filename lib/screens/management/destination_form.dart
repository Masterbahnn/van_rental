import 'package:flutter/material.dart';

import '../../auth_page.dart';
import '../../database/destination.dart';
import '../../services/app_errors.dart';

class DestinationForm extends StatefulWidget {
  final Destination? destination;

  const DestinationForm({super.key, this.destination});

  @override
  State<DestinationForm> createState() => _DestinationFormState();
}

class _DestinationFormState extends State<DestinationForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fromController;
  late final TextEditingController _toController;
  late final TextEditingController _kilometersController;
  bool _saving = false;

  bool get _isEditing => widget.destination != null;

  @override
  void initState() {
    super.initState();
    _fromController = TextEditingController(
      text: widget.destination?.from ?? '',
    );
    _toController = TextEditingController(text: widget.destination?.to ?? '');
    _kilometersController = TextEditingController(
      text: widget.destination?.kilometers.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _fromController.dispose();
    _toController.dispose();
    _kilometersController.dispose();
    super.dispose();
  }

  String? _validatePlace(String? value, String label) {
    final place = value?.trim() ?? '';
    if (place.isEmpty) return '$label is required.';
    if (place.length > 50) return '$label must be 50 characters or fewer.';
    return null;
  }

  String? _validateKilometers(String? value) {
    final kilometers = int.tryParse(value?.trim() ?? '');
    if (kilometers == null || kilometers <= 0) {
      return 'Enter a distance greater than zero.';
    }
    return null;
  }

  String? _validateDifferentPlaces(String? value) {
    final to = value?.trim() ?? '';
    if (to.isNotEmpty && to == _fromController.text.trim()) {
      return 'The destination must differ from the starting point.';
    }
    return _validatePlace(value, 'Destination');
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppErrorMessage(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final from = _fromController.text.trim();
    final to = _toController.text.trim();
    final kilometers = int.parse(_kilometersController.text.trim());
    final existing = widget.destination;
    final hasChanges =
        existing == null ||
        from != existing.from ||
        to != existing.to ||
        kilometers != existing.kilometers;
    if (!hasChanges) {
      _showMessage('There are no destination changes to save.');
      return;
    }

    setState(() => _saving = true);
    try {
      final destination = Destination(
        id: existing?.id ?? 0,
        code: existing?.code,
        from: from,
        to: to,
        kilometers: kilometers,
      );
      if (_isEditing) {
        final updated = await destination.edit();
        if (!updated) {
          throw StateError('The destination could not be updated.');
        }
      } else {
        await destination.add();
      }

      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.destinationSave,
            message: 'Unable to save the destination.',
            error: error,
          ),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit destination' : 'Add destination'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              AuthFormCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuthTextField(
                      controller: _fromController,
                      label: 'From',
                      textInputAction: TextInputAction.next,
                      validator: (value) =>
                          _validatePlace(value, 'Starting point'),
                      maxLength: 50,
                    ),
                    const SizedBox(height: 10),
                    AuthTextField(
                      controller: _toController,
                      label: 'To',
                      textInputAction: TextInputAction.next,
                      validator: _validateDifferentPlaces,
                      maxLength: 50,
                    ),
                    const SizedBox(height: 10),
                    AuthTextField(
                      controller: _kilometersController,
                      label: 'Kilometers',
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      validator: _validateKilometers,
                    ),
                    const SizedBox(height: 18),
                    AuthActionButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              _isEditing ? 'Save changes' : 'Add destination',
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
