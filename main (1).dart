import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

const blue = Color(0xFF0866FF);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase Console > Project settings থেকে নিজের মান বসান
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'YOUR_API_KEY',
      appId: 'YOUR_APP_ID',
      messagingSenderId: 'YOUR_PROJECT_NUMBER',
      projectId: 'YOUR_PROJECT_ID',
    ),
  );
  runApp(MaterialApp(
    title: 'EXPOSE AIR',
    theme: ThemeData(
      colorSchemeSeed: blue,
      appBarTheme: const AppBarTheme(
          backgroundColor: blue, foregroundColor: Colors.white),
    ),
    home: StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, s) => s.data == null ? const Login() : const Home(),
    ),
  ));
}

final users = FirebaseFirestore.instance.collection('users');

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final email = TextEditingController(), pass = TextEditingController();

  Future<void> go(bool isNew) async {
    try {
      final auth = FirebaseAuth.instance;
      final e = email.text.trim();
      if (isNew) {
        final c = await auth.createUserWithEmailAndPassword(
            email: e, password: pass.text);
        await users.doc(c.user!.uid).set({'name': e.split('@').first});
      } else {
        await auth.signInWithEmailAndPassword(email: e, password: pass.text);
      }
    } on FirebaseException catch (x) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(x.message ?? x.code)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('EXPOSE AIR')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          TextField(
              controller: email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email')),
          TextField(
              controller: pass,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Password')),
          const SizedBox(height: 24),
          FilledButton(onPressed: () => go(false), child: const Text('Log in')),
          TextButton(
              onPressed: () => go(true), child: const Text('Create account')),
        ]),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;

  Future<void> rename(String uid, String old) async {
    final c = TextEditingController(text: old);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(controller: c),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, c.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      await users.doc(uid).set({'name': name});
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser!;
    return Scaffold(
      appBar: AppBar(title: const Text('EXPOSE AIR')),
      body: StreamBuilder(
        stream: users.snapshots(),
        builder: (context, s) {
          if (s.hasError) return Center(child: Text('${s.error}'));
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = s.data!.docs;
          if (tab == 0) {
            return ListView(children: [
              for (final d in docs)
                if (d.id != me.uid)
                  ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(d.data()['name'] ?? ''),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) =>
                                Chat(d.id, d.data()['name'] ?? ''))),
                  ),
            ]);
          }
          final mine = docs.where((d) => d.id == me.uid);
          final name =
              mine.isEmpty ? '' : (mine.first.data()['name'] ?? '') as String;
          return ListView(padding: const EdgeInsets.all(24), children: [
            const CircleAvatar(radius: 50, child: Icon(Icons.person, size: 50)),
            ListTile(
              title: Text(name),
              subtitle: Text(me.email ?? ''),
              trailing: const Icon(Icons.edit),
              onTap: () => rename(me.uid, name),
            ),
            OutlinedButton(
                onPressed: () => FirebaseAuth.instance.signOut(),
                child: const Text('Log out')),
          ]);
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.people), label: 'Contacts'),
          NavigationDestination(icon: Icon(Icons.person), label: 'Me'),
        ],
      ),
    );
  }
}

class Chat extends StatefulWidget {
  const Chat(this.other, this.name, {super.key});
  final String other, name;
  @override
  State<Chat> createState() => _ChatState();
}

class _ChatState extends State<Chat> {
  final text = TextEditingController();
  final me = FirebaseAuth.instance.currentUser!.uid;
  late final messages = FirebaseFirestore.instance
      .collection('chats')
      .doc(([me, widget.other]..sort()).join('_'))
      .collection('messages');
  late final stream = messages.orderBy('time', descending: true).snapshots();

  void send() {
    final t = text.text.trim();
    if (t.isEmpty) return;
    text.clear();
    messages.add({'from': me, 'text': t, 'time': Timestamp.now()});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFEAF2FC),
        appBar: AppBar(title: Text(widget.name)),
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: StreamBuilder(
                stream: stream,
                builder: (context, s) {
                  if (s.hasError) return Center(child: Text('${s.error}'));
                  final docs = s.data?.docs ?? [];
                  return ListView(reverse: true, children: [
                    for (final d in docs)
                      Align(
                        alignment: d['from'] == me
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.all(6),
                          padding: const EdgeInsets.all(12),
                          constraints: const BoxConstraints(maxWidth: 280),
                          decoration: BoxDecoration(
                            color: d['from'] == me
                                ? const Color(0xFFBFDDFF)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Text(d['text']),
                        ),
                      ),
                  ]);
                },
              ),
            ),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: text,
                    decoration:
                        const InputDecoration(hintText: 'Type a message...'),
                    onSubmitted: (_) => send(),
                  ),
                ),
                IconButton(
                    onPressed: send,
                    icon: const Icon(Icons.send, color: blue)),
              ]),
            ),
          ]),
        ),
      );
}
