import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'auth_screen.dart';

const airBlue = Color(0xFF0A66FF);
const ink = Color(0xFF172033);
const muted = Color(0xFF8993A5);
const page = Color(0xFFF6F8FC);
const green = Color(0xFF20C879);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const ExposeAirApp());
}

class ExposeAirApp extends StatelessWidget {
  const ExposeAirApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EXPOSE AIR',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: page,
        colorScheme: ColorScheme.fromSeed(seedColor: airBlue, primary: airBlue),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: airBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.authStateChanges(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Scaffold(body: Center(child: CircularProgressIndicator(color: airBlue)));
      }
      return snapshot.data == null ? const AuthScreen() : const MainShell();
    },
  );
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int tab = 0;
  final pages = const [ChatsPage(), ContactsPage(), CallsPage(), MePage()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: tab, children: pages),
      bottomNavigationBar: NavigationBar(
        height: 68,
        backgroundColor: Colors.white,
        indicatorColor: airBlue.withOpacity(.10),
        selectedIndex: tab,
        onDestinationSelected: (value) => setState(() => tab = value),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline_rounded), selectedIcon: Icon(Icons.chat_bubble_rounded), label: 'Chats'),
          NavigationDestination(icon: Icon(Icons.people_outline_rounded), selectedIcon: Icon(Icons.people_rounded), label: 'Contacts'),
          NavigationDestination(icon: Icon(Icons.call_outlined), selectedIcon: Icon(Icons.call_rounded), label: 'Calls'),
          NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: Icon(Icons.person_rounded), label: 'Me'),
        ],
      ),
    );
  }
}

class AirHeader extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget> actions;
  final Widget? leading;
  const AirHeader({super.key, required this.title, this.actions = const [], this.leading});

  @override
  Size get preferredSize => const Size.fromHeight(58);

  @override
  Widget build(BuildContext context) => AppBar(
        title: Row(children: [
          if (leading != null) leading!,
          const SizedBox(width: 4),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: .2)),
        ]),
        actions: actions,
      );
}

class Avatar extends StatelessWidget {
  final String name;
  final double size;
  final bool online;
  final Color? color;
  const Avatar({super.key, required this.name, this.size = 48, this.online = false, this.color});

  @override
  Widget build(BuildContext context) {
    final colors = [const Color(0xFFE4EEFF), const Color(0xFFFFE9E3), const Color(0xFFE7F8EF), const Color(0xFFF1E9FF), const Color(0xFFFFF1D9)];
    final index = name.codeUnits.fold<int>(0, (a, b) => a + b) % colors.length;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(children: [
        CircleAvatar(
          radius: size / 2,
          backgroundColor: color ?? colors[index],
          child: Text(name.isEmpty ? '?' : name[0].toUpperCase(),
              style: TextStyle(color: airBlue, fontWeight: FontWeight.w800, fontSize: size * .38)),
        ),
        if (online)
          Positioned(right: 0, bottom: 0, child: Container(
            width: size * .25, height: size * .25,
            decoration: BoxDecoration(color: green, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
          )),
      ]),
    );
  }
}

class ChatsPage extends StatelessWidget {
  const ChatsPage({super.key});
  static const people = [
    ['Sadia Rahman', 'Are you coming today?', '10:42', '2'],
    ['Rafi Ahmed', 'Voice message', '09:18', ''],
    ['EXPOSE AIR Team', 'Nabil: Great work!', 'Yesterday', '5'],
    ['Mim Akter', 'Photo', 'Yesterday', ''],
    ['Tanvir Hasan', 'Okay, thank you', 'Mon', ''],
    ['Family Group', 'Ma: Take care everyone', 'Sun', '3'],
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AirHeader(title: 'EXPOSE AIR', actions: [
      IconButton(onPressed: () => _notice(context, 'Search coming in Stage 2'), icon: const Icon(Icons.search_rounded)),
      IconButton(onPressed: () => _notice(context, 'New chat will be enabled after login'), icon: const Icon(Icons.add_comment_outlined)),
    ]),
    body: ListView(padding: const EdgeInsets.only(bottom: 16), children: [
      Padding(padding: const EdgeInsets.fromLTRB(18, 18, 18, 10), child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [const Text('Stories', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink)),
          Text('My story  +', style: TextStyle(color: airBlue, fontWeight: FontWeight.w700))],
      )),
      SizedBox(height: 104, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 14), children: [
        _story(context, 'Your story', false, mine: true),
        _story(context, 'Sadia', true), _story(context, 'Rafi', true), _story(context, 'Mim', false),
        _story(context, 'Nabil', true), _story(context, 'Tanvir', false),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(18, 16, 18, 10), child: Row(children: [
        const Text('Messages', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink)),
        const Spacer(), Text('6 chats', style: TextStyle(color: muted, fontSize: 12)),
      ])),
      ...people.map((p) => _chatTile(context, p)),
    ]),
  );

  Widget _story(BuildContext context, String name, bool viewed, {bool mine = false}) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 7),
    child: SizedBox(width: 66, child: Column(children: [
      Container(padding: const EdgeInsets.all(3), decoration: BoxDecoration(
        shape: BoxShape.circle, border: Border.all(color: mine ? const Color(0xFFDCE4F0) : (viewed ? airBlue : const Color(0xFFFFA33B)), width: 2))),
      Transform.translate(offset: const Offset(0, -57), child: Avatar(name: name, size: 56)),
      Transform.translate(offset: const Offset(0, -51), child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11, color: ink, fontWeight: FontWeight.w600))),
    ])),
  );

  Widget _chatTile(BuildContext context, List<String> p) => InkWell(
    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoomPage(name: p[0]))),
    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), child: Row(children: [
      Avatar(name: p[0], size: 52, online: p[0] == 'Sadia Rahman' || p[0] == 'Rafi Ahmed'),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(p[0], style: const TextStyle(fontWeight: FontWeight.w700, color: ink, fontSize: 15)),
        const SizedBox(height: 5),
        Text(p[1], maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: muted, fontSize: 13)),
      ])),
      const SizedBox(width: 8),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(p[2], style: const TextStyle(color: muted, fontSize: 11)),
        const SizedBox(height: 7),
        if (p[3].isNotEmpty) Container(padding: const EdgeInsets.all(5), decoration: const BoxDecoration(color: airBlue, shape: BoxShape.circle),
          child: Text(p[3], style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))),
      ]),
    ])),
  );
}

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});
  @override
  State<ContactsPage> createState() => _ContactsPageState();
}
class _ContactsPageState extends State<ContactsPage> {
  int selected = 0;
  final tabs = ['Contacts', 'Groups', 'Discover'];
  final contacts = ['Ayesha Khan', 'Fahim Islam', 'Mim Akter', 'Nabil Hossain', 'Rafi Ahmed', 'Sadia Rahman', 'Tanvir Hasan'];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AirHeader(title: 'Contacts', actions: [IconButton(onPressed: () => _notice(context, 'Search coming in Stage 2'), icon: const Icon(Icons.search))]),
    body: Column(children: [
      Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 10), child: Row(children: List.generate(tabs.length, (i) =>
        Expanded(child: GestureDetector(onTap: () => setState(() => selected = i), child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(color: selected == i ? airBlue : Colors.white, borderRadius: BorderRadius.circular(12)),
          child: Text(tabs[i], textAlign: TextAlign.center, style: TextStyle(color: selected == i ? Colors.white : muted, fontWeight: FontWeight.w700)))))))),
      Expanded(child: selected == 0 ? _contactList() : selected == 1 ? _groups() : _discover()),
    ]),
  );
  Widget _contactList() => Row(children: [
    Expanded(child: ListView(children: [
      _actionTile(Icons.person_add_alt_1_rounded, 'Add friends', 'Find people by username'),
      _actionTile(Icons.share_outlined, 'Invite friends', 'Invite your friends to EXPOSE AIR'),
      const Padding(padding: EdgeInsets.fromLTRB(18, 16, 18, 8), child: Text('All contacts', style: TextStyle(fontWeight: FontWeight.w800, color: ink))),
      ...contacts.map((n) => ListTile(leading: Avatar(name: n, size: 44, online: n == 'Rafi Ahmed' || n == 'Sadia Rahman'),
        title: Text(n, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: const Text('Available', style: TextStyle(color: muted, fontSize: 12)),
        trailing: IconButton(onPressed: () => _notice(context, 'Chat will be available after login'), icon: const Icon(Icons.chat_bubble_outline, color: airBlue)))),
    ])),
    Container(width: 24, alignment: Alignment.center, child: const Text('A\nB\nC\nD\nE\nF\nG\nH\nI\nJ\nK\nL\nM\nN\nO\nP\nQ\nR\nS\nT\nU\nV\nW\nX\nY\nZ',
      textAlign: TextAlign.center, style: TextStyle(color: airBlue, fontSize: 10, height: 1.35, fontWeight: FontWeight.w700))),
  ]);
  Widget _groups() => ListView(children: [
    _actionTile(Icons.group_add_rounded, 'Create a group', 'Start a group conversation'),
    _actionTile(Icons.groups_rounded, 'My groups', 'Your group chats will appear here'),
  ]);
  Widget _discover() => ListView(children: [
    _actionTile(Icons.public_rounded, 'Discover people', 'Find new people on EXPOSE AIR'),
    _actionTile(Icons.qr_code_2_rounded, 'Scan QR code', 'Add friends by scanning their code'),
  ]);
  Widget _actionTile(IconData icon, String title, String sub) => ListTile(
    leading: Container(width: 44, height: 44, decoration: BoxDecoration(color: airBlue.withOpacity(.09), borderRadius: BorderRadius.circular(14)),
      child: Icon(icon, color: airBlue)), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: ink)),
    subtitle: Text(sub, style: const TextStyle(color: muted, fontSize: 12)), onTap: () => _notice(context, 'This feature will be connected in a later stage'));
}

class CallsPage extends StatefulWidget {
  const CallsPage({super.key});
  @override
  State<CallsPage> createState() => _CallsPageState();
}
class _CallsPageState extends State<CallsPage> {
  int filter = 0;
  final labels = ['All', 'Missed', 'Outgoing'];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AirHeader(title: 'Calls', actions: [IconButton(onPressed: () => _notice(context, 'Call search coming later'), icon: const Icon(Icons.search))]),
    body: Column(children: [
      Padding(padding: const EdgeInsets.all(16), child: Row(children: List.generate(labels.length, (i) => Expanded(child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4), child: ChoiceChip(label: Center(child: Text(labels[i])),
          selected: filter == i, onSelected: (_) => setState(() => filter = i), selectedColor: airBlue.withOpacity(.12),
          labelStyle: TextStyle(color: filter == i ? airBlue : muted, fontWeight: FontWeight.w700), side: BorderSide.none)))))),
      Expanded(child: ListView(children: [
        _call('Sadia Rahman', 'Today, 10:30 AM', Icons.call_received_rounded, green),
        _call('Rafi Ahmed', 'Yesterday, 8:14 PM', Icons.call_made_rounded, airBlue),
        _call('Mim Akter', 'Yesterday, 6:02 PM', Icons.call_missed_rounded, Colors.redAccent),
        _call('EXPOSE AIR Team', 'Monday, 9:20 PM', Icons.video_call_outlined, airBlue),
      ])),
    ]),
  );
  Widget _call(String name, String time, IconData icon, Color color) => ListTile(
    leading: Avatar(name: name, size: 48), title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700, color: ink)),
    subtitle: Row(children: [Icon(icon, size: 14, color: color), const SizedBox(width: 5), Text(time, style: const TextStyle(color: muted, fontSize: 12))]),
    trailing: IconButton(onPressed: () => _notice(context, 'Real calls are added in Stage 5'), icon: const Icon(Icons.call, color: airBlue)),
  );
}

class MePage extends StatelessWidget {
  const MePage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const AirHeader(title: 'Me'),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        child: Column(children: [
          const Avatar(name: 'EXPOSE AIR', size: 82),
          const SizedBox(height: 12),
          const Text('EXPOSE AIR User', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: ink)),
          const SizedBox(height: 4),
          const Text('Set up your profile', style: TextStyle(color: muted)),
          const SizedBox(height: 14),
          OutlinedButton.icon(onPressed: () => _notice(context, 'Profile editing comes in Stage 2'), icon: const Icon(Icons.edit_outlined), label: const Text('Edit profile')),
        ])),
      const SizedBox(height: 16),
      _setting(context, Icons.login_rounded, 'Sign in / Create account', 'Login with email or Google'),
      _setting(context, Icons.qr_code_2_rounded, 'My QR code', 'Let friends add you'),
      _setting(context, Icons.notifications_none_rounded, 'Notifications', 'Message and call alerts'),
      _setting(context, Icons.lock_outline_rounded, 'Privacy & Security', 'Control your privacy'),
      _setting(context, Icons.storage_rounded, 'Storage & Data', 'Manage files and data'),
      _setting(context, Icons.help_outline_rounded, 'Help & Feedback', 'Get support'),
      _setting(context, Icons.settings_outlined, 'Settings', 'App preferences'),
      _setting(context, Icons.logout_rounded, 'Sign out', 'Sign out from this device'),
      const SizedBox(height: 12),
      const Center(child: Text('EXPOSE AIR  •  Design Preview', style: TextStyle(color: muted, fontSize: 11))),
    ]),
  );
  Widget _setting(BuildContext context, IconData icon, String title, String sub) => Card(
    color: Colors.white, elevation: 0, margin: const EdgeInsets.only(bottom: 8),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    child: ListTile(leading: Icon(icon, color: airBlue), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, color: ink)),
      subtitle: Text(sub, style: const TextStyle(color: muted, fontSize: 12)), trailing: const Icon(Icons.chevron_right, color: muted),
      onTap: () {
        if (title == 'Sign out') {
          FirebaseAuth.instance.signOut();
        } else if (title == 'Sign in / Create account') {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const AuthScreen()));
        } else {
          _notice(context, '$title will be enabled in a later stage');
        }
      }),
  );
}

class ChatRoomPage extends StatefulWidget {
  final String name;
  const ChatRoomPage({super.key, required this.name});
  @override
  State<ChatRoomPage> createState() => _ChatRoomPageState();
}
class _ChatRoomPageState extends State<ChatRoomPage> {
  final controller = TextEditingController();
  final messages = <String>['Hi! Welcome to EXPOSE AIR.', 'This is a design preview.'];
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(titleSpacing: 0, title: Row(children: [
      Avatar(name: widget.name, size: 38, online: true), const SizedBox(width: 10),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(widget.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const Text('online', style: TextStyle(fontSize: 11, color: Color(0xFFD9E8FF))),
      ]),
    ]), actions: [
      IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CallPreviewPage(name: widget.name, video: false))), icon: const Icon(Icons.call_outlined)),
      IconButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CallPreviewPage(name: widget.name, video: true))), icon: const Icon(Icons.videocam_outlined)),
    ]),
    body: Column(children: [
      Expanded(child: ListView(padding: const EdgeInsets.all(16), children: [
        const Center(child: Text('TODAY', style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w700))),
        const SizedBox(height: 18),
        ...messages.asMap().entries.map((e) => Align(alignment: e.key.isEven ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            constraints: const BoxConstraints(maxWidth: 280),
            decoration: BoxDecoration(color: e.key.isEven ? Colors.white : airBlue, borderRadius: BorderRadius.circular(16)),
            child: Text(e.value, style: TextStyle(color: e.key.isEven ? ink : Colors.white))))),
      ])),
      Container(color: Colors.white, padding: const EdgeInsets.fromLTRB(10, 8, 10, 8), child: Row(children: [
        IconButton(onPressed: () => _notice(context, 'Emoji picker in Stage 3'), icon: const Icon(Icons.emoji_emotions_outlined, color: muted)),
        Expanded(child: TextField(controller: controller, decoration: InputDecoration(hintText: 'Message', filled: true, fillColor: page,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10), border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none)))),
        IconButton(onPressed: () => _notice(context, 'Voice messages in Stage 3'), icon: const Icon(Icons.mic_none_rounded, color: airBlue)),
        IconButton(onPressed: () { if (controller.text.trim().isNotEmpty) setState(() { messages.add(controller.text.trim()); controller.clear(); }); },
          icon: const Icon(Icons.send_rounded, color: airBlue)),
      ])),
    ]),
  );
}

class CallPreviewPage extends StatelessWidget {
  final String name;
  final bool video;
  const CallPreviewPage({super.key, required this.name, required this.video});
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF071A3A),
    body: SafeArea(child: Column(children: [
      const Spacer(),
      Avatar(name: name, size: 112),
      const SizedBox(height: 22),
      Text(name, style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Text(video ? 'Video call preview' : 'Audio call preview', style: const TextStyle(color: Color(0xFFB9C9E4))),
      const SizedBox(height: 8),
      const Text('Calling feature will be connected in Stage 5', style: TextStyle(color: Color(0xFF8FA5C8), fontSize: 12)),
      const Spacer(),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _callButton(Icons.mic_off_rounded, 'Mute', Colors.white24, () => _notice(context, 'Call controls in Stage 5')),
        _callButton(Icons.volume_up_rounded, 'Speaker', Colors.white24, () => _notice(context, 'Call controls in Stage 5')),
        _callButton(Icons.call_end_rounded, 'End', Colors.red, () => Navigator.pop(context)),
      ]),
      const SizedBox(height: 52),
    ])),
  );
  Widget _callButton(IconData icon, String label, Color color, VoidCallback onTap) => Column(children: [
    InkWell(onTap: onTap, borderRadius: BorderRadius.circular(40), child: CircleAvatar(radius: 29, backgroundColor: color, child: Icon(icon, color: Colors.white))),
    const SizedBox(height: 8), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
  ]);
}

void _notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}
