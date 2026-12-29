import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../ui/notice.dart';

/// Layout and submit handling shared by signing in and registering.
class AuthForm extends ConsumerStatefulWidget {
  const AuthForm({
    required this.title,
    required this.fields,
    required this.submitLabel,
    required this.onSubmit,
    this.notice,
    this.footer = const [],
    super.key,
  });

  final String title;
  final Widget? notice;
  final List<Widget> fields;
  final String submitLabel;
  final Future<void> Function() onSubmit;
  final List<Widget> footer;

  @override
  ConsumerState<AuthForm> createState() => _AuthFormState();
}

class _AuthFormState extends ConsumerState<AuthForm> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Form(
            key: _form,
            child: AutofillGroup(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                shrinkWrap: true,
                children: [
                  Semantics(
                    header: true,
                    child: Text(widget.title, style: text.displaySmall),
                  ),
                  const SizedBox(height: 28),
                  if (widget.notice case final notice?) ...[
                    notice,
                    const SizedBox(height: 20),
                  ],
                  for (final field in widget.fields) ...[
                    field,
                    const SizedBox(height: 16),
                  ],
                  if (_error case final error?) ...[
                    Notice(
                      message: error,
                      icon: Icons.error_outline,
                      tone: NoticeTone.error,
                    ),
                    const SizedBox(height: 16),
                  ],
                  FilledButton(
                    key: const Key('auth.submit'),
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: '${widget.submitLabel}, waiting',
                            ),
                          )
                        : Text(widget.submitLabel),
                  ),
                  ...widget.footer,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EmailField extends StatelessWidget {
  const EmailField({required this.controller, super.key});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => TextFormField(
    key: const Key('auth.email'),
    controller: controller,
    decoration: const InputDecoration(labelText: 'Email'),
    keyboardType: TextInputType.emailAddress,
    textInputAction: TextInputAction.next,
    autocorrect: false,
    autofillHints: const [AutofillHints.username, AutofillHints.email],
    validator: (value) => (value ?? '').contains('@')
        ? null
        : 'Enter the email address of your account',
  );
}

class PasswordField extends StatefulWidget {
  const PasswordField({
    required this.controller,
    this.isNew = false,
    super.key,
  });

  static const minimumLength = 10;

  final TextEditingController controller;
  final bool isNew;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _visible = false;

  @override
  Widget build(BuildContext context) => TextFormField(
    key: const Key('auth.password'),
    controller: widget.controller,
    obscureText: !_visible,
    enableSuggestions: false,
    autocorrect: false,
    autofillHints: [
      widget.isNew ? AutofillHints.newPassword : AutofillHints.password,
    ],
    decoration: InputDecoration(
      labelText: 'Password',
      helperText: widget.isNew
          ? 'At least ${PasswordField.minimumLength} characters'
          : null,
      suffixIcon: IconButton(
        tooltip: _visible ? 'Hide password' : 'Show password',
        onPressed: () => setState(() => _visible = !_visible),
        icon: Icon(
          _visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
      ),
    ),
    validator: (value) {
      final length = (value ?? '').length;
      if (length == 0) return 'Enter your password';
      if (widget.isNew && length < PasswordField.minimumLength) {
        return 'Use at least ${PasswordField.minimumLength} characters';
      }
      return null;
    },
  );
}
