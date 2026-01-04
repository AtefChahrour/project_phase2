import 'package:flutter/material.dart';
import '../api/api.dart';
import '../api/auth_store.dart';
import 'home.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final nameCtrl = TextEditingController();
  final emailCtrl = TextEditingController();
  final passCtrl = TextEditingController();

  bool loading = false;
  String? err;

  Future<void> register() async {
    final fullName = nameCtrl.text.trim();
    final email = emailCtrl.text.trim();
    final password = passCtrl.text;

    if (fullName.isEmpty || email.isEmpty || password.isEmpty) {
      setState(() => err = "Please fill in all fields");
      return;
    }

    setState(() {
      loading = true;
      err = null;
    });

    try {
      final data = await Api.post("/auth/register", {
        "full_name": fullName,
        "email": email,
        "password": password,
        "role": "teacher",
      });

      final token = data["token"] as String;
      final user = data["user"] as Map<String, dynamic>;
      final role = (user["role"] ?? "teacher").toString();

      await AuthStore.save(token, role);

      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
            (_) => false,
      );
    } catch (e) {
      debugPrint("REGISTER ERROR: $e");

      final msg = (e is Map && e["error"] != null) ? e["error"].toString() : "Register failed";
      setState(() => err = msg);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Register Teacher")),
        body: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: "Full name"),
            ),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: "Email"),
            ),
            TextField(
              controller: passCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: "Password"),
            ),
            const SizedBox(height: 12),
            if (err != null) Text(err!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: loading ? null : register,
                child: loading ? const CircularProgressIndicator() : const Text("Create account"),
              ),
            ),
          ],
        ),
      ),
    )
                )
            )
        )
    );
  }
}
