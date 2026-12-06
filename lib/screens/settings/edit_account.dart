import 'package:flutter/material.dart';

import '../../auth_page.dart';
import '../../database/account.dart';
import '../../services/app_errors.dart';

class EditAccountScreen extends StatefulWidget {
  final Account account;

  const EditAccountScreen({super.key, required this.account});

  @override
  State<EditAccountScreen> createState() => _EditAccountScreenState();
}

class _EditAccountScreenState extends State<EditAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _contactNoController;
  late final TextEditingController _addressController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.account.email);
    _firstNameController = TextEditingController(
      text: widget.account.firstName,
    );
    _lastNameController = TextEditingController(text: widget.account.lastName);
    _contactNoController = TextEditingController(
      text: widget.account.contactNo,
    );
    _addressController = TextEditingController(text: widget.account.address);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _contactNoController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required.';
    }
    return null;
  }

  String? _validateEmail(String? value) {
    final requiredError = _required(value, 'Email');
    if (requiredError != null) return requiredError;
    if (value!.trim().length > 100) {
      return 'Email must be 100 characters or fewer.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim())) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  String? _validateName(String? value, String label) {
    final requiredError = _required(value, label);
    if (requiredError != null) return requiredError;
    if (value!.trim().length > 50) {
      return '$label must be 50 characters or fewer.';
    }
    return null;
  }

  String? _validateContactNo(String? value) {
    final requiredError = _required(value, 'Contact number');
    if (requiredError != null) return requiredError;
    if (!RegExp(r'^\d{11}$').hasMatch(value!.trim())) {
      return 'Enter an 11-digit contact number.';
    }
    return null;
  }

  String? _validateAddress(String? value) {
    final requiredError = _required(value, 'Address');
    if (requiredError != null) return requiredError;
    if (value!.trim().length > 100) {
      return 'Address must be 100 characters or fewer.';
    }
    return null;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: AppErrorMessage(message)));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final contactNo = _contactNoController.text.trim();
    final address = _addressController.text.trim();
    final account = widget.account;
    final hasChanges =
        email != account.email ||
        firstName != account.firstName ||
        lastName != account.lastName ||
        contactNo != account.contactNo ||
        address != account.address;

    if (!hasChanges) {
      _showMessage('There are no account changes to save.');
      return;
    }

    final oldEmail = account.email;
    final oldFirstName = account.firstName;
    final oldLastName = account.lastName;
    final oldContactNo = account.contactNo;
    final oldAddress = account.address;

    setState(() => _saving = true);
    try {
      account.email = email;
      account.firstName = firstName;
      account.lastName = lastName;
      account.contactNo = contactNo;
      account.address = address;

      final saved = await account.editAccount();
      if (!mounted) return;
      if (saved) {
        Navigator.pop(context, true);
      } else {
        account.email = oldEmail;
        account.firstName = oldFirstName;
        account.lastName = oldLastName;
        account.contactNo = oldContactNo;
        account.address = oldAddress;
        _showMessage(
          formatAppError(
            code: AppErrorCodes.accountUpdate,
            message: 'The account could not be updated.',
          ),
        );
      }
    } catch (error) {
      account.email = oldEmail;
      account.firstName = oldFirstName;
      account.lastName = oldLastName;
      account.contactNo = oldContactNo;
      account.address = oldAddress;
      if (mounted) {
        _showMessage(
          formatAppError(
            code: AppErrorCodes.accountUpdate,
            message: 'Unable to update your account.',
            error: error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit account')),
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
                      controller: _emailController,
                      label: 'Email',
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: _validateEmail,
                      maxLength: 100,
                    ),
                    const SizedBox(height: 10),
                    AuthTextField(
                      controller: _firstNameController,
                      label: 'First name',
                      textInputAction: TextInputAction.next,
                      validator: (value) => _validateName(value, 'First name'),
                      maxLength: 50,
                    ),
                    const SizedBox(height: 10),
                    AuthTextField(
                      controller: _lastNameController,
                      label: 'Last name',
                      textInputAction: TextInputAction.next,
                      validator: (value) => _validateName(value, 'Last name'),
                      maxLength: 50,
                    ),
                    const SizedBox(height: 10),
                    AuthTextField(
                      controller: _contactNoController,
                      label: 'Contact number',
                      hint: '11 digits',
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      validator: _validateContactNo,
                      maxLength: 11,
                    ),
                    const SizedBox(height: 10),
                    AuthTextField(
                      controller: _addressController,
                      label: 'Address',
                      textInputAction: TextInputAction.done,
                      validator: _validateAddress,
                      maxLength: 100,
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
                          : const Text('Save changes'),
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
