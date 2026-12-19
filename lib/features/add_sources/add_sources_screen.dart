import 'package:flutter/material.dart';

// shortcut: placeholder screen, replaced by the real UI build.
class AddSourcesScreen extends StatelessWidget {
  const AddSourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add sources')),
      body: const Center(child: Text('Add sources')),
    );
  }
}
