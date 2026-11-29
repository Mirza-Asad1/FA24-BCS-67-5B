import 'package:flutter/material.dart';

import '../widgets/auth_scaffold.dart';

class EmailConfirmationScreen extends StatelessWidget {
  final String email;

  const EmailConfirmationScreen({
    super.key,
    required this.email,
  });

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Check Your Email',
      subtitle: 'We sent a confirmation link to $email',
      icon: Icons.mark_email_read_outlined,
      child: Column(
        children: [
          const Text(
            'Confirm your email address using the link in your inbox. '
            'Once confirmed, return here and log in.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              child: const Text('Back to Login'),
            ),
          ),
        ],
      ),
    );
  }
}
