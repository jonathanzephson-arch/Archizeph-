import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'data/project_store.dart';
import 'ui/projects_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final documents = await getApplicationDocumentsDirectory();
  final store = ProjectStore(Directory('${documents.path}/archizeph'));
  runApp(ArchizephApp(store: store));
}

class ArchizephApp extends StatelessWidget {
  const ArchizephApp({super.key, required this.store});
  final ProjectStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ARCHIZEPH PRO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4CC3DF), brightness: Brightness.dark),
      ),
      home: ProjectsScreen(store: store),
    );
  }
}
