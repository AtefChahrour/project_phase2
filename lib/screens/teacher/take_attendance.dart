import 'package:flutter/material.dart';
import '../../api/api.dart';

class TakeAttendanceScreen extends StatefulWidget {
  final int classId;
  final int sessionId;
  final String sessionDate;

  const TakeAttendanceScreen({
    super.key,
    required this.classId,
    required this.sessionId,
    required this.sessionDate,
  });

  @override
  State<TakeAttendanceScreen> createState() => _TakeAttendanceScreenState();
}

class _TakeAttendanceScreenState extends State<TakeAttendanceScreen> {
  bool loading = true;
  String? err;
  List<dynamic> students = [];

  final Map<int, String> statusByStudent = {};

  Future<void> load() async {
    setState(() { loading = true; err = null; });
    try {
      students = await Api.getList("/classes/${widget.classId}/students", auth: true);
      for (final st in students) {
        final id = st["id"] as int;
        statusByStudent.putIfAbsent(id, () => "present");
      }
    } catch (e) {
      err = "Failed to load students";
    } finally {
      setState(() => loading = false);
    }
  }

  Future<void> submit() async {
    final records = students.map((st) {
      final id = st["id"] as int;
      return {
        "student_id": id,
        "status": statusByStudent[id] ?? "present",
        "note": null
      };
    }).toList();

    await Api.post("/sessions/${widget.sessionId}/attendance", {"records": records}, auth: true);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Attendance saved")));
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Attendance ${widget.sessionDate}")),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : err != null
          ? Center(child: Text(err!))
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final st in students)
            Card(
              child: ListTile(
                title: Text(st["full_name"] ?? "Student"),
                subtitle: Text(st["email"] ?? ""),
                trailing: DropdownButton<String>(
                  value: statusByStudent[st["id"] as int] ?? "present",
                  items: const [
                    DropdownMenuItem(value: "present", child: Text("Present")),
                    DropdownMenuItem(value: "absent", child: Text("Absent")),
                    DropdownMenuItem(value: "late", child: Text("Late")),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    setState(() => statusByStudent[st["id"] as int] = v);
                  },
                ),
              ),
            ),

          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: submit,
              child: const Text("Submit attendance"),
            ),
          )
        ],
      ),
    );
  }
}
