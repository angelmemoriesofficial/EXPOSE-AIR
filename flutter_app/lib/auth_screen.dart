import 'package:flutter/material.dart';

const _blue = Color(0xFF0A66FF);
const _ink = Color(0xFF172033);
const _muted = Color(0xFF8993A5);

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool signup = false;
  bool obscure = true;
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    super.dispose();
  }

  void message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF6F8FC),
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 20),
        Container(width: 78, height: 78, alignment: Alignment.center,
          decoration: BoxDecoration(color: _blue, borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: _blue.withOpacity(.22), blurRadius: 24, offset: const Offset(0, 10))]),
          child: const Text('EA', style: TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900))),
        const SizedBox(height: 22),
        const Text('EXPOSE AIR', textAlign: TextAlign.center,
          style: TextStyle(color: _ink, fontSize: 27, fontWeight: FontWeight.w900, letterSpacing: .4)),
        const SizedBox(height: 6),
        const Text('Your conversations. Your space.', textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 14)),
        const SizedBox(height: 30),
        Container(padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(.04), blurRadius: 24, offset: const Offset(0, 8))]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(signup ? 'Create account' : 'Welcome back',
              style: const TextStyle(color: _ink, fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(signup ? 'Join EXPOSE AIR today' : 'Sign in to continue',
              style: const TextStyle(color: _muted, fontSize: 13)),
            const SizedBox(height: 20),
            if (signup) ...[
              _field(name, 'Full name', Icons.person_outline),
              const SizedBox(height: 12),
            ],
            _field(email, 'Email address', Icons.email_outlined, type: TextInputType.emailAddress),
            const SizedBox(height: 12),
            TextField(controller: password, obscureText: obscure,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.lock_outline, color: _muted),
                hintText: 'Password', filled: true, fillColor: const Color(0xFFF6F8FC),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                suffixIcon: IconButton(onPressed: () => setState(() => obscure = !obscure),
                  icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined)),
              )),
            if (!signup) Align(alignment: Alignment.centerRight,
              child: TextButton(onPressed: () => message('Password reset will work after Firebase is connected.'),
                child: const Text('Forgot password?'))),
            const SizedBox(height: 10),
            FilledButton(onPressed: () => message('Firebase connection is pending. Account sign-in is not active yet.'),
              style: FilledButton.styleFrom(backgroundColor: _blue, padding: const EdgeInsets.symmetric(vertical: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              child: Text(signup ? 'Create account' : 'Sign in', style: const TextStyle(fontWeight: FontWeight.w800))),
            const SizedBox(height: 14),
            Row(children: const [Expanded(child: Divider()), Padding(padding: EdgeInsets.symmetric(horizontal: 12),
              child: Text('OR', style: TextStyle(color: _muted, fontSize: 11))), Expanded(child: Divider())]),
            const SizedBox(height: 14),
            OutlinedButton.icon(onPressed: () => message('Google sign-in will be enabled after Firebase and Google configuration.'),
              icon: const Icon(Icons.g_mobiledata_rounded, size: 28, color: _ink),
              label: const Text('Continue with Google', style: TextStyle(color: _ink, fontWeight: FontWeight.w700)),
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 13),
                side: const BorderSide(color: Color(0xFFE5EAF2)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))),
            const SizedBox(height: 16),
            Center(child: Wrap(alignment: WrapAlignment.center, children: [
              Text(signup ? 'Already have an account? ' : "Don't have an account? ",
                style: const TextStyle(color: _muted, fontSize: 13)),
              GestureDetector(onTap: () => setState(() => signup = !signup),
                child: Text(signup ? 'Sign in' : 'Sign up',
                  style: const TextStyle(color: _blue, fontSize: 13, fontWeight: FontWeight.w800))),
            ])),
          ])),
        const SizedBox(height: 18),
        const Text('PRIVATE MESSENGER', textAlign: TextAlign.center,
          style: TextStyle(color: _muted, fontSize: 10, letterSpacing: 2, fontWeight: FontWeight.w700)),
      ]),
    ))),
  );

  Widget _field(TextEditingController controller, String hint, IconData icon,
      {TextInputType type = TextInputType.text}) => TextField(
    controller: controller, keyboardType: type,
    decoration: InputDecoration(prefixIcon: Icon(icon, color: _muted), hintText: hint,
      filled: true, fillColor: const Color(0xFFF6F8FC),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)),
  );
}
