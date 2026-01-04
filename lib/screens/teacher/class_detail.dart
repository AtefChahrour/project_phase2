import 'package:flutter/material.dart';
import '../../api/api.dart';
import 'take_attendance.dart';

class ClassDetailScreen extends StatefulWidget {
  final Map<String, dynamic> classObj;
  const ClassDetailScreen({super.key, required this.classObj});

  @override
  State<ClassDetailScreen> createState() => _ClassDetailScreenState();
}

class _ClassDetailScreenState extends State<ClassDetailScreen> {
  bool loading = true;
  List<dynamic> students = [];
  List<dynamic> sessions = [];
  String? err;

  Future<void> load() async {
    setState(() {
      loading = true;
      err = null;
    });

    try {
      final classId = widget.classObj["id"];
      students = await Api.getList("/classes/$classId/students", auth: true);
      sessions = await Api.getList("/classes/$classId/sessions", auth: true);
    } catch (e) {
      err = "Failed to load class info";
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  Future<void> createSession(DateTime date) async {
    final classId = widget.classObj["id"];
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    final s = "$y-$m-$d";

    await Api.post("/classes/$classId/sessions", {"session_date": s}, auth: true);
    await load();
  }

  Future<void> addStudentDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Add Student"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: "Full name"),
            ),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: "Email (optional)"),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text("Add")),
        ],
      ),
    );

    if (ok != true) return;

    final fullName = nameCtrl.text.trim();
    final email = emailCtrl.text.trim();

    if (fullName.length < 2) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Enter a valid student name")));
      return;
    }

    try {
      final classId = widget.classObj["id"];
      await Api.post(
        "/classes/$classId/students",
        {
          "full_name": fullName,
          "email": email.isEmpty ? null : email,
        },
        auth: true,
      );
      await load();
    } catch (e) {
      if (!mounted) return;
      final msg = (e is Map && e["error"] != null) ? e["error"].toString() : "Could not add student";
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.classObj;
    final classId = c["id"] as int;

    return Scaffold(
      appBar: AppBar(title: Text(c["name"] ?? "Class")),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : err != null
          ? Center(child: Text(err!))
          : RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text("Join code: ${c["join_code"]}", style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 16),

            Row(
              children: [
                const Expanded(
                  child: Text(
                    "Sessions",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2100),
                      initialDate: DateTime.now(),
                    );
                    if (picked == null) return;

                    try {
                      await createSession(picked);
                    } catch (e) {
                      if (!mounted) return;
                      final msg = (e is Map && e["error"] != null)
                          ? e["error"].toString()
                          : "Could not create session (maybe already exists)";
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                    }
                  },
                  child: const Text("Add date"),
                )
              ],
            ),

            if (sessions.isEmpty) const Text("No sessions yet."),
            for (final s in sessions)
              ListTile(
                title: Text("Date: ${s["session_date"]}"),
                trailing: const Icon(Icons.how_to_reg),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TakeAttendanceScreen(
                      classId: classId,
                      sessionId: s["id"],
                      sessionDate: s["session_date"],
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 16),

            Row(
              children: [
                const Expanded(
                  child: Text(
                    "Students",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: addStudentDialog,
                  child: const Text("Add student"),
                ),
              ],
            ),

            if (students.isEmpty) const Text("No students added yet."),
            for (final st in students)
              ListTile(
                title: Text(st["full_name"] ?? "Student"),
                subtitle: Text(st["email"] ?? ""),
              ),
          ],
        ),
      ),
    );
  }
}
