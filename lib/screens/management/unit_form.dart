import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth_page.dart';
import '../../database/unit.dart';
import '../../services/app_errors.dart';
import '../../services/unit_image_storage.dart';
import 'unit_picture.dart';

class UnitForm extends StatefulWidget {
  final Unit? unit;

  const UnitForm({super.key, this.unit});

  @override
  State<UnitForm> createState() => _UnitFormState();
}

class _UnitFormState extends State<UnitForm> {
  static const _statuses = [
    'active',
    'under maintenance',
    'occupied',
    'inactive',
  ];

  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();
  final _imageStorage = UnitImageStorage();
  late final TextEditingController _plateNumberController;
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _passengerMaxController;
  late final TextEditingController _priceController;
  late String _status;
  XFile? _pickedImage;
  Future<Uint8List>? _pickedImageBytes;
  bool _saving = false;

  bool get _isEditing => widget.unit != null;

  @override
  void initState() {
    super.initState();
    final unit = widget.unit;
    _plateNumberController = TextEditingController(
      text: unit?.plateNumber ?? '',
    );
    _nameController = TextEditingController(text: unit?.name ?? '');
    _descriptionController = TextEditingController(
      text: unit?.description ?? '',
    );
    _passengerMaxController = TextEditingController(
      text: unit?.passengerMax.toString() ?? '',
    );
    _priceController = TextEditingController(
      text: unit?.price.toString() ?? '',
    );
    _status = unit?.status ?? 'active';
  }

  @override
  void dispose() {
    _plateNumberController.dispose();
    _nameController.dispose();
    _descriptionController.dispose();
    _passengerMaxController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  String? _validateRequired(String? value, String label, int maxLength) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$label is required.';
    if (text.length > maxLength) {
      return '$label must be $maxLength characters or fewer.';
    }
    return null;
  }

  String? _validatePassengerMax(String? value) {
    final parsed = int.tryParse(value?.trim() ?? '');
    if (parsed == null || parsed <= 0) {
      return 'Enter a passenger limit greater than zero.';
    }
    return null;
  }

  String? _validatePrice(String? value) {
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return 'Enter a price greater than zero.';
    }
    return null;
  }

  Future<void> _pickPicture() async {
    try {
      final picture = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picture != null && mounted) {
        setState(() {
          _pickedImage = picture;
          _pickedImageBytes = picture.readAsBytes();
        });
      }
    } catch (error) {
      if (mounted) {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.unitImageSelect,
            message: 'Unable to select a unit picture.',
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final oldUnit = widget.unit;
    if (_pickedImage == null &&
        (oldUnit == null || oldUnit.pictureRef.trim().isEmpty)) {
      _showMessage('Select a picture of the van.', isError: true);
      return;
    }
    if (_pickedImage == null &&
        oldUnit != null &&
        !oldUnit.pictureRef.startsWith('http') &&
        !await File(oldUnit.pictureRef).exists()) {
      _showMessage(
        'The old picture is not on this device. Choose a replacement image to upload it to cloud storage.',
        isError: true,
      );
      return;
    }

    final plateNumber = _plateNumberController.text.trim();
    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();
    final passengerMax = int.parse(_passengerMaxController.text.trim());
    final price = double.parse(_priceController.text.trim());
    final hasChanges =
        oldUnit == null ||
        _pickedImage != null ||
        plateNumber != oldUnit.plateNumber ||
        name != oldUnit.name ||
        description != (oldUnit.description ?? '') ||
        _status != oldUnit.status ||
        passengerMax != oldUnit.passengerMax ||
        price != oldUnit.price;
    if (!hasChanges) {
      _showMessage('There are no unit changes to save.');
      return;
    }

    setState(() => _saving = true);
    String? newPicturePath;
    var databaseSaved = false;
    try {
      newPicturePath = _pickedImage == null
          ? oldUnit!.pictureRef.startsWith('http')
                ? oldUnit.pictureRef
                : await _imageStorage.save(XFile(oldUnit.pictureRef))
          : await _imageStorage.save(_pickedImage!);
      final unit = Unit(
        id: oldUnit?.id ?? 0,
        code: oldUnit?.code,
        plateNumber: plateNumber,
        name: name,
        description: description.isEmpty ? null : description,
        status: _status,
        passengerMax: passengerMax,
        price: price,
        pictureRef: newPicturePath,
      );

      if (_isEditing) {
        final updated = await unit.edit();
        if (!updated) {
          throw StateError('The unit could not be updated.');
        }
      } else {
        await unit.add();
      }
      databaseSaved = true;

      if (oldUnit != null && newPicturePath != oldUnit.pictureRef) {
        try {
          await _imageStorage.deleteIfManaged(oldUnit.pictureRef);
        } catch (error) {
          _showMessage(
            formatAppError(
              code: AppErrorCodes.unitImageCleanup,
              message:
                  'Unit saved, but its previous picture could not be removed.',
              error: error,
            ),
          );
        }
      }

      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      var message = formatAppError(
        code: AppErrorCodes.unitSave,
        message: 'Unable to save the unit.',
        error: error,
      );
      if (!databaseSaved &&
          newPicturePath != null &&
          newPicturePath != oldUnit?.pictureRef) {
        try {
          await _imageStorage.deleteIfManaged(newPicturePath);
        } catch (cleanupError) {
          message =
              '$message\n${formatAppError(code: AppErrorCodes.unitImageCleanup, message: 'The unused picture could not be removed.', error: cleanupError)}';
        }
      }
      if (mounted) _showMessage(message, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _picturePreview() {
    if (_pickedImage != null) {
      return FutureBuilder<Uint8List>(
        future: _pickedImageBytes,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Icon(Icons.broken_image_outlined, size: 48);
          }
          if (!snapshot.hasData) {
            return const SizedBox(
              width: 180,
              height: 130,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          return ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              snapshot.data!,
              width: 180,
              height: 130,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) =>
                  const Icon(Icons.broken_image_outlined, size: 48),
            ),
          );
        },
      );
    }

    final pictureRef = widget.unit?.pictureRef;
    if (pictureRef == null || pictureRef.isEmpty) {
      return const SizedBox(
        width: 180,
        height: 130,
        child: Icon(Icons.directions_car_outlined, size: 48),
      );
    }
    return UnitPicture(pictureRef: pictureRef, width: 180, height: 130);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit unit' : 'Add unit')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: AuthFormCard(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Center(child: _picturePreview()),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.onSurface,
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed: _saving ? null : _pickPicture,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(
                      _pickedImage == null
                          ? 'Choose van picture'
                          : 'Change picture',
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Use a JPEG, PNG, or WebP image up to 5 MB.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  AuthTextField(
                    controller: _plateNumberController,
                    label: 'Plate number',
                    hint: 'Enter the plate number',
                    textCapitalization: TextCapitalization.characters,
                    validator: (value) =>
                        _validateRequired(value, 'Plate number', 10),
                    maxLength: 10,
                  ),
                  const SizedBox(height: 8),
                  AuthTextField(
                    controller: _nameController,
                    label: 'Unit name',
                    hint: 'Enter the unit name',
                    validator: (value) =>
                        _validateRequired(value, 'Unit name', 50),
                    maxLength: 50,
                  ),
                  const SizedBox(height: 8),
                  AuthTextField(
                    controller: _descriptionController,
                    label: 'Description',
                    hint: 'Enter a description',
                    maxLines: 3,
                    maxLength: 255,
                  ),
                  const SizedBox(height: 8),
                  AuthTextField(
                    controller: _passengerMaxController,
                    label: 'Maximum passengers',
                    hint: 'Enter the passenger limit',
                    keyboardType: TextInputType.number,
                    validator: _validatePassengerMax,
                  ),
                  const SizedBox(height: 8),
                  AuthTextField(
                    controller: _priceController,
                    label: 'Price per day',
                    hint: 'Enter the daily price',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: _validatePrice,
                  ),
                  const SizedBox(height: 8),
                  const AuthFieldLabel(label: 'Status'),
                  DropdownButtonFormField<String>(
                    initialValue: _status,
                    decoration: authInputDecoration(
                      context,
                      hintText: 'Choose a status',
                    ),
                    isExpanded: true,
                    items: _statuses
                        .map(
                          (status) => DropdownMenuItem(
                            value: status,
                            child: Text(status),
                          ),
                        )
                        .toList(),
                    onChanged: _saving
                        ? null
                        : (status) {
                            if (status != null) {
                              setState(() => _status = status);
                            }
                          },
                  ),
                  const SizedBox(height: 16),
                  AuthActionButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(_isEditing ? 'Save changes' : 'Add unit'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
