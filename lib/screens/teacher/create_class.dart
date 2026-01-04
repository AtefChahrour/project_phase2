import 'package:flutter/material.dart';
import '../../api/api.dart';

class CreateClassScreen extends StatefulWidget {
  const CreateClassScreen({super.key});

  @override
  State<CreateClassScreen> createState() => _CreateClassScreenState();
}

class _CreateClassScreenState extends State<CreateClassScreen> {
  final nameCtrl = TextEditingController();
  final sectionCtrl = TextEditingController();
  bool loading = false;
  String? err;

  Future<void> create() async {
    setState(() { loading = true; err = null; });
    try {
      await Api.post("/classes", {
        "name": nameCtrl.text.trim(),
        "section": sectionCtrl.text.trim().isEmpty ? null : sectionCtrl.text.trim(),
      }, auth: true);

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      setState(() => err = (e is Map && e["error"] != null) ? e["error"].toString() : "Create failed");
    } finally {
      setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    sectionCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Create Class")),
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
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "Class name")),
            TextField(controller: sectionCtrl, decoration: const InputDecoration(labelText: "Section (optional)")),
            const SizedBox(height: 12),
            if (err != null) Text(err!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: loading ? null : create,
                child: loading ? const CircularProgressIndicator() : const Text("Create"),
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
