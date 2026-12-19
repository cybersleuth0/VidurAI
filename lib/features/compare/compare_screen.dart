import 'package:flutter/material.dart';

// shortcut: placeholder screen, replaced by the real UI build.
class CompareScreen extends StatelessWidget {
  const CompareScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Compare')),
      body: const Center(child: Text('Compare')),
    );
  }
}
