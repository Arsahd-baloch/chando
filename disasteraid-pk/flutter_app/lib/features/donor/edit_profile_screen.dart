import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_provider.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  final TextEditingController _currentPassCtrl = TextEditingController();
  final TextEditingController _newPassCtrl = TextEditingController();
  final TextEditingController _confirmPassCtrl = TextEditingController();

  bool _saving = false;
  bool _showCurrentPass = false;
  bool _showNewPass = false;
  bool _showConfirmPass = false;
  bool _changePassword = false;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _nameCtrl = TextEditingController(text: user?['name'] ?? '');
    _emailCtrl = TextEditingController(text: user?['email'] ?? '');
    _phoneCtrl = TextEditingController(text: user?['phone'] ?? '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _currentPassCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final user = context.read<AuthProvider>().user;

    // Build only changed fields
    final body = <String, dynamic>{};

    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();

    if (name != (user?['name'] ?? '')) body['name'] = name;
    if (email != (user?['email'] ?? '')) body['email'] = email;
    if (phone != (user?['phone'] ?? '')) body['phone'] = phone;

    if (_changePassword) {
      body['current_password'] = _currentPassCtrl.text;
      body['new_password'] = _newPassCtrl.text;
    }

    if (body.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No changes to save')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final res = await ApiClient().dio.patch('/auth/me', data: body);
      if (!mounted) return;

      // Update AuthProvider so profile tab reflects changes immediately
      final updated = Map<String, dynamic>.from(
        context.read<AuthProvider>().user ?? {},
      );
      if (body['name'] != null) updated['name'] = res.data['name'];
      if (body['email'] != null) updated['email'] = res.data['email'];
      if (body['phone'] != null) updated['phone'] = res.data['phone'];
      context.read<AuthProvider>().updateUser(updated);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully'),
          backgroundColor: Colors.green,
        ),
      );
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content:
              Text(ApiClient.messageFromError(e, 'Failed to update profile'))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ── Avatar ──────────────────────────────────────────────────
              Center(
                child: CircleAvatar(
                  radius: 44,
                  backgroundColor: cs.primaryContainer,
                  child: Text(
                    _nameCtrl.text.isNotEmpty
                        ? _nameCtrl.text[0].toUpperCase()
                        : 'D',
                    style: tt.headlineLarge?.copyWith(
                      color: cs.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 32),

              // ── Basic info section ───────────────────────────────────────
              Text('Basic Information',
                  style: tt.titleSmall?.copyWith(
                      color: cs.onSurfaceVariant, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),

              // Name
              TextFormField(
                controller: _nameCtrl,
                decoration: _inputDec(
                  label: 'Full Name',
                  icon: Icons.person_outline,
                ),
                textCapitalization: TextCapitalization.words,
                validator: (v) {
                  if (v == null || v.trim().length < 2) {
                    return 'Name must be at least 2 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Email
              TextFormField(
                controller: _emailCtrl,
                decoration: _inputDec(
                  label: 'Email',
                  icon: Icons.email_outlined,
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null; // optional
                  final re = RegExp(r'^[\w\.\+\-]+@[\w\-]+\.[a-z]{2,}$',
                      caseSensitive: false);
                  if (!re.hasMatch(v.trim())) return 'Enter a valid email';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Phone
              TextFormField(
                controller: _phoneCtrl,
                decoration: _inputDec(
                  label: 'Phone (11 digits)',
                  icon: Icons.phone_outlined,
                ),
                keyboardType: TextInputType.phone,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null; // optional
                  if (!RegExp(r'^[0-9]{11}$').hasMatch(v.trim())) {
                    return 'Phone must be exactly 11 digits';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 32),

              // ── Change password toggle ───────────────────────────────────
              const Divider(),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Change Password',
                      style: tt.titleSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontWeight: FontWeight.w600)),
                  Switch(
                    value: _changePassword,
                    onChanged: (v) => setState(() {
                      _changePassword = v;
                      if (!v) {
                        _currentPassCtrl.clear();
                        _newPassCtrl.clear();
                        _confirmPassCtrl.clear();
                      }
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (_changePassword) ...[
                // Current password
                TextFormField(
                  controller: _currentPassCtrl,
                  obscureText: !_showCurrentPass,
                  decoration: _inputDec(
                    label: 'Current Password',
                    icon: Icons.lock_outline,
                  ).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(_showCurrentPass
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                      onPressed: () =>
                          setState(() => _showCurrentPass = !_showCurrentPass),
                    ),
                  ),
                  validator: (v) {
                    if (!_changePassword) return null;
                    if (v == null || v.isEmpty)
                      return 'Enter your current password';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // New password
                TextFormField(
                  controller: _newPassCtrl,
                  obscureText: !_showNewPass,
                  decoration: _inputDec(
                    label: 'New Password',
                    icon: Icons.lock_reset_outlined,
                  ).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(_showNewPass
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                      onPressed: () =>
                          setState(() => _showNewPass = !_showNewPass),
                    ),
                  ),
                  validator: (v) {
                    if (!_changePassword) return null;
                    if (v == null || v.length < 6)
                      return 'Password must be at least 6 characters';
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Confirm new password
                TextFormField(
                  controller: _confirmPassCtrl,
                  obscureText: !_showConfirmPass,
                  decoration: _inputDec(
                    label: 'Confirm New Password',
                    icon: Icons.lock_reset_outlined,
                  ).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(_showConfirmPass
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                      onPressed: () =>
                          setState(() => _showConfirmPass = !_showConfirmPass),
                    ),
                  ),
                  validator: (v) {
                    if (!_changePassword) return null;
                    if (v != _newPassCtrl.text) return 'Passwords do not match';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
              ],

              const SizedBox(height: 16),

              // ── Save button ──────────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _saving
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Save Changes',
                          style: TextStyle(fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDec({required String label, required IconData icon}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }
}
