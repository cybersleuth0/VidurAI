import 'package:flutter/material.dart';

// shortcut: placeholder screen, replaced by the real UI build.
class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Product report')),
      body: const Center(child: Text('Product report')),
    );
  }
}
