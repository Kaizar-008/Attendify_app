import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_screen.dart';
import 'photo_viewer.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  int _selectedIndex = 0;
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passController = TextEditingController();
  final _teacherSubjectsController = TextEditingController();
  String _selectedYear = '2nd Year';

  String? _filterYear;
  String? _filterProfessor;

  void _clearFields() {
    _nameController.clear();
    _emailController.clear();
    _passController.clear();
    _teacherSubjectsController.clear();
    _selectedYear = '2nd Year';
  }

  Future<void> _addStudent() async {
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passController.text.trim(),
      );
      await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).set({
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'role': 'student',
        'year': _selectedYear,
        'branch': 'Computer Science',
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Student added')));
      _clearFields();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _addTeacher() async {
    try {
      final cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passController.text.trim(),
      );
      await FirebaseFirestore.instance.collection('users').doc(cred.user!.uid).set({
        'name': _nameController.text.trim(),
        'email': _emailController.text.trim(),
        'role': 'teacher',
        'subjects': _teacherSubjectsController.text.split(',').map((s) => s.trim()).toList(),
        'branch': 'Computer Science',
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Teacher added')));
      _clearFields();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Widget _buildAddStudentTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          const Text('Add Student', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'Name')),
          TextField(controller: _emailController, decoration: const InputDecoration(labelText: 'Email')),
          TextField(controller: _passController, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _selectedYear,
            items: const [
              DropdownMenuItem(value: '2nd Year', child: Text('2nd Year')),
              DropdownMenuItem(value: '3rd Year', child: Text('3rd Year')),
            ],
            onChanged: (val) => setState(() => _selectedYear = val ?? '2nd Year'),
            decoration: const InputDecoration(labelText: 'Year'),
          ),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: _addStudent, child: const Text('Add Student')),
        ],
      ),
    );
  }

  Widget _buildAddTeacherTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView(
        children: [
          const Text('Add Teacher', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          TextField(controller: _nameController, decoration: const InputDecoration(labelText: 'Name')),
          TextField(controller: _emailController, decoration: const InputDecoration(labelText: 'Email')),
          TextField(controller: _passController, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
          const SizedBox(height: 12),
          TextField(controller: _teacherSubjectsController, decoration: const InputDecoration(labelText: 'Subjects (comma separated)')),
          const SizedBox(height: 16),
          ElevatedButton(onPressed: _addTeacher, child: const Text('Add Teacher')),
        ],
      ),
    );
  }

  Widget _buildAttendanceTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(children: [
            DropdownButtonFormField<String>(
              value: _filterYear,
              hint: const Text('Filter Year'),
              items: const [
                DropdownMenuItem(value: '2nd Year', child: Text('2nd Year')),
                DropdownMenuItem(value: '3rd Year', child: Text('3rd Year')),
              ],
              onChanged: (val) => setState(() => _filterYear = val),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _filterProfessor,
              hint: const Text('Filter Professor'),
              items: const [
                DropdownMenuItem(value: 'Prof. Hatim K', child: Text('Prof. Hatim K')),
                DropdownMenuItem(value: 'Prof. Sana Khan', child: Text('Prof. Sana Khan')),
                DropdownMenuItem(value: 'Prof. Shahid A', child: Text('Prof. Shahid A')),
                DropdownMenuItem(value: 'Prof. Rameeza Khan', child: Text('Prof. Rameeza Khan')),
                DropdownMenuItem(value: 'Prof. Arun M', child: Text('Prof. Arun M')),
                DropdownMenuItem(value: 'Prof. Pankaj Patil', child: Text('Prof. Pankaj Patil')),
                DropdownMenuItem(value: 'Prof. Salman Khan', child: Text('Prof. Salman Khan')),
              ],
              onChanged: (val) => setState(() => _filterProfessor = val),
            ),
          ]),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('attendance').snapshots(),
            builder: (context, snap) {
              if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
              if (!snap.hasData) return const Center(child: CircularProgressIndicator());
              var docs = List<QueryDocumentSnapshot>.from(snap.data!.docs);

              // filtering
              if (_filterYear != null) {
                docs = docs.where((d) {
                  final m = d.data() as Map<String, dynamic>;
                  return (m['year']?.toString() ?? '') == _filterYear;
                }).toList();
              }
              if (_filterProfessor != null) {
                docs = docs.where((d) {
                  final m = d.data() as Map<String, dynamic>;
                  return (m['professor']?.toString() ?? '') == _filterProfessor;
                }).toList();
              }

              // sort
              docs.sort((a, b) {
                final ta = (a.data() as Map<String, dynamic>)['timestamp'];
                final tb = (b.data() as Map<String, dynamic>)['timestamp'];
                final aa = ta is Timestamp ? ta.toDate().millisecondsSinceEpoch : 0;
                final bb = tb is Timestamp ? tb.toDate().millisecondsSinceEpoch : 0;
                return bb.compareTo(aa);
              });

              if (docs.isEmpty) return const Center(child: Text('No attendance found'));

              return ListView(
                children: docs.map((d) {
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
                      subtitle: Text('${m['subject'] ?? ''} • ${m['professor'] ?? ''}'),
                      trailing: Text(m['date']?.toString() ?? ''),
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

  Widget _buildProfileTab() {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('Admin Dashboard', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: () async {
            await FirebaseAuth.instance.signOut();
            if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
          },
          icon: const Icon(Icons.logout),
          label: const Text('Logout'),
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [_buildAddStudentTab(), _buildAddTeacherTab(), _buildAttendanceTab(), _buildProfileTab()];
    return Scaffold(
      appBar: AppBar(title: const Text('Admin Dashboard')),
      body: tabs[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: Colors.blue.shade50,
        selectedItemColor: Colors.blue,
        unselectedItemColor: Colors.grey,
        currentIndex: _selectedIndex,
        onTap: (i) => setState(() => _selectedIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.school), label: 'Add Student'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: 'Add Teacher'),
          BottomNavigationBarItem(icon: Icon(Icons.list_alt), label: 'Attendance'),
          BottomNavigationBarItem(icon: Icon(Icons.admin_panel_settings), label: 'Profile'),
        ],
      ),
    );
  }
}