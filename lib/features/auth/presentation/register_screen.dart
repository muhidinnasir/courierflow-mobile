import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../domain/user.dart';
import 'auth_form.dart';
import 'sign_in_screen.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  UserRole _role = UserRole.customer;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: AuthForm(
      title: 'Create an account',
      fields: [
        // The API creates dispatchers and admins itself, never through sign-up.
        RadioGroup<UserRole>(
          groupValue: _role,
          onChanged: (role) => setState(() => _role = role!),
          child: Column(
            children: [
              for (final role in const [UserRole.customer, UserRole.courier])
                RadioListTile(
                  key: Key('register.${role.name}'),
                  value: role,
                  title: Text(role.label),
                  subtitle: Text(role.purpose),
                  contentPadding: EdgeInsets.zero,
                ),
            ],
          ),
        ),
        TextFormField(
          key: const Key('register.name'),
          controller: _name,
          decoration: const InputDecoration(labelText: 'Full name'),
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.name],
          validator: (value) => (value ?? '').trim().length < 2
              ? 'Enter your name, as couriers and dispatchers should see it'
              : null,
        ),
        EmailField(controller: _email),
        PasswordField(controller: _password, isNew: true),
      ],
      submitLabel: 'Create account',
      onSubmit: () => ref
          .read(authRepositoryProvider)
          .register(
            email: _email.text,
            fullName: _name.text,
            password: _password.text,
            role: _role,
          ),
    ),
  );
}
