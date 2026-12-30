// Local integration fixture for the two real release menu contexts.
// No data or credentials are loaded. Only use on loopback.
import 'package:flutter/material.dart';
import 'package:robulingo_flutter/dailywords_release.dart';

void main() {
  if (!['localhost', '127.0.0.1'].contains(Uri.base.host)) return;
  WidgetsFlutterBinding.ensureInitialized();
  final semantics = WidgetsBinding.instance.ensureSemantics();
  dailyRelease.start();
  runApp(MaterialApp(
    home: Scaffold(
      body: StatefulBuilder(
        builder: (context, setState) => Column(children: [
          DailyReleaseMenu(atHome: Uri.base.queryParameters['mode'] == 'home'),
          TextButton(onPressed: semantics.dispose, child: const Text('Ende')),
        ]),
      ),
    ),
  ));
}
