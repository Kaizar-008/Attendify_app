import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'student_screen.dart';
import 'teacher_screen.dart';
import 'admin_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  String _selectedRole = "";
  String _selectedYear = "";
  bool _isLogin = true;

  Future<void> _submitAuthForm() async {
    try {
      if (_isLogin) {
        UserCredential userCred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text.trim(),
          password: _passwordController.text.trim(),
        );

        final uid = userCred.user!.uid;
        final doc = await FirebaseFirestore.instance.collection("users").doc(uid).get();

        if (!doc.exists) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("No role found for this user")),
          );
          return;
        }

        final role = doc["role"];

        if (role == "student") {
          final year = doc["year"];
          final email = _emailController.text.trim();

          if (year == "2nd Year" && !email.endsWith("@sytest.com")) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Invalid email for 2nd Year")),
            );
            await FirebaseAuth.instance.signOut();
            return;
          }
          if (year == "3rd Year" && !email.endsWith("@tytest.com")) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Invalid email for 3rd Year")),
            );
            await FirebaseAuth.instance.signOut();
            return;
          }

          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const StudentScreen()));
        } else if (role == "teacher") {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const TeacherScreen()));
        } else if (role == "admin") {
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const AdminScreen()));
        }
      } else {
        if (_selectedRole != "student") {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Only students can register. Teachers/Admins are added by Admin.")),
          );
          return;
        }

        if (_selectedYear == "") {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Please select your year")),
          );
          return;
        }

        final email = _emailController.text.trim();

        if (_selectedYear == "2nd Year" && !email.endsWith("@sytest.com")) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("2nd Year students must use @sytest.com email")),
          );
          return;
        }
        if (_selectedYear == "3rd Year" && !email.endsWith("@tytest.com")) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("3rd Year students must use @tytest.com email")),
          );
          return;
        }

        UserCredential userCred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: _passwordController.text.trim(),
        );

        await FirebaseFirestore.instance.collection("users").doc(userCred.user!.uid).set({
          "email": email,
          "role": "student",
          "year": _selectedYear,
          "branch": "Computer Science",
        });

        Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const StudentScreen()));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  Widget _buildRoleButton(String role, IconData icon, Color color) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 55),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 26),
      label: Text(role.toUpperCase(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      onPressed: () => setState(() => _selectedRole = role),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text("INGENIOUS", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
              const Text("Smart Attendance System"),
              const SizedBox(height: 40),

              if (_selectedRole == "")
                Column(
                  children: [
                    _buildRoleButton("student", Icons.school, Colors.blue),
                    const SizedBox(height: 16),
                    _buildRoleButton("teacher", Icons.person, Colors.orange),
                    const SizedBox(height: 16),
                    _buildRoleButton("admin", Icons.admin_panel_settings, Colors.red),
                  ],
                ),

              if (_selectedRole != "")
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        Text(_isLogin ? "Login as $_selectedRole" : "Register as $_selectedRole", style: const TextStyle(fontSize: 20)),
                        const SizedBox(height: 20),
                        TextField(controller: _emailController, decoration: const InputDecoration(labelText: "Email")),
                        const SizedBox(height: 12),
                        TextField(controller: _passwordController, obscureText: true, decoration: const InputDecoration(labelText: "Password")),
                        if (_selectedRole == "student" && !_isLogin)
                          DropdownButtonFormField<String>(
                            value: _selectedYear.isEmpty ? null : _selectedYear,
                            items: const [
                              DropdownMenuItem(value: "2nd Year", child: Text("2nd Year")),
                              DropdownMenuItem(value: "3rd Year", child: Text("3rd Year")),
                            ],
                            onChanged: (val) => setState(() => _selectedYear = val ?? ""),
                            decoration: const InputDecoration(labelText: "Select Year"),
                          ),
                        const SizedBox(height: 20),
                        ElevatedButton(onPressed: _submitAuthForm, child: Text(_isLogin ? "Login" : "Register")),
                        if (_selectedRole == "student")
                          TextButton(
                            onPressed: () => setState(() => _isLogin = !_isLogin),
                            child: Text(_isLogin ? "Create new account" : "Already have account? Login"),
                          ),
                        TextButton(onPressed: () => setState(() { _selectedRole = ""; _isLogin = true; _selectedYear = ""; }), child: const Text("⬅ Back")),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
