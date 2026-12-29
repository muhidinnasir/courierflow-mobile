import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../app/router.dart';
import '../../../mock/mock_backend.dart';
import '../../../mock/mock_seed.dart';
import '../../../ui/notice.dart';
import '../domain/user.dart';
import 'auth_form.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn(String email, String password) =>
      ref.read(authRepositoryProvider).signIn(email: email, password: password);

  @override
  Widget build(BuildContext context) {
    final isDemo = ref.watch(mockAdapterProvider) != null;
    final expired = ref.watch(
      authStateProvider.select((state) => state.expired),
    );
    return Scaffold(
      body: AuthForm(
        title: 'Sign in to CourierFlow',
        notice: expired
            ? const Notice(
                message:
                    'Your session has ended. Changes still waiting on this '
                    'phone are kept, and are sent after you sign in again.',
                icon: Icons.lock_clock_outlined,
                tone: NoticeTone.warning,
              )
            : isDemo
            ? Notice(
                message:
                    'This is the demo. It runs on made-up data and sends '
                    'nothing. Choose who to be:',
                actions: [
                  for (final MapEntry(key: role, value: email)
                      in demoAccounts.entries)
                    TextButton(
                      key: Key('demo.${role.name}'),
                      onPressed: () => _signIn(email, MockBackend.demoPassword),
                      child: Text(role.label),
                    ),
                ],
              )
            : null,
        fields: [
          EmailField(controller: _email),
          PasswordField(controller: _password),
        ],
        submitLabel: 'Sign in',
        onSubmit: () => _signIn(_email.text, _password.text),
        footer: [
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => context.push(Routes.register),
            child: const Text('Create an account'),
          ),
          const SizedBox(height: 12),
          TextButton(
            key: const Key('auth.track'),
            onPressed: () => context.push(Routes.track),
            child: const Text('Track a parcel without signing in'),
          ),
        ],
      ),
    );
  }
}

/// How each role is explained to someone choosing one.
extension RoleDescription on UserRole {
  String get purpose => switch (this) {
    UserRole.customer => 'Send parcels and follow them',
    UserRole.courier => 'Collect and deliver parcels',
    UserRole.dispatcher => 'Oversee every shipment',
    UserRole.admin => 'Oversee every shipment',
  };
}
