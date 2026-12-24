import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/sub_page.dart'; // showToast
import 'biometric_login.dart';

/// Profile row: turn Face ID / fingerprint sign-in on or off at any time.
/// Hides itself when the phone has no biometrics set up (or on web).
///
/// Turning it ON asks for the account password once, because the app never keeps it.
/// The password is checked with the server first, then saved only for biometric sign-in.
class BiometricSwitchTile extends ConsumerStatefulWidget {
  const BiometricSwitchTile({super.key, this.email});

  /// The signed-in person's email. If left out, the email remembered at login is used.
  final String? email;

  @override
  ConsumerState<BiometricSwitchTile> createState() => _BiometricSwitchTileState();
}

class _BiometricSwitchTileState extends ConsumerState<BiometricSwitchTile> {
  bool _ready = false; // finished checking the phone
  bool _available = false;
  bool _on = false;
  bool _busy = false;

  bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;
  String get _name => _isIos ? 'Face ID / Touch ID' : 'Fingerprint / face unlock';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final bio = ref.read(biometricLoginProvider);
    final available = await bio.available;
    final enabled = available && await bio.enabled;
    if (!mounted) return;
    setState(() {
      _available = available;
      _on = enabled;
      _ready = true;
    });
  }

  Future<void> _toggle(bool want) async {
    if (_busy) return;
    final bio = ref.read(biometricLoginProvider);
    setState(() => _busy = true);
    try {
      if (!want) {
        await bio.disable();
        await bio.decline(); // do not nag them on the login screen again
        if (!mounted) return;
        setState(() => _on = false);
        showToast(context, '$_name sign-in turned off.');
        return;
      }

      // 1. The phone checks it is really them.
      if (!await bio.confirm('Confirm it is you to turn on $_name sign-in')) return;

      // 2. We need the password once, to keep it for biometric sign-in.
      final email = widget.email ?? await ref.read(storageProvider).read(key: 'remembered_email');
      if (email == null || email.isEmpty) {
        if (mounted) showToast(context, 'Please sign out and sign in again, then try once more.');
        return;
      }
      if (!mounted) return;
      final ok = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        constraints: const BoxConstraints(maxWidth: 480),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        builder: (_) => _PasswordSheet(email: email, name: _name, onSubmit: (pw) => _verifyAndSave(email, pw)),
      );
      if (ok == true && mounted) {
        setState(() => _on = true);
        showToast(context, '$_name sign-in turned on.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Returns an error message to show, or null when the password was right and is saved.
  Future<String?> _verifyAndSave(String email, String password) async {
    try {
      await ref.read(dioProvider).post<dynamic>('/auth/login', data: {'email': email, 'password': password});
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (e.response == null) return "Can't reach the server. Check your connection and try again.";
      if (code == 401 || code == 422) return 'That password is not correct.';
      if (code == 429) return 'Too many attempts. Wait a minute and try again.';
      return 'Could not check your password. Please try again.';
    }
    await ref.read(biometricLoginProvider).save(email, password);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || !_available) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: const Color(0xFFE6F0FE), borderRadius: BorderRadius.circular(12)),
          child: Icon(_isIos ? Icons.face_unlock_outlined : Icons.fingerprint_rounded, size: 22, color: AppColors.blueDark),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black)),
            const SizedBox(height: 2),
            const Text('Sign in without typing your password', style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
          ]),
        ),
        Switch(
          value: _on,
          activeColor: AppColors.blueDark,
          onChanged: _busy ? null : _toggle,
        ),
      ]),
    );
  }
}

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet({required this.email, required this.name, required this.onSubmit});
  final String email;
  final String name;
  final Future<String?> Function(String password) onSubmit;

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _pw = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_pw.text.isEmpty) {
      setState(() => _error = 'Enter your password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final err = await widget.onSubmit(_pw.text);
    if (!mounted) return;
    if (err == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Turn on ${widget.name}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.black)),
          const SizedBox(height: 8),
          Text(
            'Enter the password for ${widget.email} once. It is kept only in your phone\'s secure storage and used when you sign in with ${widget.name}.',
            style: const TextStyle(fontSize: 13.5, height: 1.45, color: Color(0xFF6B7280)),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _pw,
            obscureText: !_show,
            autofocus: true,
            enabled: !_busy,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: 'Password',
              errorText: _error,
              suffixIcon: IconButton(
                icon: Icon(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                onPressed: () => setState(() => _show = !_show),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _busy ? null : () => Navigator.pop(context, false),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  foregroundColor: AppColors.blueDark,
                  side: const BorderSide(color: AppColors.blueDark),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _busy ? null : _submit,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: AppColors.blueDark,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Turn on'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}