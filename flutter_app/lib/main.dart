import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'auth_screen.dart';
import 'account_media_page.dart';

const blue = Color(0xFF145BDB);
const gold = Color(0xFFFFC94A);
const navy = Color(0xFF071A3D);
const ink = Color(0xFF172033);
const muted = Color(0xFF8A94A6);
const page = Color(0xFFF7F9FC);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase is initialized by the Android Google Services configuration.
  await Firebase.initializeApp();
  runApp(const ExposeAirApp());
}

class ExposeAirApp extends StatelessWidget {
  const ExposeAirApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'EXPOSE AIR',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: page,
      colorScheme: ColorScheme.fromSeed(seedColor: blue, primary: blue),
      appBarTheme: const AppBarTheme(backgroundColor: navy, foregroundColor: Colors.white, elevation: 0, centerTitle: false),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: navy, indicatorColor: gold.withOpacity(.22),
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
        color: states.contains(WidgetState.selected) ? gold : Colors.white70,
        fontWeight: states.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w500))),
    ),
    home: const AuthGate(),
  );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.authStateChanges(),
    builder: (context, s) {
      if (s.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return s.data == null ? const AuthScreen() : const MainShell();
    },
  );
}

String chatId(String a, String b) { final ids = [a, b]..sort(); return ids.join('_'); }
String displayName(User? u) => (u?.displayName?.trim().isNotEmpty == true)
    ? u!.displayName!.trim()
    : (u?.email?.split('@').first ?? 'EXPOSE AIR user');

Future<void> _startCall(BuildContext context, String peerId, String peerName, bool video) async {
  final user = FirebaseAuth.instance.currentUser!;
  final ref = FirebaseFirestore.instance.collection('calls').doc();
  await ref.set({
    'callerId': user.uid, 'calleeId': peerId,
    'callerName': displayName(user), 'calleeName': peerName,
    'participants': [user.uid, peerId], 'type': video ? 'video' : 'audio',
    'status': 'preparing', 'createdAt': FieldValue.serverTimestamp(),
  });
  if (context.mounted) {
    Navigator.push(context, MaterialPageRoute(builder: (_) =>
      CallPage(callId: ref.id, peerName: peerName, isCaller: true, video: video)));
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override State<MainShell> createState() => _MainShellState();
}
class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  int tab = 0;
  String search = '';
  @override void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); _ensureProfile(); }
  @override void dispose() { WidgetsBinding.instance.removeObserver(this); _setPresence(false); super.dispose(); }
  @override void didChangeAppLifecycleState(AppLifecycleState state) { _setPresence(state == AppLifecycleState.resumed); }
  Future<void> _setPresence(bool active) async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    try {
      final ref = FirebaseFirestore.instance.collection('users').doc(u.uid);
      final snap = await ref.get();
      final settings = Map<String, dynamic>.from(snap.data()?['settings'] ?? {});
      await ref.set({'isOnline': active && (settings['showOnline'] as bool? ?? true),
        'lastSeenAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
    } catch (_) {}
  }
  Future<void> _ensureProfile() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    await FirebaseFirestore.instance.collection('users').doc(u.uid).set({
      'uid': u.uid, 'name': displayName(u), 'email': u.email ?? '',
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _setPresence(true);
  }
  @override Widget build(BuildContext context) {
    final pages = [
      ChatsPage(search: search),
      const ContactsPage(),
      const CallsPage(),
      const MePage(),
    ];
    return Scaffold(
      body: Column(children: [
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('calls').where('participants', arrayContains: FirebaseAuth.instance.currentUser!.uid).snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const SizedBox.shrink();
            final pending = snapshot.data!.docs.where((d) =>
              d.data()['calleeId'] == FirebaseAuth.instance.currentUser!.uid && d.data()['status'] == 'ringing').toList();
            if (pending.isEmpty) return const SizedBox.shrink();
            final call = pending.first;
            final data = call.data();
            final name = (data['callerName'] ?? 'EXPOSE AIR user').toString();
            final video = data['type'] == 'video';
            return Container(color: blue, child: ListTile(
              leading: Icon(video ? Icons.videocam : Icons.call, color: Colors.white),
              title: Text('Incoming ${video ? 'video' : 'audio'} call', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              subtitle: Text(name, style: const TextStyle(color: Colors.white70)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(onPressed: () => call.reference.update({'status': 'rejected', 'endedAt': FieldValue.serverTimestamp()}),
                  icon: const Icon(Icons.call_end, color: Colors.white)),
                IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) =>
                  CallPage(callId: call.id, peerName: name, isCaller: false, video: video))),
                  icon: const Icon(Icons.call, color: Colors.white)),
              ]),
            ));
          },
        ),
        Expanded(child: IndexedStack(index: tab, children: pages)),
      ]),
      bottomNavigationBar: NavigationBar(
        height: 68, backgroundColor: navy, selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline, color: Colors.white70), selectedIcon: Icon(Icons.chat_bubble, color: gold), label: 'Chats'),
          NavigationDestination(icon: Icon(Icons.people_outline, color: Colors.white70), selectedIcon: Icon(Icons.people, color: gold), label: 'Contacts'),
          NavigationDestination(icon: Icon(Icons.call_outlined, color: Colors.white70), selectedIcon: Icon(Icons.call, color: gold), label: 'Calls'),
          NavigationDestination(icon: Icon(Icons.person_outline, color: Colors.white70), selectedIcon: Icon(Icons.person, color: gold), label: 'Me'),
        ],
      ),
    );
  }
}

class UserAvatar extends StatelessWidget {
  final String name; final double size; final bool online;
  const UserAvatar({super.key, required this.name, this.size = 48, this.online = false});
  @override Widget build(BuildContext context) => Stack(clipBehavior: Clip.none, children: [
    CircleAvatar(radius: size / 2, backgroundColor: const Color(0xFFE5EEFF),
      child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
        style: TextStyle(color: blue, fontWeight: FontWeight.w800, fontSize: size * .38))),
    if (online) Positioned(right: 0, bottom: 0, child: Container(
      width: size * .25, height: size * .25,
      decoration: BoxDecoration(color: const Color(0xFF22C55E), shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2)),
    )),
  ]);
}

class ChatsPage extends StatefulWidget {
  final String search;
  const ChatsPage({super.key, this.search = ''});
  @override State<ChatsPage> createState() => _ChatsPageState();
}
class _ChatsPageState extends State<ChatsPage> {
  bool searching = false;
  final searchController = TextEditingController();
  @override void dispose() { searchController.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 66,
        title: searching
          ? TextField(controller: searchController, autofocus: true, onChanged: (_) => setState(() {}), style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(hintText: 'Search chats', hintStyle: TextStyle(color: Colors.white70), border: InputBorder.none))
          : const Text('EXPOSE AIR', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: .3)),
        leading: Padding(padding: const EdgeInsets.all(9), child: UserAvatar(name: displayName(FirebaseAuth.instance.currentUser), size: 44)),
        actions: [
          IconButton(tooltip: 'Search', onPressed: () => setState(() { searching = !searching; searchController.clear(); }), icon: Icon(searching ? Icons.close : Icons.search)),
          IconButton(tooltip: 'Add friend', onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ContactsPage())), icon: const Icon(Icons.person_add_alt_1)),
        ],
      ),
      body: Column(children: [
        _StoriesStrip(),
        const Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 5), child: Row(children: [
          Text('Messages', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
          Spacer(), Icon(Icons.more_horiz, color: muted),
        ])),
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('chats').where('members', arrayContains: uid).snapshots(),
          builder: (context, s) {
            if (s.hasError) return const _EmptyState(icon: Icons.cloud_off, title: 'Chats unavailable', sub: 'Firestore Rules পরীক্ষা করুন।');
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final docs = s.data!.docs.toList()..sort((a, b) {
              final at = a.data()['updatedAt'] as Timestamp?; final bt = b.data()['updatedAt'] as Timestamp?;
              return (bt?.millisecondsSinceEpoch ?? 0).compareTo(at?.millisecondsSinceEpoch ?? 0);
            });
            final q = searchController.text.trim().toLowerCase();
            final filtered = docs.where((d) {
              final m = d.data(); final members = List<String>.from(m['members'] ?? []);
              final other = members.firstWhere((x) => x != uid, orElse: () => uid);
              final names = Map<String, dynamic>.from(m['memberNames'] ?? {});
              final name = (m['isGroup'] == true ? (m['groupName'] ?? 'Group') : (names[other] ?? 'EXPOSE AIR user')).toString().toLowerCase();
              return q.isEmpty || name.contains(q) || (m['lastMessage'] ?? '').toString().toLowerCase().contains(q);
            }).toList();
            if (filtered.isEmpty) return const _EmptyState(icon: Icons.forum_outlined, title: 'No conversations yet', sub: 'Add a friend and start chatting.');
            return ListView.separated(
              padding: const EdgeInsets.only(top: 2, bottom: 12),
              itemCount: filtered.length,
              separatorBuilder: (_, __) => const Divider(height: 1, indent: 78, endIndent: 16, color: Color(0xFFEFF2F6)),
              itemBuilder: (context, i) {
                final data = filtered[i].data();
                final members = List<String>.from(data['members'] ?? []);
                final other = members.firstWhere((x) => x != uid, orElse: () => uid);
                final names = Map<String, dynamic>.from(data['memberNames'] ?? {});
                final name = (data['isGroup'] == true ? (data['groupName'] ?? 'Group') : (names[other] ?? 'EXPOSE AIR user')).toString();
                final stamp = data['updatedAt'] as Timestamp?;
                final time = stamp == null ? '' : TimeOfDay.fromDateTime(stamp.toDate()).format(context);
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                  leading: UserAvatar(name: name, size: 52),
                  title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700, color: ink)),
                  subtitle: Padding(padding: const EdgeInsets.only(top: 4), child: Text((data['lastMessage'] ?? 'Tap to say hello').toString(),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 13))),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(time, style: const TextStyle(color: muted, fontSize: 11)),
                    const SizedBox(height: 7),
                    if ((data['unreadCount_$uid'] ?? 0) is int && (data['unreadCount_$uid'] ?? 0) > 0)
                      Container(padding: const EdgeInsets.all(6), decoration: const BoxDecoration(color: blue, shape: BoxShape.circle),
                        child: Text('${data['unreadCount_$uid']}', style: const TextStyle(color: Colors.white, fontSize: 10))),
                  ]),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoomPage(peerId: other, peerName: name, chatId: filtered[i].id))),
                );
              },
            );
          },
        )),
      ]),
    );
  }
}

class _StoriesStrip extends StatefulWidget {
  @override State<_StoriesStrip> createState() => _StoriesStripState();
}
class _StoriesStripState extends State<_StoriesStrip> {
  final picker = ImagePicker();
  Future<void> _addStory() async {
    try {
      final file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 82);
      if (file == null) return;
      final user = FirebaseAuth.instance.currentUser!;
      final id = DateTime.now().millisecondsSinceEpoch.toString();
      final ref = FirebaseStorage.instance.ref('stories/${user.uid}/${id}_${file.name}');
      final task = await ref.putFile(File(file.path));
      final url = await task.ref.getDownloadURL();
      await FirebaseFirestore.instance.collection('stories').add({
        'userId': user.uid, 'userName': displayName(user), 'mediaUrl': url,
        'type': 'image', 'createdAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(DateTime.now().add(const Duration(hours: 24))),
      });
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Story আপলোড হয়নি। Storage চালু আছে কি না দেখুন। $e')));
    }
  }
  void _viewStory(Map<String, dynamic> data) {
    showDialog(context: context, builder: (_) => Dialog(
      backgroundColor: Colors.black, insetPadding: const EdgeInsets.all(12),
      child: Stack(children: [
        InteractiveViewer(child: Image.network(data['mediaUrl'], fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Center(child: Text('Story লোড হয়নি', style: TextStyle(color: Colors.white))))),
        Positioned(top: 8, left: 8, child: Text((data['userName'] ?? 'EXPOSE AIR user').toString(),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
        Positioned(top: 0, right: 0, child: IconButton(onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close, color: Colors.white))),
      ]),
    ));
  }
  @override Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: SizedBox(height: 86, child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('stories').where('expiresAt', isGreaterThan: Timestamp.now())
          .orderBy('expiresAt').limit(30).snapshots(),
        builder: (context, s) {
          final docs = s.data?.docs ?? [];
          final storiesByUser = <String, QueryDocumentSnapshot<Map<String, dynamic>>>{};
          for (final d in docs) {
            final id = (d.data()['userId'] ?? '').toString();
            if (id.isNotEmpty) storiesByUser[id] = d;
          }
          final others = storiesByUser.entries.where((e) => e.key != uid).toList();
          return ListView(scrollDirection: Axis.horizontal, children: [
            GestureDetector(onTap: _addStory, child: SizedBox(width: 62, child: Column(children: [
              Stack(children: [
                Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFD5DCE8), width: 2))),
                const Padding(padding: EdgeInsets.all(4), child: CircleAvatar(radius: 23, backgroundColor: Color(0xFFE5EEFF),
                  child: Icon(Icons.add, color: blue, size: 26))),
              ]),
              const SizedBox(height: 5), const Text('Your story', maxLines: 1, style: TextStyle(fontSize: 11, color: ink)),
            ]))),
            ...others.map((entry) {
              final data = entry.value.data();
              final name = (data['userName'] ?? 'User').toString();
              return GestureDetector(onTap: () => _viewStory(data), child: Container(width: 62, margin: const EdgeInsets.only(left: 13),
                child: Column(children: [
                  Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(shape: BoxShape.circle,
                    border: Border.all(color: blue, width: 2)), child: UserAvatar(name: name, size: 46)),
                  const SizedBox(height: 5), Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: ink)),
                ])));
            }),
          ]);
        },
      )),
    );
  }
}

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});
  @override State<ContactsPage> createState() => _ContactsPageState();
}
class _ContactsPageState extends State<ContactsPage> {
  int section = 0; String query = '';
  final sections = const ['Contacts', 'Groups', 'Discover'];
  @override Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Contacts', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [if (section == 1) IconButton(onPressed: () => _createGroup(uid), icon: const Icon(Icons.group_add)) else IconButton(onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Invite link will be added later.'))), icon: const Icon(Icons.person_add_alt_1))]),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 8), child: TextField(
          onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
          decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Search people',
            filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none)))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7), child: Row(children: List.generate(3, (i) =>
          Expanded(child: GestureDetector(onTap: () => setState(() => section = i), child: Container(
            margin: const EdgeInsets.only(right: 6), padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(color: section == i ? blue : Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Text(sections[i], textAlign: TextAlign.center, style: TextStyle(color: section == i ? Colors.white : ink, fontWeight: FontWeight.w700)))))))),
        Expanded(child: section == 0 ? _contacts(uid) : section == 1 ? _groups(uid) : const _EmptyState(icon: Icons.explore_outlined, title: 'Discover people', sub: 'People suggestions will appear here.')),
      ]),
    );
  }
  Future<void> _createGroup(String uid) async {
    final users = await FirebaseFirestore.instance.collection('users').limit(150).get();
    if (!mounted) return;
    final nameController = TextEditingController();
    final selected = <String>{};
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Create group'),
          content: SizedBox(width: double.maxFinite, height: 380, child: Column(children: [
            TextField(controller: nameController, onChanged: (_) => refresh(() {}), decoration: const InputDecoration(labelText: 'Group name')),
            const SizedBox(height: 8),
            Expanded(child: ListView(children: users.docs.where((d) => d.id != uid).map((d) {
              final person = (d.data()['name'] ?? d.data()['email'] ?? 'User').toString();
              return CheckboxListTile(value: selected.contains(d.id), title: Text(person),
                onChanged: (value) => refresh(() {
                  if (value == true) { selected.add(d.id); } else { selected.remove(d.id); }
                }));
            }).toList())),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: nameController.text.trim().isEmpty || selected.isEmpty ? null : () => Navigator.pop(dialogContext, true), child: const Text('Create')),
          ],
        ),
      ),
    );
    if (ok != true || selected.isEmpty || nameController.text.trim().isEmpty) { nameController.dispose(); return; }
    try {
      final members = [uid, ...selected]..sort();
      final names = <String, String>{};
      for (final d in users.docs) {
        if (members.contains(d.id)) names[d.id] = (d.data()['name'] ?? d.data()['email'] ?? 'User').toString();
      }
      names[uid] = displayName(FirebaseAuth.instance.currentUser);
      final doc = FirebaseFirestore.instance.collection('chats').doc();
      final groupName = nameController.text.trim();
      await doc.set({'members': members, 'memberNames': names, 'isGroup': true, 'groupName': groupName,
        'lastMessage': 'Group created', 'updatedAt': FieldValue.serverTimestamp(), 'createdBy': uid});
      if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) =>
        ChatRoomPage(peerId: members.firstWhere((x) => x != uid), peerName: groupName, chatId: doc.id)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Group তৈরি হয়নি: $e')));
    } finally { nameController.dispose(); }
  }

  Widget _groups(String uid) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: FirebaseFirestore.instance.collection('chats').where('members', arrayContains: uid).snapshots(),
    builder: (context, s) {
      if (s.hasError) return const Center(child: Text('Groups load হয়নি।'));
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final groups = s.data!.docs.where((d) => d.data()['isGroup'] == true).where((d) =>
        query.isEmpty || (d.data()['groupName'] ?? '').toString().toLowerCase().contains(query)).toList();
      if (groups.isEmpty) return const _EmptyState(icon: Icons.groups_outlined, title: 'No groups yet', sub: 'উপরে group add আইকন চাপুন।');
      return ListView(children: groups.map((d) {
        final data = d.data();
        final groupName = (data['groupName'] ?? 'Group').toString();
        final members = List<String>.from(data['members'] ?? []);
        return ListTile(leading: const CircleAvatar(backgroundColor: Color(0xFFE5EEFF), child: Icon(Icons.groups, color: blue)),
          title: Text(groupName, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${members.length} members • ${data['lastMessage'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) =>
            ChatRoomPage(peerId: members.firstWhere((x) => x != uid), peerName: groupName, chatId: d.id))));
      }).toList());
    },
  );

  Widget _contacts(String uid) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
    stream: FirebaseFirestore.instance.collection('users').limit(150).snapshots(),
    builder: (context, s) {
      if (s.hasError) return const Center(child: Text('Contacts load হয়নি।'));
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      final users = s.data!.docs.where((d) {
        if (d.id == uid) return false;
        final m = d.data();
        return query.isEmpty || (m['name'] ?? '').toString().toLowerCase().contains(query) || (m['email'] ?? '').toString().toLowerCase().contains(query);
      }).toList();
      if (users.isEmpty) return const _EmptyState(icon: Icons.person_search, title: 'No contacts found', sub: 'Try another name or email.');
      return ListView.builder(itemCount: users.length, itemBuilder: (context, i) {
        final d = users[i]; final name = (d.data()['name'] ?? 'EXPOSE AIR user').toString();
        return ListTile(leading: UserAvatar(name: name, online: d.data()['isOnline'] == true), title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text((d.data()['email'] ?? '').toString()), trailing: const Icon(Icons.chat_bubble_outline, color: blue),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoomPage(peerId: d.id, peerName: name))));
      });
    },
  );
}

class AudioMessagePlayer extends StatefulWidget {
  final String url;
  final bool mine;
  const AudioMessagePlayer({super.key, required this.url, required this.mine});
  @override State<AudioMessagePlayer> createState() => _AudioMessagePlayerState();
}
class _AudioMessagePlayerState extends State<AudioMessagePlayer> {
  final player = AudioPlayer();
  bool playing = false;
  @override void dispose() { player.dispose(); super.dispose(); }
  Future<void> toggle() async {
    if (playing) { await player.pause(); setState(() => playing = false); }
    else {
      await player.play(UrlSource(widget.url));
      setState(() => playing = true);
      player.onPlayerComplete.first.then((_) { if (mounted) setState(() => playing = false); });
    }
  }
  @override Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    IconButton(onPressed: toggle, icon: Icon(playing ? Icons.pause_circle : Icons.play_circle,
      color: widget.mine ? Colors.white : blue, size: 30)),
    Text('Voice message', style: TextStyle(color: widget.mine ? Colors.white : ink, fontWeight: FontWeight.w600)),
  ]);
}

class ChatRoomPage extends StatefulWidget {
  final String peerId, peerName;
  final String? chatId;
  const ChatRoomPage({super.key, required this.peerId, required this.peerName, this.chatId});
  @override State<ChatRoomPage> createState() => _ChatRoomPageState();
}
class _ChatRoomPageState extends State<ChatRoomPage> {
  final input = TextEditingController();
  final recorder = AudioRecorder();
  bool sending = false, recording = false;
  String get uid => FirebaseAuth.instance.currentUser!.uid;
  String get cid => widget.chatId ?? chatId(uid, widget.peerId);
  @override void initState() { super.initState(); _markRead(); }
  Future<void> _markRead() async {
    try {
      final ref = FirebaseFirestore.instance.collection('chats').doc(cid);
      final snap = await ref.get();
      if (snap.exists) await ref.update({'unreadCount_$uid': 0});
    } catch (_) {}
  }
  @override void dispose() { input.dispose(); recorder.dispose(); super.dispose(); }

  Future<void> _sendPayload(Map<String, dynamic> payload, String preview) async {
    final db = FirebaseFirestore.instance;
    final chat = db.collection('chats').doc(cid);
    final existing = await chat.get();
    final members = List<String>.from(existing.data()?['members'] ?? [uid, widget.peerId]);
    final names = Map<String, dynamic>.from(existing.data()?['memberNames'] ?? {});
    names[uid] = displayName(FirebaseAuth.instance.currentUser);
    if (widget.chatId == null) names[widget.peerId] = widget.peerName;
    final update = <String, dynamic>{
      'members': members, 'memberNames': names,
      'lastMessage': preview, 'updatedAt': FieldValue.serverTimestamp(),
    };
    for (final member in members) {
      if (member != uid) update['unreadCount_$member'] = FieldValue.increment(1);
    }
    await chat.set(update, SetOptions(merge: true));
    await chat.collection('messages').add({
      'senderId': uid, 'createdAt': FieldValue.serverTimestamp(), ...payload,
    });
  }
  Future<void> send() async {
    final value = input.text.trim();
    if (value.isEmpty || sending) return;
    setState(() => sending = true); input.clear();
    try { await _sendPayload({'text': value, 'type': 'text'}, value); }
    catch (e) {
      input.text = value;
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('মেসেজ পাঠানো যায়নি: $e')));
    } finally { if (mounted) setState(() => sending = false); }
  }
  Future<void> _upload(File file, String fileName, String type) async {
    if (sending) return;
    setState(() => sending = true);
    try {
      final safeName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
      final ref = FirebaseStorage.instance.ref('chat_media/$cid/${DateTime.now().millisecondsSinceEpoch}_$safeName');
      final task = await ref.putFile(file);
      final url = await task.ref.getDownloadURL();
      final preview = type == 'image' ? '📷 Photo' : type == 'video' ? '🎬 Video' : type == 'audio' ? '🎤 Voice message' : '📎 $fileName';
      await _sendPayload({'type': type, 'mediaUrl': url, 'fileName': fileName, 'text': ''}, preview);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ফাইল পাঠানো যায়নি। Firebase Storage চালু আছে কি না দেখুন। $e')));
    } finally { if (mounted) setState(() => sending = false); }
  }
  Future<void> pickFile({bool imageOnly = false}) async {
    try {
      if (imageOnly) {
        final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82);
        if (x != null) await _upload(File(x.path), x.name, 'image');
      } else {
        final result = await FilePicker.platform.pickFiles(type: FileType.any);
        final x = result?.files.single;
        if (x?.path != null) await _upload(File(x!.path!), x.name, 'file');
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ফাইল নির্বাচন করা যায়নি: $e')));
    }
  }
  Future<void> pickVideo() async {
    try {
      final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
      if (x != null) await _upload(File(x.path), x.name, 'video');
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ভিডিও নির্বাচন করা যায়নি: $e')));
    }
  }
  Future<void> toggleRecording() async {
    try {
      if (!recording) {
        if (!await recorder.hasPermission()) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ভয়েস মেসেজের জন্য Microphone permission দিন।')));
          return;
        }
        final path = '${Directory.systemTemp.path}/expose_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await recorder.start(const RecordConfig(encoder: AudioEncoder.aacLc), path: path);
        if (mounted) setState(() => recording = true);
      } else {
        final path = await recorder.stop();
        if (mounted) setState(() => recording = false);
        if (path != null) await _upload(File(path), 'voice_message.m4a', 'audio');
      }
    } catch (e) {
      if (mounted) setState(() => recording = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Voice record করা যায়নি: $e')));
    }
  }

  Widget _messageContent(Map<String, dynamic> m, bool mine) {
    final type = (m['type'] ?? 'text').toString();
    if (type == 'image' && m['mediaUrl'] != null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(m['mediaUrl'], width: 220, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const Text('ছবি লোড হয়নি'))),
        if ((m['text'] ?? '').toString().isNotEmpty) Text(m['text'], style: TextStyle(color: mine ? Colors.white : ink)),
      ]);
    }
    if (type == 'audio' && m['mediaUrl'] != null) {
      return AudioMessagePlayer(url: m['mediaUrl'].toString(), mine: mine);
    }
    if ((type == 'file' || type == 'video') && m['mediaUrl'] != null) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(type == 'video' ? Icons.video_file : Icons.insert_drive_file, color: mine ? Colors.white : blue, size: 28),
        const SizedBox(width: 8),
        Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(type == 'video' ? 'Video' : (m['fileName'] ?? 'File').toString(), style: TextStyle(color: mine ? Colors.white : ink, fontWeight: FontWeight.w600)),
          TextButton(onPressed: () => launchUrl(Uri.parse(m['mediaUrl'].toString()), mode: LaunchMode.externalApplication),
            child: Text(type == 'video' ? 'Open video' : 'Open file', style: TextStyle(color: mine ? Colors.white70 : blue))),
        ])),
      ]);
    }
    return Text((m['text'] ?? '').toString(), style: TextStyle(color: mine ? Colors.white : ink, fontSize: 15));
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Row(children: [
      UserAvatar(name: widget.peerName, size: 38, online: true), const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.peerName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const Text('EXPOSE AIR', style: TextStyle(fontSize: 10, color: Colors.white70)),
      ])),
    ]), actions: [
      IconButton(onPressed: () => _startCall(context, widget.peerId, widget.peerName, false), icon: const Icon(Icons.call)),
      IconButton(onPressed: () => _startCall(context, widget.peerId, widget.peerName, true), icon: const Icon(Icons.videocam)),
    ]),
    body: Column(children: [
      Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('chats').doc(cid).collection('messages').orderBy('createdAt').snapshots(),
        builder: (context, s) {
          if (s.hasError) return const Center(child: Text('মেসেজ লোড হয়নি। Firestore Rules পরীক্ষা করুন।'));
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final docs = s.data!.docs;
          if (docs.isEmpty) return const _EmptyState(icon: Icons.waving_hand, title: 'Say hello!', sub: 'আপনার প্রথম মেসেজটি লিখুন।');
          return ListView(padding: const EdgeInsets.all(14), children: docs.map((d) {
            final m = d.data(); final mine = m['senderId'] == uid; final stamp = m['createdAt'] as Timestamp?;
            final time = stamp == null ? '' : TimeOfDay.fromDateTime(stamp.toDate()).format(context);
            return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft, child: Container(
              constraints: const BoxConstraints(maxWidth: 290), margin: const EdgeInsets.only(bottom: 9),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: mine ? blue : Colors.white, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                _messageContent(m, mine),
                const SizedBox(height: 3), Text(time, style: TextStyle(color: mine ? Colors.white70 : muted, fontSize: 10)),
              ]),
            ));
          }).toList());
        },
      )),
      SafeArea(top: false, child: Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(5, 7, 5, 7), child: Row(children: [
        PopupMenuButton<String>(onSelected: (v) {
          if (v == 'image') { pickFile(imageOnly: true); }
          else if (v == 'video') { pickVideo(); }
          else { pickFile(); }
        }, itemBuilder: (_) => const [
          PopupMenuItem(value: 'image', child: ListTile(dense: true, leading: Icon(Icons.image), title: Text('Photo'))),
          PopupMenuItem(value: 'video', child: ListTile(dense: true, leading: Icon(Icons.video_file), title: Text('Video'))),
          PopupMenuItem(value: 'file', child: ListTile(dense: true, leading: Icon(Icons.attach_file), title: Text('File'))),
        ], icon: const Icon(Icons.add_circle_outline, color: muted)),
        IconButton(onPressed: toggleRecording, icon: Icon(recording ? Icons.stop_circle : Icons.mic,
          color: recording ? Colors.red : muted)),
        Expanded(child: TextField(controller: input, minLines: 1, maxLines: 5, textInputAction: TextInputAction.send,
          onSubmitted: (_) => send(), decoration: InputDecoration(hintText: recording ? 'Recording voice…' : 'Message',
            filled: true, fillColor: page, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)))),
        IconButton(onPressed: sending ? null : send, icon: sending
          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.send_rounded, color: blue)),
      ]))),
    ]),
  );
}

class CallsPage extends StatefulWidget {
  const CallsPage({super.key});
  @override State<CallsPage> createState() => _CallsPageState();
}
class _CallsPageState extends State<CallsPage> {
  int filter = 0;
  @override Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(
      appBar: AppBar(title: const Text('Calls', style: TextStyle(fontWeight: FontWeight.w800))),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(16), child: Row(children: ['All', 'Missed', 'Outgoing'].asMap().entries.map((e) =>
          Expanded(child: GestureDetector(onTap: () => setState(() => filter = e.key), child: Container(
            margin: const EdgeInsets.only(right: 7), padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(color: filter == e.key ? blue : Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Text(e.value, textAlign: TextAlign.center, style: TextStyle(color: filter == e.key ? Colors.white : ink, fontWeight: FontWeight.w700)),
          )))).toList())),
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('calls').where('participants', arrayContains: uid).snapshots(),
          builder: (context, s) {
            if (s.hasError) return const Center(child: Text('Call history load হয়নি।'));
            if (!s.hasData) return const Center(child: CircularProgressIndicator());
            final docs = s.data!.docs.where((d) {
              final m = d.data();
              if (filter == 1) return ['missed', 'rejected', 'failed'].contains(m['status']);
              if (filter == 2) return m['callerId'] == uid;
              return true;
            }).toList()..sort((x, y) {
              final xt = x.data()['createdAt'] as Timestamp?;
              final yt = y.data()['createdAt'] as Timestamp?;
              return (yt?.millisecondsSinceEpoch ?? 0).compareTo(xt?.millisecondsSinceEpoch ?? 0);
            });
            if (docs.isEmpty) return const _EmptyState(icon: Icons.call_outlined, title: 'No calls yet', sub: 'আপনার কল হিস্ট্রি এখানে দেখা যাবে।');
            return ListView.builder(itemCount: docs.length, itemBuilder: (context, i) {
              final d = docs[i]; final m = d.data();
              final outgoing = m['callerId'] == uid;
              final name = (outgoing ? (m['calleeName'] ?? 'EXPOSE AIR user') : (m['callerName'] ?? 'EXPOSE AIR user')).toString();
              final video = m['type'] == 'video';
              final status = (m['status'] ?? 'unknown').toString();
              final time = (m['createdAt'] as Timestamp?)?.toDate();
              return ListTile(
                leading: CircleAvatar(backgroundColor: const Color(0xFFE5EEFF), child: Icon(video ? Icons.videocam : Icons.call, color: blue)),
                title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${outgoing ? 'Outgoing' : 'Incoming'} • $status${time == null ? '' : ' • ${TimeOfDay.fromDateTime(time).format(context)}'}'),
                trailing: Icon(outgoing ? Icons.call_made : Icons.call_received, color: status == 'missed' ? Colors.red : blue),
                onTap: () => _startCall(context, outgoing ? (m['calleeId'] ?? '').toString() : (m['callerId'] ?? '').toString(), name, video),
              );
            });
          },
        )),
      ]),
    );
  }
}

class MePage extends StatefulWidget {
  const MePage({super.key});
  @override State<MePage> createState() => _MePageState();
}
class _MePageState extends State<MePage> {
  Future<void> _editProfile(BuildContext context, User user) async {
    final controller = TextEditingController(text: displayName(user));
    final name = await showDialog<String>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Edit profile'),
      content: TextField(controller: controller, autofocus: true, maxLength: 40,
        decoration: const InputDecoration(labelText: 'Display name', hintText: 'Your name')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('Save')),
      ],
    ));
    controller.dispose();
    if (name == null || name.isEmpty || name == displayName(user)) return;
    try {
      await user.updateDisplayName(name);
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid, 'name': name, 'email': user.email ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await user.reload();
      if (mounted) setState(() {});
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated successfully.')));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Profile update failed: $e')));
    }
  }
  @override Widget build(BuildContext context) {
    final u = FirebaseAuth.instance.currentUser!;
    return Scaffold(appBar: AppBar(title: const Text('Me', style: TextStyle(fontWeight: FontWeight.w800))),
      body: ListView(padding: const EdgeInsets.all(18), children: [
        Card(color: Colors.white, elevation: 0, child: Padding(padding: const EdgeInsets.all(24), child: Column(children: [
          PrivateProfileAvatar(name: displayName(u), size: 86), const SizedBox(height: 12),
          Text(displayName(u), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: ink)),
          Text(u.email ?? '', style: const TextStyle(color: muted)),
          const SizedBox(height: 12),
          OutlinedButton.icon(onPressed: () => _editProfile(context, u),
            icon: const Icon(Icons.edit_outlined), label: const Text('Edit profile')),
        ]))),
        const SizedBox(height: 12),
        ListTile(leading: const Icon(Icons.photo_camera_outlined, color: blue), title: const Text('Profile photo & tones'),
          subtitle: const Text('আপনার ছবি, notification tone ও call ringtone'),
          trailing: const Icon(Icons.chevron_right, color: muted),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountMediaPage()))),
        ListTile(leading: const Icon(Icons.shield_outlined, color: blue), title: const Text('Privacy & Security'),
          trailing: const Icon(Icons.chevron_right, color: muted),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AppSettingsPage(initialTab: 1)))),
        ListTile(leading: const Icon(Icons.notifications_outlined, color: blue), title: const Text('Notifications'),
          trailing: const Icon(Icons.chevron_right, color: muted),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AppSettingsPage(initialTab: 0)))),
        ListTile(leading: const Icon(Icons.settings_outlined, color: blue), title: const Text('Settings'),
          trailing: const Icon(Icons.chevron_right, color: muted),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AppSettingsPage()))),
        ListTile(leading: const Icon(Icons.logout, color: blue), title: const Text('Sign out'),
          onTap: () => showDialog(context: context, builder: (d) => AlertDialog(
            title: const Text('Sign out?'), content: const Text('আপনি কি EXPOSE AIR থেকে বের হতে চান?'),
            actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
              FilledButton(onPressed: () { Navigator.pop(d); FirebaseAuth.instance.signOut(); }, child: const Text('Sign out'))],
          ))),
        const Center(child: Padding(padding: EdgeInsets.all(16), child: Text('EXPOSE AIR', style: TextStyle(color: muted, fontSize: 11, letterSpacing: 2)))),
      ]),
    );
  }
}

class AppSettingsPage extends StatefulWidget {
  final int initialTab;
  const AppSettingsPage({super.key, this.initialTab = 0});
  @override State<AppSettingsPage> createState() => _AppSettingsPageState();
}
class _AppSettingsPageState extends State<AppSettingsPage> {
  bool notifications = true, showOnline = true, readReceipts = true, loading = true;
  String get uid => FirebaseAuth.instance.currentUser!.uid;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final settings = Map<String, dynamic>.from(snap.data()?['settings'] ?? {});
      if (!mounted) return;
      setState(() {
        notifications = settings['notifications'] as bool? ?? true;
        showOnline = settings['showOnline'] as bool? ?? true;
        readReceipts = settings['readReceipts'] as bool? ?? true;
        loading = false;
      });
    } catch (_) { if (mounted) setState(() => loading = false); }
  }
  Future<void> _save(String key, bool value) async {
    setState(() {
      if (key == 'notifications') notifications = value;
      if (key == 'showOnline') showOnline = value;
      if (key == 'readReceipts') readReceipts = value;
    });
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'settings': {key: value}, 'updatedAt': FieldValue.serverTimestamp(),
        if (key == 'showOnline') 'isOnline': value,
      }, SetOptions(merge: true));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('সেটিংস সেভ হয়নি: $e')));
    }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings', style: TextStyle(fontWeight: FontWeight.w800))),
    body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(16), children: [
      const Text('GENERAL', style: TextStyle(color: muted, fontWeight: FontWeight.w800, letterSpacing: 1)),
      SwitchListTile(contentPadding: EdgeInsets.zero, secondary: const Icon(Icons.notifications_active_outlined, color: blue),
        title: const Text('Notifications'), subtitle: const Text('Notification preference for this account'),
        value: notifications, onChanged: (v) => _save('notifications', v)),
      const Divider(),
      const SizedBox(height: 12),
      const Text('PRIVACY & SECURITY', style: TextStyle(color: muted, fontWeight: FontWeight.w800, letterSpacing: 1)),
      SwitchListTile(contentPadding: EdgeInsets.zero, secondary: const Icon(Icons.circle_outlined, color: blue),
        title: const Text('Show online status'), subtitle: const Text('Allow contacts to see when you are active'),
        value: showOnline, onChanged: (v) => _save('showOnline', v)),
      SwitchListTile(contentPadding: EdgeInsets.zero, secondary: const Icon(Icons.done_all, color: blue),
        title: const Text('Read receipts'), subtitle: const Text('Share message read status'),
        value: readReceipts, onChanged: (v) => _save('readReceipts', v)),
      const SizedBox(height: 18),
      const Text('Changes are saved to your EXPOSE AIR account.', style: TextStyle(color: muted, fontSize: 12)),
    ]),
  );
}

class CallPage extends StatefulWidget {
  final String callId, peerName;
  final bool isCaller, video;
  const CallPage({super.key, required this.callId, required this.peerName, required this.isCaller, required this.video});
  @override State<CallPage> createState() => _CallPageState();
}
class _CallPageState extends State<CallPage> {
  final localRenderer = RTCVideoRenderer();
  final remoteRenderer = RTCVideoRenderer();
  RTCPeerConnection? peer;
  MediaStream? localStream;
  StreamSubscription? callSubscription;
  StreamSubscription? candidateSubscription;
  bool loading = true, muted = false, cameraOff = false, ending = false;
  String status = 'Connecting…';
  bool remoteDescriptionSet = false;
  DocumentReference<Map<String, dynamic>> get callRef => FirebaseFirestore.instance.collection('calls').doc(widget.callId);

  @override void initState() { super.initState(); _connect(); }

  Future<void> _connect() async {
    try {
      await localRenderer.initialize();
      await remoteRenderer.initialize();
      final config = {
        'iceServers': [
          {'urls': 'stun:stun.l.google.com:19302'},
          {'urls': 'stun:stun1.l.google.com:19302'},
        ],
      };
      peer = await createPeerConnection(config);
      peer!.onIceCandidate = (candidate) {
        if (candidate.candidate == null || widget.callId.isEmpty) return;
        final side = widget.isCaller ? 'callerCandidates' : 'calleeCandidates';
        callRef.collection(side).add({
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        });
      };
      peer!.onTrack = (event) {
        if (event.streams.isNotEmpty) {
          remoteRenderer.srcObject = event.streams.first;
          if (mounted) setState(() => status = 'Connected');
        }
      };
      peer!.onIceConnectionState = (state) {
        if (!mounted) return;
        if (state == RTCIceConnectionState.RTCIceConnectionStateConnected) setState(() => status = 'Connected');
        if (state == RTCIceConnectionState.RTCIceConnectionStateFailed) setState(() => status = 'Connection failed');
      };
      localStream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': widget.video ? {'facingMode': 'user', 'width': 640, 'height': 480} : false,
      });
      localRenderer.srcObject = localStream;
      for (final track in localStream!.getTracks()) { await peer!.addTrack(track, localStream!); }

      if (widget.isCaller) {
        final offer = await peer!.createOffer({'offerToReceiveAudio': 1, 'offerToReceiveVideo': widget.video ? 1 : 0});
        await peer!.setLocalDescription(offer);
        await callRef.update({'offer': {'sdp': offer.sdp, 'type': offer.type}, 'status': 'ringing'});
        callSubscription = callRef.snapshots().listen((snapshot) async {
          final data = snapshot.data();
          if (data == null || ending) return;
          final answer = data['answer'];
          if (answer is Map && !remoteDescriptionSet) {
            await peer!.setRemoteDescription(RTCSessionDescription(answer['sdp'], answer['type']));
            remoteDescriptionSet = true;
            _watchCandidates('calleeCandidates');
            if (mounted) setState(() => status = 'Connecting…');
          }
          if (data['status'] == 'rejected' || data['status'] == 'ended') {
            if (mounted && !ending) setState(() => status = 'Call ended');
          }
        });
      } else {
        final snapshot = await callRef.get();
        final offer = snapshot.data()?['offer'];
        if (offer is! Map) throw Exception('Call offer not found.');
        await peer!.setRemoteDescription(RTCSessionDescription(offer['sdp'], offer['type']));
        remoteDescriptionSet = true;
        _watchCandidates('callerCandidates');
        final answer = await peer!.createAnswer({'offerToReceiveAudio': 1, 'offerToReceiveVideo': widget.video ? 1 : 0});
        await peer!.setLocalDescription(answer);
        await callRef.update({'answer': {'sdp': answer.sdp, 'type': answer.type}, 'status': 'connected'});
        callSubscription = callRef.snapshots().listen((snapshot) {
          final data = snapshot.data();
          if (data != null && (data['status'] == 'ended' || data['status'] == 'rejected') && mounted && !ending) {
            setState(() => status = 'Call ended');
          }
        });
      }
      if (mounted) setState(() { loading = false; status = remoteDescriptionSet ? 'Connected' : 'Ringing…'; });
    } catch (e) {
      if (mounted) setState(() { loading = false; status = 'Could not connect'; });
      if (widget.callId.isNotEmpty) {
        try { await callRef.update({'status': 'failed', 'error': e.toString()}); } catch (_) {}
      }
    }
  }

  void _watchCandidates(String collection) {
    candidateSubscription = callRef.collection(collection).snapshots().listen((snapshot) async {
      for (final change in snapshot.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final data = change.doc.data();
        if (data == null || peer == null) continue;
        try {
          await peer!.addCandidate(RTCIceCandidate(data['candidate'], data['sdpMid'], data['sdpMLineIndex']));
        } catch (_) {}
      }
    });
  }

  Future<void> _toggleMute() async {
    muted = !muted;
    for (final track in localStream?.getAudioTracks() ?? <MediaStreamTrack>[]) { track.enabled = !muted; }
    if (mounted) setState(() {});
  }
  Future<void> _toggleCamera() async {
    cameraOff = !cameraOff;
    for (final track in localStream?.getVideoTracks() ?? <MediaStreamTrack>[]) { track.enabled = !cameraOff; }
    if (mounted) setState(() {});
  }
  Future<void> _hangUp() async {
    if (ending) return;
    ending = true;
    if (widget.callId.isNotEmpty) {
      try { await callRef.update({'status': 'ended', 'endedAt': FieldValue.serverTimestamp()}); } catch (_) {}
    }
    if (mounted) Navigator.pop(context);
  }
  Future<void> _disposeRtc() async {
    await callSubscription?.cancel();
    await candidateSubscription?.cancel();
    for (final track in localStream?.getTracks() ?? <MediaStreamTrack>[]) { await track.stop(); }
    await localStream?.dispose();
    await peer?.close();
    await peer?.dispose();
    await localRenderer.dispose();
    await remoteRenderer.dispose();
  }
  @override void dispose() { _disposeRtc(); super.dispose(); }

  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF071A3A),
    body: SafeArea(child: Stack(children: [
      Positioned.fill(child: widget.video && remoteRenderer.srcObject != null
        ? RTCVideoView(remoteRenderer, objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover)
        : Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            UserAvatar(name: widget.peerName, size: 112),
            const SizedBox(height: 20),
            Text(widget.peerName, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
            Text(widget.video ? 'Video call' : 'Audio call', style: const TextStyle(color: Colors.white70)),
          ]))),
      if (widget.video && localRenderer.srcObject != null)
        Positioned(top: 18, right: 16, width: 112, height: 160,
          child: ClipRRect(borderRadius: BorderRadius.circular(14), child: RTCVideoView(localRenderer, mirror: true))),
      Positioned(top: 18, left: 18, child: Text(loading ? 'Starting call…' : status,
        style: const TextStyle(color: Colors.white70, fontSize: 13))),
      Positioned(bottom: 42, left: 0, right: 0, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        IconButton(onPressed: _toggleMute, iconSize: 28,
          icon: Icon(muted ? Icons.mic_off : Icons.mic, color: Colors.white),
          style: IconButton.styleFrom(backgroundColor: Colors.white24)),
        if (widget.video) const SizedBox(width: 18),
        if (widget.video) IconButton(onPressed: _toggleCamera, iconSize: 28,
          icon: Icon(cameraOff ? Icons.videocam_off : Icons.videocam, color: Colors.white),
          style: IconButton.styleFrom(backgroundColor: Colors.white24)),
        const SizedBox(width: 24),
        IconButton(onPressed: _hangUp, iconSize: 32,
          icon: const Icon(Icons.call_end, color: Colors.white),
          style: IconButton.styleFrom(backgroundColor: Colors.red, padding: const EdgeInsets.all(16))),
      ])),
    ])),
  );
}

class _EmptyState extends StatelessWidget {
  final IconData icon; final String title, sub;
  const _EmptyState({required this.icon, required this.title, required this.sub});
  @override Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(
    mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 52, color: blue.withOpacity(.65)), const SizedBox(height: 14),
      Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink)),
      const SizedBox(height: 7), Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: muted)),
    ],
  )));
}
