// lib/screens/register_screen.dart
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey       = GlobalKey<FormState>();
  final _usernameCtrl  = TextEditingController();
  final _emailCtrl     = TextEditingController();
  final _phoneCtrl     = TextEditingController();
  final _locationCtrl  = TextEditingController();
  final _passwordCtrl  = TextEditingController();
  final _password2Ctrl = TextEditingController();
  bool _isLoading      = false;
  bool _showPassword   = false;
  bool _serverWakingUp = false;
  String? _errorMessage;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _locationCtrl.dispose();
    _passwordCtrl.dispose();
    _password2Ctrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading      = true;
      _errorMessage   = null;
      _serverWakingUp = false;
    });

    // Show waking up tip after 5 seconds
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && _isLoading) {
        setState(() => _serverWakingUp = true);
      }
    });

    final result = await AuthService.register(
      username:    _usernameCtrl.text.trim(),
      email:       _emailCtrl.text.trim(),
      phoneNumber: _phoneCtrl.text.trim(),
      location:    _locationCtrl.text.trim(),
      password:    _passwordCtrl.text,
      password2:   _password2Ctrl.text,
    );

    if (!mounted) return;
    setState(() {
      _isLoading      = false;
      _serverWakingUp = false;
    });

    if (result['success'] == true) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } else {
      setState(() => _errorMessage = _extractError(result['error']));
    }
  }

  // Safely converts any error type to a clean string
  String _extractError(dynamic error) {
    if (error == null) return 'Something went wrong. Please try again.';
    if (error is String) return error;
    if (error is Map) {
      final messages = <String>[];
      error.forEach((field, value) {
        final fieldName = _friendlyFieldName(field.toString());
        if (value is List && value.isNotEmpty) {
          messages.add('$fieldName: ${value.first}');
        } else {
          messages.add('$fieldName: $value');
        }
      });
      return messages.join('\n');
    }
    return error.toString();
  }

  String _friendlyFieldName(String field) {
    const names = {
      'username':          'Username',
      'email':             'Email',
      'phone_number':      'Phone number',
      'location':          'Location',
      'password':          'Password',
      'password2':         'Confirm password',
      'non_field_errors':  '',
    };
    return names[field] ?? field;
  }

  Widget _buildField(
    String label,
    TextEditingController ctrl, {
    bool isPassword = false,
    TextInputType keyboardType = TextInputType.text,
    String? hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: Color(0xFF2C3E50))),
        const SizedBox(height: 8),
        TextFormField(
          controller: ctrl,
          obscureText: isPassword && !_showPassword,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: hint ?? 'Enter $label',
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10)),
            filled: true,
            fillColor: Colors.white,
            suffixIcon: isPassword
                ? IconButton(
                    icon: Icon(_showPassword
                        ? Icons.visibility_off
                        : Icons.visibility),
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                  )
                : null,
          ),
          validator: (v) {
            if (v == null || v.isEmpty) return '$label is required';
            if (label == 'Email' && !v.contains('@')) {
              return 'Enter a valid email address';
            }
            if (label == 'Phone Number' && v.length < 10) {
              return 'Enter a valid phone number';
            }
            if (label == 'Password' && v.length < 8) {
              return 'Password must be at least 8 characters';
            }
            if (label == 'Confirm Password' && v != _passwordCtrl.text) {
              return 'Passwords do not match';
            }
            return null;
          },
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text('Create Account'),
        backgroundColor: const Color(0xFF1A5276),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),

              // Server waking up tip
              if (_serverWakingUp) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF9E7),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFF39C12)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.hourglass_empty,
                          color: Color(0xFFF39C12), size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Server is starting up — this can take up to 30 seconds. Please wait...',
                          style: TextStyle(
                              color: Color(0xFF7D6608), fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Error message
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFADBD8),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.error_outline,
                          color: Color(0xFF922B21), size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(
                              color: Color(0xFF922B21), fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              _buildField('Username', _usernameCtrl,
                  hint: 'e.g. john_farmer'),
              _buildField('Email', _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  hint: 'your@email.com'),
              _buildField('Phone Number', _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  hint: '0712345678'),
              _buildField('Location', _locationCtrl,
                  hint: 'e.g. Morogoro, Arusha'),
              _buildField('Password', _passwordCtrl, isPassword: true),
              _buildField('Confirm Password', _password2Ctrl,
                  isPassword: true),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _register,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1E8449),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Text(
                          'Create Account',
                          style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white),
                        ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}