import 'package:flutter/material.dart';
import '../../api/api.dart';
import 'create_class.dart';
import 'class_detail.dart';

class TeacherClassesScreen extends StatefulWidget {
  const TeacherClassesScreen({super.key});

  @override
  State<TeacherClassesScreen> createState() => _TeacherClassesScreenState();
}

class _TeacherClassesScreenState extends State<TeacherClassesScreen> {
  bool loading = true;
  String? err;
  List<dynamic> classes = [];

  Future<void> load() async {
    setState(() { loading = true; err = null; });
    try {
      classes = await Api.getList("/classes", auth: true);
    } catch (e) {
      err = "Failed to load classes";
    } finally {
      setState(() => loading = false);
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (err != null) return Center(child: Text(err!));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const CreateClassScreen()));
                await load();
              },
              child: const Text("Create new class"),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: classes.length,
            itemBuilder: (_, i) {
              final c = classes[i] as Map<String, dynamic>;
              return ListTile(
                title: Text(c["name"] ?? "Class"),
                subtitle: Text("Join code: ${c["join_code"]}"),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ClassDetailScreen(classObj: c)),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
