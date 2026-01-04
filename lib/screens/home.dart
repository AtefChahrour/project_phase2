import 'package:flutter/material.dart';
import '../api/auth_store.dart';
import 'login.dart';
import 'teacher/teacher_classes.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Future<void> logout(BuildContext context) async {
    await AuthStore.clear();
    if (!context.mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Attendance (Teacher)"),
        actions: [
          IconButton(onPressed: () => logout(context), icon: const Icon(Icons.logout)),
        ],
      ),
      body: const TeacherClassesScreen(),
    );
  }
}
