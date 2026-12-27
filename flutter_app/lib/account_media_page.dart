import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

const _mediaBlue = Color(0xFF0A66FF);

class PrivateProfileAvatar extends StatelessWidget {
  const PrivateProfileAvatar({super.key, required this.name, this.size = 86});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return CircleAvatar(radius: size / 2, child: const Icon(Icons.person));
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
      builder: (context, snapshot) {
        final path = snapshot.data?.data()?['profilePhotoPath'] as String?;
        if (path == null || path.isEmpty) {
          return CircleAvatar(
            radius: size / 2,
            backgroundColor: const Color(0xFFE5EEFF),
            child: Text(name.isEmpty ? 'E' : name[0].toUpperCase(),
                style: TextStyle(color: _mediaBlue, fontSize: size * .38, fontWeight: FontWeight.w800)),
          );
        }
        return FutureBuilder<Uint8List?>(
          future: FirebaseStorage.instance.ref(path).getData(5 * 1024 * 1024),
          builder: (context, image) {
            if (image.data == null) {
              return CircleAvatar(radius: size / 2, child: const Icon(Icons.person));
            }
            return CircleAvatar(radius: size / 2, backgroundImage: MemoryImage(image.data!));
          },
        );
      },
    );
  }
}

class AccountMediaPage extends StatefulWidget {
  const AccountMediaPage({super.key});
  @override
  State<AccountMediaPage> createState() => _AccountMediaPageState();
}

class _AccountMediaPageState extends State<AccountMediaPage> {
  final _picker = ImagePicker();
  final _player = AudioPlayer();
  bool _uploadingPhoto = false;
  String? _uploadingTone;

  String get _uid => FirebaseAuth.instance.currentUser!.uid;
  DocumentReference<Map<String, dynamic>> get _profile =>
      FirebaseFirestore.instance.collection('users').doc(_uid);

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _pickPhoto() async {
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1200,
      );
      if (image == null) return;
      setState(() => _uploadingPhoto = true);
      final path = 'users/$_uid/profile/avatar.jpg';
      final ref = FirebaseStorage.instance.ref(path);
      await ref.putFile(
        File(image.path),
        SettableMetadata(contentType: 'image/jpeg'),
      );
      await _profile.set({
        'profilePhotoPath': path,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      _message('Profile photo account-এ সেভ হয়েছে।');
    } catch (e) {
      _message('ছবি সেভ হয়নি। Firebase Storage ও Rules পরীক্ষা করুন। $e');
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _pickTone(String key, String label) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      setState(() => _uploadingTone = key);
      final bytes = file.bytes ??
          (file.path == null ? null : await File(file.path!).readAsBytes());
      if (bytes == null || bytes.isEmpty) {
        throw Exception('Audio file পড়া যায়নি।');
      }
      final ext = (file.extension ?? 'mp3').toLowerCase();
      final path = 'users/$_uid/tones/$key.$ext';
      final contentType = ext == 'm4a'
          ? 'audio/mp4'
          : ext == 'wav'
              ? 'audio/wav'
              : ext == 'ogg'
                  ? 'audio/ogg'
                  : 'audio/mpeg';
      await FirebaseStorage.instance.ref(path).putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
      await _profile.set({
        'settings': {key: path},
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      _message('$label account-এ সেভ হয়েছে।');
    } catch (e) {
      _message('$label সেভ হয়নি। Firebase Storage ও Rules পরীক্ষা করুন। $e');
    } finally {
      if (mounted) setState(() => _uploadingTone = null);
    }
  }

  Future<void> _previewTone(String path, String label) async {
    try {
      final bytes = await FirebaseStorage.instance.ref(path).getData(10 * 1024 * 1024);
      if (bytes == null || bytes.isEmpty) throw Exception('ফাইল পাওয়া যায়নি।');
      await _player.stop();
      await _player.play(BytesSource(bytes));
    } catch (e) {
      _message('$label চালানো যায়নি: $e');
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile photo & tones')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _profile.snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? {};
          final settings = Map<String, dynamic>.from(data['settings'] ?? {});
          final notificationPath = settings['notificationTonePath'] as String?;
          final callPath = settings['callRingtonePath'] as String?;
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: [
                    PrivateProfileAvatar(name: user.displayName ?? user.email ?? 'EXPOSE AIR', size: 92),
                    const SizedBox(height: 12),
                    const Text('Private profile photo', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    const Text('শুধু আপনার account-এর জন্য সংরক্ষিত থাকবে।',
                        textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _uploadingPhoto ? null : _pickPhoto,
                      icon: _uploadingPhoto
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.photo_camera_outlined),
                      label: Text(_uploadingPhoto ? 'Uploading…' : 'Change profile photo'),
                    ),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('MY EXPOSE AIR TONES',
                    style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1, color: Colors.black54)),
              ),
              _toneTile(
                title: 'Notification tone',
                subtitle: 'আপনার message notification-এর পছন্দের tone',
                path: notificationPath,
                busy: _uploadingTone == 'notificationTonePath',
                onChoose: () => _pickTone('notificationTonePath', 'Notification tone'),
                onPreview: notificationPath == null ? null : () => _previewTone(notificationPath, 'Notification tone'),
              ),
              _toneTile(
                title: 'Call ringtone',
                subtitle: 'আপনার account-এর পছন্দের call ringtone',
                path: callPath,
                busy: _uploadingTone == 'callRingtonePath',
                onChoose: () => _pickTone('callRingtonePath', 'Call ringtone'),
                onPreview: callPath == null ? null : () => _previewTone(callPath, 'Call ringtone'),
              ),
              const SizedBox(height: 12),
              const Text(
                'ছবি ও tone আপনার account ID-র private Storage folder-এ রাখা হয়। অন্য user-এর folder পড়ার অনুমতি নেই। '
                'এই ধাপে tone নির্বাচন, account-এ সংরক্ষণ ও preview চালু হয়েছে; Android system/FCM notification এবং incoming-call sound-এ tone প্রয়োগের জন্য আলাদা notification integration প্রয়োজন।',
                style: TextStyle(color: Colors.black54, fontSize: 12, height: 1.45),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _toneTile({
    required String title,
    required String subtitle,
    required String? path,
    required bool busy,
    required VoidCallback onChoose,
    required VoidCallback? onPreview,
  }) {
    return Card(
      color: Colors.white,
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFE5EEFF),
          child: Icon(Icons.music_note, color: _mediaBlue),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(path == null ? subtitle : 'Saved to your account'),
        trailing: busy
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
            : Wrap(mainAxisSize: MainAxisSize.min, children: [
                if (path != null)
                  IconButton(onPressed: onPreview, icon: const Icon(Icons.play_arrow, color: _mediaBlue)),
                IconButton(onPressed: onChoose, icon: const Icon(Icons.upload_file, color: _mediaBlue)),
              ]),
      ),
    );
  }
}
