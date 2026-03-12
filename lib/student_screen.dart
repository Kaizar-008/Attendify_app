import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_screen.dart';
import 'mark_attendance_screen.dart';
import 'photo_viewer.dart';

class StudentScreen extends StatefulWidget {
  const StudentScreen({super.key});
  @override
  State<StudentScreen> createState() => _StudentScreenState();
}

class _StudentScreenState extends State<StudentScreen> {
  int _selectedIndex = 0;
  String _name = '';
  String _email = '';
  String _year = '';
  String _branch = '';

  final user = FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _loadStudentInfo();
  }

  Future<void> _loadStudentInfo() async {
    if (user == null) return;
    final doc = await FirebaseFirestore.instance.collection('users').doc(user!.uid).get();
    final data = doc.data() ?? {};
    setState(() {
      _name = data['name']?.toString() ?? '';
      _email = data['email']?.toString() ?? user!.email ?? '';
      _year = data['year']?.toString() ?? '';
      _branch = data['branch']?.toString() ?? '';
    });
  }

  void _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
    }
  }

  Widget _buildTimetableTab() {
    final timetable = {
      "2nd Year": {
        "Monday": ["9-10 Python", "10-10:30 Linux", "11-12 Java"],
        "Tuesday": ["9-10 Soft Skills", "10-10:30 Linux", "11-12 C++"],
        "Wednesday": ["9-10 DSA", "10-10:30 Linux", "11-12 Digital Marketing"],
      },
      "3rd Year": {
        "Monday": ["9-10 Linux", "10-10:30 AI", "11-12 Game Programming"],
        "Tuesday": ["9-10 Linux", "10-10:30 Info Security", "11-12 AI"],
        "Wednesday": ["9-10 Linux", "10-10:30 Game Programming", "11-12 Web Dev"],
      }
    };

    final yearTable = timetable[_year] ?? {};
    if (yearTable.isEmpty) return const Center(child: Text("No timetable available."));

    return ListView(
      children: yearTable.entries.map((e) {
        return Card(
          margin: const EdgeInsets.all(8),
          child: ListTile(
            title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: e.value.map((s) => Text("• $s")).toList()),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMarkAttendanceTab() {
    return Center(
      child: ElevatedButton.icon(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MarkAttendanceScreen())),
        icon: const Icon(Icons.camera_alt),
        label: const Text("Open Camera to Mark Attendance"),
      ),
    );
  }

  Widget _buildHistoryTab() {
    if (_email.isEmpty) return const Center(child: CircularProgressIndicator());

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('attendance').where('email', isEqualTo: _email).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());

        final docs = List<QueryDocumentSnapshot>.from(snap.data!.docs);

        if (docs.isEmpty) return const Center(child: Text("No attendance records yet."));

        // calculate stats safely
        int total = docs.length;
        int present = docs.where((d) => (d.data() as Map<String, dynamic>)['status']?.toString() == 'Present').length;
        double percent = total > 0 ? (present / total) : 0;

        // sort by timestamp
        docs.sort((a, b) {
          final ta = (a.data() as Map<String, dynamic>)['timestamp'];
          final tb = (b.data() as Map<String, dynamic>)['timestamp'];
          final aa = ta is Timestamp ? ta.toDate().millisecondsSinceEpoch : 0;
          final bb = tb is Timestamp ? tb.toDate().millisecondsSinceEpoch : 0;
          return bb.compareTo(aa);
        });

        return Column(
          children: [
            const SizedBox(height: 12),
            Text('Attendance Percentage: ${(percent * 100).toStringAsFixed(1)}%', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LinearProgressIndicator(value: percent, minHeight: 10),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                children: docs.map((d) {
                  final m = d.data() as Map<String, dynamic>;
                  final date = m['date']?.toString() ?? '';
                  final subject = m['subject']?.toString() ?? '';
                  final prof = m['professor']?.toString() ?? '';
                  final status = m['status']?.toString() ?? '';
                  final photoUrl = m['photoUrl']?.toString();

                  return Card(
                    margin: const EdgeInsets.all(8),
                    child: ListTile(
                      leading: photoUrl != null
                          ? GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => PhotoViewer(imageUrl: photoUrl)),
                          );
                        },
                        child: CircleAvatar(backgroundImage: NetworkImage(photoUrl), radius: 24),
                      )
                          : const Icon(Icons.person),
                      title: Text(subject),
                      subtitle: Text('$date • $prof'),
                      trailing: Text(status),
                    ),
                  );
                }).toList(),
              ),
            )
          ],
        );
      },
    );
  }

  Widget _buildProfileTab() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Name: ${_name.isNotEmpty ? _name : "N/A"}'),
          Text('Email: ${_email.isNotEmpty ? _email : "N/A"}'),
          Text('Year: ${_year.isNotEmpty ? _year : "N/A"}'),
          Text('Branch: ${_branch.isNotEmpty ? _branch : "N/A"}'),
          const SizedBox(height: 20),
          ElevatedButton.icon(onPressed: _logout, icon: const Icon(Icons.logout), label: const Text('Logout'), style: ElevatedButton.styleFrom(backgroundColor: Colors.red)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [_buildTimetableTab(), _buildMarkAttendanceTab(), _buildHistoryTab(), _buildProfileTab()];

    return Scaffold(
      appBar: AppBar(title: const Text('Student Dashboard')),
      body: tabs[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Colors.blue.shade50,
        selectedItemColor: Colors.blue,
        unselectedItemColor: Colors.grey,
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.schedule), label: 'Timetable'),
          BottomNavigationBarItem(icon: Icon(Icons.camera), label: 'Attendance'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'History'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}
