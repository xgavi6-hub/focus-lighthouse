import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Phone sign-in has been removed in v1.1.0.
/// This placeholder remains to keep the import graph intact.
class PhoneSignInPage extends ConsumerWidget {
  const PhoneSignInPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Phone Sign-In')),
      body: const Center(
        child: Text('Phone sign-in is no longer supported.'),
      ),
    );
  }
}
