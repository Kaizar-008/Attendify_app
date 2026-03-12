import 'dart:typed_data';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:path_provider/path_provider.dart';

class MarkAttendanceScreen extends StatefulWidget {
  const MarkAttendanceScreen({super.key});
  @override
  State<MarkAttendanceScreen> createState() => _MarkAttendanceScreenState();
}

class _MarkAttendanceScreenState extends State<MarkAttendanceScreen> {
  CameraController? _controller;
  late FaceDetector _faceDetector;
  bool _isDetecting = false;
  bool _faceDetected = false;
  DateTime _lastProcess = DateTime.fromMillisecondsSinceEpoch(0);

  String? _studentEmail;
  String? _studentYear;
  String? _studentBranch;
  String? _studentName;

  String? _sessionId;
  String? _sessionSubject;
  String? _sessionProfessor;

  String _message = "Checking session...";

  @override
  void initState() {
    super.initState();
    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(performanceMode: FaceDetectorMode.fast),
    );
    _loadStudentAndSession();
  }

  @override
  void dispose() {
    _stopCamera();
    _faceDetector.close();
    super.dispose();
  }

  Future<void> _stopCamera() async {
    try {
      if (_controller != null) {
        if (_controller!.value.isStreamingImages) {
          await _controller!.stopImageStream();
        }
        await _controller!.dispose();
        _controller = null;
      }
    } catch (_) {}
  }

  Future<void> _loadStudentAndSession() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _message = "Not signed in");
      return;
    }

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = userDoc.data() ?? {};

      _studentEmail = data['email'] ?? user.email ?? '';
      _studentYear = data['year']?.toString();
      _studentBranch = data['branch']?.toString();
      _studentName = data['name']?.toString();

      if (_studentYear == null || _studentBranch == null) {
        setState(() => _message =
        "Student profile incomplete (year/branch). Ask admin to update.");
        return;
      }

      // find active session
      final sessionSnap = await FirebaseFirestore.instance
          .collection('sessions')
          .where('year', isEqualTo: _studentYear)
          .where('branch', isEqualTo: _studentBranch)
          .where('isActive', isEqualTo: true)
          .limit(1)
          .get();

      if (sessionSnap.docs.isEmpty) {
        setState(() => _message = "No attendance session active right now.");
        return;
      }

      final sessionDoc = sessionSnap.docs.first;
      _sessionId = sessionDoc.id;
      _sessionSubject =
          (sessionDoc.data() as Map<String, dynamic>)['subject']?.toString() ??
              '';
      _sessionProfessor =
          (sessionDoc.data() as Map<String, dynamic>)['professor']?.toString() ??
              '';

      // check duplicate
      final already = await FirebaseFirestore.instance
          .collection('attendance')
          .where('sessionId', isEqualTo: _sessionId)
          .where('email', isEqualTo: _studentEmail)
          .limit(1)
          .get();

      if (already.docs.isNotEmpty) {
        setState(() => _message =
        "You have already marked attendance for $_sessionSubject.");
        return;
      }

      setState(() =>
      _message = "Session active: $_sessionSubject • $_sessionProfessor");

      await _startCamera();
    } catch (e) {
      setState(() => _message = "Error checking session: $e");
    }
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      final front = cameras.firstWhere(
              (c) => c.lensDirection == CameraLensDirection.front,
          orElse: () => cameras.first);
      _controller =
          CameraController(front, ResolutionPreset.medium, enableAudio: false);
      await _controller!.initialize();
      if (!mounted) return;

      await _controller!.startImageStream(_processCameraImage);
      setState(() {
        _message = "Align your face inside the frame.";
        _faceDetected = false;
      });
    } catch (e) {
      setState(() => _message = "Camera error: $e");
    }
  }

  void _processCameraImage(CameraImage image) async {
    final now = DateTime.now();
    if (now.difference(_lastProcess).inMilliseconds < 700) return;
    _lastProcess = now;

    if (_isDetecting) return;
    _isDetecting = true;

    try {
      final BytesBuilder builder = BytesBuilder();
      for (final plane in image.planes) builder.add(plane.bytes);
      final bytes = builder.toBytes();

      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: InputImageRotation.rotation0deg,
          format: InputImageFormat.nv21,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );

      final faces = await _faceDetector.processImage(inputImage);

      if (faces.isNotEmpty && !_faceDetected) {
        if (mounted) {
          setState(() {
            _faceDetected = true;
            _message = "Face detected — press Confirm to mark attendance";
          });
        }
      } else if (faces.isEmpty && _faceDetected) {
        if (mounted) {
          setState(() {
            _faceDetected = false;
            _message = "Align your face inside the frame.";
          });
        }
      }
    } catch (e) {
      debugPrint("Face detection error: $e");
    } finally {
      _isDetecting = false;
    }
  }

  Future<void> _confirmAndSaveAttendance() async {
    if (_sessionId == null || _studentEmail == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Session or student info missing.")),
      );
      return;
    }

    try {
      // take photo
      final picture = await _controller?.takePicture();
      if (picture == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Failed to capture photo.")),
        );
        return;
      }

      // upload to Supabase
      final supabase = Supabase.instance.client;
      final fileBytes = await picture.readAsBytes();
      final fileName =
          "${_studentEmail}_${DateTime.now().millisecondsSinceEpoch}.jpg";

      final uploadResponse = await supabase.storage
          .from('attendance_photos') // bucket name
          .uploadBinary(fileName, fileBytes,
          fileOptions: const FileOptions(contentType: 'image/jpeg'));

      if (uploadResponse.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Photo upload failed.")),
        );
        return;
      }

      // get public URL
      final photoUrl =
      supabase.storage.from('attendance_photos').getPublicUrl(fileName);

      // save attendance in Firestore
      final date = DateFormat('yyyy-MM-dd').format(DateTime.now());

      await FirebaseFirestore.instance.collection('attendance').add({
        'sessionId': _sessionId,
        'email': _studentEmail,
        'name': _studentName ?? '',
        'subject': _sessionSubject ?? '',
        'professor': _sessionProfessor ?? '',
        'date': date,
        'status': 'Present',
        'timestamp': FieldValue.serverTimestamp(),
        'year': _studentYear ?? '',
        'branch': _studentBranch ?? '',
        'photoUrl': photoUrl, // ✅ photo stored in Supabase
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Attendance saved.")),
      );

      await _stopCamera();
      setState(() {
        _faceDetected = false;
        _message = "Attendance marked successfully.";
      });
    } catch (e) {
      debugPrint("Save attendance error: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to save: $e")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mark Attendance')),
      body: Column(
        children: [
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(_message,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _controller == null || !_controller!.value.isInitialized
                ? const Center(
                child: Icon(Icons.camera_alt_outlined,
                    size: 120, color: Colors.grey))
                : CameraPreview(_controller!),
          ),
          const SizedBox(height: 12),
          if (_faceDetected)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12.0),
              child: ElevatedButton.icon(
                onPressed: _confirmAndSaveAttendance,
                icon: const Icon(Icons.check),
                label: const Text('Confirm Attendance'),
                style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    minimumSize: const Size.fromHeight(50)),
              ),
            ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
