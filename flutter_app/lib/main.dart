import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'auth_screen.dart';

const blue = Color(0xFF0A66FF);
const ink = Color(0xFF172033);
const muted = Color(0xFF8993A5);
const page = Color(0xFFF6F8FC);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const ExposeAirApp());
}

class ExposeAirApp extends StatelessWidget {
  const ExposeAirApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'EXPOSE AIR', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: page,
      colorScheme: ColorScheme.fromSeed(seedColor: blue, primary: blue),
      appBarTheme: const AppBarTheme(backgroundColor: blue, foregroundColor: Colors.white, elevation: 0)),
    home: const AuthGate(),
  );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
    stream: FirebaseAuth.instance.authStateChanges(),
    builder: (context, s) {
      if (s.connectionState == ConnectionState.waiting) return const Scaffold(body: Center(child:CircularProgressIndicator()));
      return s.data == null ? const AuthScreen() : const MainShell();
    },
  );
}

String chatId(String a, String b) { final ids=[a,b]..sort(); return ids.join('_'); }
String displayName(User? u) => (u?.displayName?.trim().isNotEmpty == true) ? u!.displayName!.trim() : (u?.email?.split('@').first ?? 'EXPOSE AIR user');

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override State<MainShell> createState()=>_MainShellState();
}
class _MainShellState extends State<MainShell> {
  int tab=0;
  @override void initState(){ super.initState(); _ensureProfile(); }
  Future<void> _ensureProfile() async {
    final u=FirebaseAuth.instance.currentUser; if(u==null)return;
    await FirebaseFirestore.instance.collection('users').doc(u.uid).set({
      'uid':u.uid,'name':displayName(u),'email':u.email ?? '',
      'updatedAt':FieldValue.serverTimestamp(),
      'createdAt':FieldValue.serverTimestamp(),
    },SetOptions(merge:true));
  }
  @override Widget build(BuildContext context) {
    final pages=[const ChatsPage(),const ContactsPage(),const CallsPage(),const MePage()];
    return Scaffold(body:IndexedStack(index:tab,children:pages),bottomNavigationBar:NavigationBar(
      height:68,backgroundColor:Colors.white,selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),
      destinations:const [
        NavigationDestination(icon:Icon(Icons.chat_bubble_outline),selectedIcon:Icon(Icons.chat_bubble),label:'Chats'),
        NavigationDestination(icon:Icon(Icons.people_outline),selectedIcon:Icon(Icons.people),label:'Contacts'),
        NavigationDestination(icon:Icon(Icons.call_outlined),selectedIcon:Icon(Icons.call),label:'Calls'),
        NavigationDestination(icon:Icon(Icons.person_outline),selectedIcon:Icon(Icons.person),label:'Me'),
      ]));
  }
}

class UserAvatar extends StatelessWidget {
  final String name; final double size;
  const UserAvatar({super.key,required this.name,this.size=48});
  @override Widget build(BuildContext context)=>CircleAvatar(radius:size/2,backgroundColor:const Color(0xFFE4EEFF),
    child:Text(name.isEmpty?'?':name[0].toUpperCase(),style:TextStyle(color:blue,fontWeight:FontWeight.w800,fontSize:size*.38)));
}

class ChatsPage extends StatelessWidget {
  const ChatsPage({super.key});
  @override Widget build(BuildContext context) {
    final uid=FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(appBar:AppBar(title:const Text('EXPOSE AIR',style:TextStyle(fontWeight:FontWeight.w900)),
      actions:[IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const ContactsPage(standalone:true))),icon:const Icon(Icons.add_comment_outlined))]),
      body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream:FirebaseFirestore.instance.collection('chats').where('members',arrayContains:uid).snapshots(),
        builder:(context,s){
          if(s.hasError)return const Center(child:Text('চ্যাট লোড হয়নি। Firestore Rules পরীক্ষা করুন।'));
          if(!s.hasData)return const Center(child:CircularProgressIndicator());
          final docs=s.data!.docs.toList()..sort((a,b){
            final at=a.data()['updatedAt'] as Timestamp?; final bt=b.data()['updatedAt'] as Timestamp?;
            return (bt?.millisecondsSinceEpoch ?? 0).compareTo(at?.millisecondsSinceEpoch ?? 0);
          });
          if(docs.isEmpty)return const _EmptyState(icon:Icons.forum_outlined,title:'এখনো কোনো চ্যাট নেই',sub:'Contacts থেকে কাউকে খুঁজে প্রথম মেসেজ পাঠান।');
          return ListView(children:docs.map((d){
            final data=d.data(); final members=List<String>.from(data['members']??[]);
            final other=members.firstWhere((x)=>x!=uid,orElse:()=>uid);
            final names=Map<String,dynamic>.from(data['memberNames']??{});
            final name=(names[other]??'EXPOSE AIR user').toString();
            return ListTile(leading:UserAvatar(name:name),title:Text(name,style:const TextStyle(fontWeight:FontWeight.w700)),
              subtitle:Text((data['lastMessage']??'Start chatting').toString(),maxLines:1,overflow:TextOverflow.ellipsis),
              onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ChatRoomPage(peerId:other,peerName:name))));
          }).toList());
        }));
  }
}

class ContactsPage extends StatefulWidget {
  final bool standalone;
  const ContactsPage({super.key,this.standalone=false});
  @override State<ContactsPage> createState()=>_ContactsPageState();
}
class _ContactsPageState extends State<ContactsPage>{
  String query='';
  @override Widget build(BuildContext context){
    final uid=FirebaseAuth.instance.currentUser!.uid;
    return Scaffold(appBar:AppBar(title:const Text('Find people')),
      body:Column(children:[
        Padding(padding:const EdgeInsets.all(16),child:TextField(onChanged:(v)=>setState(()=>query=v.trim().toLowerCase()),
          decoration:InputDecoration(prefixIcon:const Icon(Icons.search),hintText:'নাম বা Email দিয়ে খুঁজুন',filled:true,fillColor:Colors.white,
            border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none)))),
        Expanded(child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
          stream:FirebaseFirestore.instance.collection('users').limit(100).snapshots(),
          builder:(context,s){
            if(s.hasError)return const Center(child:Text('Users লোড হয়নি। Firestore Rules পরীক্ষা করুন।'));
            if(!s.hasData)return const Center(child:CircularProgressIndicator());
            final users=s.data!.docs.where((d){
              if(d.id==uid)return false; final m=d.data();
              return query.isEmpty || (m['name']??'').toString().toLowerCase().contains(query) || (m['email']??'').toString().toLowerCase().contains(query);
            }).toList();
            if(users.isEmpty)return const _EmptyState(icon:Icons.person_search,title:'কাউকে পাওয়া যায়নি',sub:'অন্য নাম বা Email দিয়ে চেষ্টা করুন।');
            return ListView(children:users.map((d){final m=d.data(); final name=(m['name']??'EXPOSE AIR user').toString();
              return ListTile(leading:UserAvatar(name:name),title:Text(name,style:const TextStyle(fontWeight:FontWeight.w700)),
                subtitle:Text((m['email']??'').toString()),trailing:const Icon(Icons.chat,color:blue),
                onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ChatRoomPage(peerId:d.id,peerName:name))));
            }).toList());
          })),
      ]));
  }
}

class ChatRoomPage extends StatefulWidget {
  final String peerId,peerName;
  const ChatRoomPage({super.key,required this.peerId,required this.peerName});
  @override State<ChatRoomPage> createState()=>_ChatRoomPageState();
}
class _ChatRoomPageState extends State<ChatRoomPage>{
  final input=TextEditingController(); bool sending=false;
  String get uid=>FirebaseAuth.instance.currentUser!.uid;
  String get cid=>chatId(uid,widget.peerId);
  @override void dispose(){input.dispose();super.dispose();}
  Future<void> send() async {
    final text=input.text.trim(); if(text.isEmpty||sending)return;
    setState(()=>sending=true); input.clear();
    try{
      final db=FirebaseFirestore.instance; final chat=db.collection('chats').doc(cid);
      final me=FirebaseAuth.instance.currentUser!;
      await chat.set({'members':[uid,widget.peerId]..sort(),
        'memberNames':{uid:displayName(me),widget.peerId:widget.peerName},
        'lastMessage':text,'updatedAt':FieldValue.serverTimestamp()},SetOptions(merge:true));
      await chat.collection('messages').add({'senderId':uid,'text':text,'type':'text','createdAt':FieldValue.serverTimestamp()});
    }catch(e){input.text=text;if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('মেসেজ পাঠানো যায়নি: $e')));}
    finally{if(mounted)setState(()=>sending=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Row(children:[UserAvatar(name:widget.peerName,size:36),const SizedBox(width:10),
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(widget.peerName,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w700)),
        const Text('EXPOSE AIR',style:TextStyle(fontSize:10,color:Colors.white70))]))]),
      actions:[IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CallPreviewPage(name:widget.peerName,video:false))),icon:const Icon(Icons.call)),
        IconButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CallPreviewPage(name:widget.peerName,video:true))),icon:const Icon(Icons.videocam))]),
    body:Column(children:[
      Expanded(child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream:FirebaseFirestore.instance.collection('chats').doc(cid).collection('messages').orderBy('createdAt').snapshots(),
        builder:(context,s){
          if(s.hasError)return const Center(child:Text('মেসেজ লোড হয়নি। Firestore Rules পরীক্ষা করুন।'));
          if(!s.hasData)return const Center(child:CircularProgressIndicator());
          final docs=s.data!.docs;
          if(docs.isEmpty)return const _EmptyState(icon:Icons.waving_hand,title:'কথা শুরু করুন',sub:'আপনার প্রথম মেসেজটি লিখুন।');
          return ListView(reverse:false,padding:const EdgeInsets.all(14),children:docs.map((d){
            final m=d.data(); final mine=m['senderId']==uid; final stamp=m['createdAt'] as Timestamp?;
            final time=stamp==null?'':TimeOfDay.fromDateTime(stamp.toDate()).format(context);
            return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(
              constraints:const BoxConstraints(maxWidth:290),margin:const EdgeInsets.only(bottom:9),
              padding:const EdgeInsets.symmetric(horizontal:14,vertical:10),
              decoration:BoxDecoration(color:mine?blue:Colors.white,borderRadius:BorderRadius.circular(16)),
              child:Column(crossAxisAlignment:CrossAxisAlignment.end,children:[
                Text((m['text']??'').toString(),style:TextStyle(color:mine?Colors.white:ink,fontSize:15)),
                const SizedBox(height:3),Text(time,style:TextStyle(color:mine?Colors.white70:muted,fontSize:10))
              ])));
          }).toList());
        })),
      SafeArea(top:false,child:Container(color:Colors.white,padding:const EdgeInsets.fromLTRB(10,8,10,8),child:Row(children:[
        Expanded(child:TextField(controller:input,minLines:1,maxLines:5,textInputAction:TextInputAction.send,onSubmitted:(_)=>send(),
          decoration:InputDecoration(hintText:'Message',filled:true,fillColor:page,contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:11),
            border:OutlineInputBorder(borderRadius:BorderRadius.circular(24),borderSide:BorderSide.none)))),
        const SizedBox(width:6),IconButton(onPressed:sending?null:send,icon:sending?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.send_rounded,color:blue))
      ]))))
    ]));
}

class CallsPage extends StatelessWidget{
  const CallsPage({super.key});
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Calls')),
    body:const _EmptyState(icon:Icons.call_outlined,title:'Calls setup pending',sub:'Audio/video call চালু করতে কল-সার্ভিসের credentials ও setup লাগবে।'));
}
class MePage extends StatelessWidget{
  const MePage({super.key});
  @override Widget build(BuildContext context){
    final u=FirebaseAuth.instance.currentUser!;
    return Scaffold(appBar:AppBar(title:const Text('Me')),
      body:ListView(padding:const EdgeInsets.all(18),children:[
        Card(color:Colors.white,child:Padding(padding:const EdgeInsets.all(22),child:Column(children:[
          UserAvatar(name:displayName(u),size:76),const SizedBox(height:12),
          Text(displayName(u),style:const TextStyle(fontWeight:FontWeight.w800,fontSize:20,color:ink)),
          Text(u.email??'',style:const TextStyle(color:muted)),
        ]))),
        const SizedBox(height:12),
        ListTile(leading:const Icon(Icons.verified_user,color:blue),title:const Text('Account & Privacy'),subtitle:const Text('Your private account')),
        ListTile(leading:const Icon(Icons.logout,color:blue),title:const Text('Sign out'),onTap:()=>FirebaseAuth.instance.signOut()),
        const Center(child:Text('EXPOSE AIR',style:TextStyle(color:muted,fontSize:11)))
      ]));
  }
}
class CallPreviewPage extends StatelessWidget{
  final String name;final bool video;
  const CallPreviewPage({super.key,required this.name,required this.video});
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:const Color(0xFF071A3A),
    body:SafeArea(child:Column(children:[const Spacer(),UserAvatar(name:name,size:110),const SizedBox(height:20),
      Text(name,style:const TextStyle(color:Colors.white,fontSize:24,fontWeight:FontWeight.w800)),
      Text(video?'Video call preview':'Audio call preview',style:const TextStyle(color:Colors.white70)),
      const Text('Call service is not connected yet',style:TextStyle(color:Colors.white54,fontSize:12)),
      const Spacer(),IconButton(onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.call_end,color:Colors.white,size:36)),const SizedBox(height:40)])));
}
class _EmptyState extends StatelessWidget{
  final IconData icon;final String title,sub;
  const _EmptyState({required this.icon,required this.title,required this.sub});
  @override Widget build(BuildContext context)=>Center(child:Padding(padding:const EdgeInsets.all(28),child:Column(
    mainAxisSize:MainAxisSize.min,children:[Icon(icon,size:52,color:blue.withOpacity(.65)),const SizedBox(height:14),
      Text(title,textAlign:TextAlign.center,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w800,color:ink)),
      const SizedBox(height:7),Text(sub,textAlign:TextAlign.center,style:const TextStyle(color:muted))])));
}
