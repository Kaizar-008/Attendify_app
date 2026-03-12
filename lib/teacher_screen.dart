import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_screen.dart';
import 'photo_viewer.dart';

class TeacherScreen extends StatefulWidget {
  const TeacherScreen({super.key});
  @override
  State<TeacherScreen> createState() => _TeacherScreenState();
}

class _TeacherScreenState extends State<TeacherScreen> {
  int _selectedIndex = 0;
  String _name = '';
  String _email = '';
  List<String> _subjects = [];
  final user = FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _loadTeacher();
  }

  Future<void> _loadTeacher() async {
    if (user == null) return;
    final doc = await FirebaseFirestore.instance.collection('users').doc(user!.uid).get();
    final data = doc.data() ?? {};
    setState(() {
      _name = data['name']?.toString() ?? '';
      _email = data['email']?.toString() ?? '';
      _subjects = List<String>.from(data['subjects'] ?? []);
    });
  }

  void _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
  }

  Widget _lecturesTab() {
    if (_subjects.isEmpty) return const Center(child: Text('No subjects assigned.'));
    return ListView(children: _subjects.map((s) => Card(margin: const EdgeInsets.all(8), child: ListTile(leading: const Icon(Icons.book, color: Colors.orange), title: Text(s)))).toList());
  }

  Future<void> _startSession(String subj) async {
    final year = await showDialog<String>(
      context: context,
      builder: (_) => SimpleDialog(
        title: Text('Start $subj for'),
        children: [
          SimpleDialogOption(onPressed: () => Navigator.pop(context, '2nd Year'), child: const Text('2nd Year')),
          SimpleDialogOption(onPressed: () => Navigator.pop(context, '3rd Year'), child: const Text('3rd Year')),
        ],
      ),
    );
    if (year == null) return;

    await FirebaseFirestore.instance.collection('sessions').add({
      'subject': subj,
      'professor': _name,
      'email': _email,
      'branch': 'Computer Science',
      'year': year,
      'startTime': FieldValue.serverTimestamp(),
      'isActive': true,
    });

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Started $subj for $year')));
  }

  Widget _startSessionTab() {
    return Column(
      children: [
        const SizedBox(height: 8),
        const Text('Start a new session', style: TextStyle(fontWeight: FontWeight.bold)),
        Expanded(
          child: ListView(children: _subjects.map((s) => Card(margin: const EdgeInsets.all(8), child: ListTile(leading: const Icon(Icons.play_circle, color: Colors.green), title: Text('Start: $s'), trailing: ElevatedButton(onPressed: () => _startSession(s), child: const Text('Start'))))).toList()),
        ),
        const Divider(),
        const Text('Active Sessions', style: TextStyle(fontWeight: FontWeight.bold)),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('sessions').where('professor', isEqualTo: _name).where('isActive', isEqualTo: true).snapshots(),
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              final docs = snap.data!.docs;
              if (docs.isEmpty) return const Center(child: Text('No active sessions'));
              return ListView(
                children: docs.map((d) {
                  final m = d.data() as Map<String, dynamic>;
                  return Card(
                    margin: const EdgeInsets.all(8),
                    child: ListTile(
                      leading: const Icon(Icons.class_, color: Colors.blue),
                      title: Text('${m['subject'] ?? ''} (${m['year'] ?? ''})'),
                      subtitle: const Text('Active'),
                      trailing: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                        onPressed: () async {
                          await FirebaseFirestore.instance.collection('sessions').doc(d.id).update({'isActive': false});
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Ended ${m['subject'] ?? ''}')));
                        },
                        child: const Text('End'),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _viewAttendanceTab() {
    if (_name.isEmpty) return const Center(child: CircularProgressIndicator());

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('attendance').where('professor', isEqualTo: _name).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());

        final docs = List<QueryDocumentSnapshot>.from(snap.data!.docs);
        docs.sort((a, b) {
          final ta = (a.data() as Map<String, dynamic>)['timestamp'];
          final tb = (b.data() as Map<String, dynamic>)['timestamp'];
          final aa = ta is Timestamp ? ta.toDate().millisecondsSinceEpoch : 0;
          final bb = tb is Timestamp ? tb.toDate().millisecondsSinceEpoch : 0;
          return bb.compareTo(aa);
        });

        if (docs.isEmpty) return const Center(child: Text('No attendance records yet.'));

        return ListView(children: docs.map((d) {
          final m = d.data() as Map<String, dynamic>;
          final photoUrl = m['photoUrl']?.toString();
          return Card(
            margin: const EdgeInsets.all(8),
            child: ListTile(
              leading: photoUrl != null
                  ? GestureDetector(
                onTap: () {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => PhotoViewer(imageUrl: photoUrl)));
                },
                child: CircleAvatar(backgroundImage: NetworkImage(photoUrl)),
              )
                  : const Icon(Icons.person),
              title: Text(m['email']?.toString() ?? ''),
              subtitle: Text('${m['subject'] ?? ''} • ${m['status'] ?? ''}'),
              trailing: Text(m['date']?.toString() ?? ''),
            ),
          );
        }).toList());
      },
    );
  }

  Widget _profileTab() {
    return Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Text('Name: ${_name.isNotEmpty ? _name : "N/A"}'),
      Text('Email: ${_email.isNotEmpty ? _email : "N/A"}'),
      Text('Subjects: ${_subjects.join(", ")}'),
      const SizedBox(height: 20),
      ElevatedButton.icon(onPressed: _logout, icon: const Icon(Icons.logout), label: const Text('Logout'), style: ElevatedButton.styleFrom(backgroundColor: Colors.red))
    ]));
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [_lecturesTab(), _startSessionTab(), _viewAttendanceTab(), _profileTab()];
    return Scaffold(
      appBar: AppBar(title: const Text('Teacher Dashboard')),
      body: tabs[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Colors.blue.shade50,
        selectedItemColor: Colors.blue,
        unselectedItemColor: Colors.grey,
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.book), label: 'Lectures'),
          BottomNavigationBarItem(icon: Icon(Icons.play_arrow), label: 'Sessions'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Attendance'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
