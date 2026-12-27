import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

const _blue = Color(0xFF145BDB);
const _gold = Color(0xFFFFC94A);
const _navy = Color(0xFF071A3D);
const _panel = Color(0xFF102B5C);
const _ink = Color(0xFF172033);
const _muted = Color(0xFF8993A5);

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override State<AuthScreen> createState()=>_AuthScreenState();
}
class _AuthScreenState extends State<AuthScreen>{
  bool signup=false,obscure=true,busy=false;
  final name=TextEditingController(),email=TextEditingController(),password=TextEditingController();
  @override void dispose(){name.dispose();email.dispose();password.dispose();super.dispose();}
  void message(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s),behavior:SnackBarBehavior.floating));}
  Future<void> submit() async{
    final mail=email.text.trim(),pass=password.text,n=name.text.trim();
    if(!mail.contains('@')){message('সঠিক Email address লিখুন।');return;}
    if(pass.length<6){message('Password কমপক্ষে ৬ অক্ষরের হতে হবে।');return;}
    if(signup&&n.isEmpty){message('আপনার নাম লিখুন।');return;}
    setState(()=>busy=true);
    try{
      final auth=FirebaseAuth.instance;
      if(signup){
        final c=await auth.createUserWithEmailAndPassword(email:mail,password:pass);
        await c.user?.updateDisplayName(n);
        await FirebaseFirestore.instance.collection('users').doc(c.user!.uid).set({
          'uid':c.user!.uid,'name':n,'email':mail,'createdAt':FieldValue.serverTimestamp(),'updatedAt':FieldValue.serverTimestamp()
        });
      }else{
        await auth.signInWithEmailAndPassword(email:mail,password:pass);
      }
    }on FirebaseAuthException catch(e){
      message(switch(e.code){
        'email-already-in-use'=>'এই Email দিয়ে আগে account খোলা হয়েছে।',
        'invalid-email'=>'Email address সঠিক নয়।','weak-password'=>'আরও শক্তিশালী Password দিন।',
        'user-not-found'||'wrong-password'||'invalid-credential'=>'Email অথবা Password সঠিক নয়।',
        'network-request-failed'=>'Internet connection পরীক্ষা করুন।',
        'too-many-requests'=>'কিছুক্ষণ পরে আবার চেষ্টা করুন।',_=>e.message??'Login করা যায়নি।'
      });
    }catch(e){message('Account তৈরি হয়েছে, কিন্তু profile save হয়নি। আবার Login করে চেষ্টা করুন।');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> resetPassword()async{
    final mail=email.text.trim();if(!mail.contains('@')){message('আগে Email address লিখুন।');return;}
    try{await FirebaseAuth.instance.sendPasswordResetEmail(email:mail);message('Password reset link Email-এ পাঠানো হয়েছে.');}
    on FirebaseAuthException catch(e){message(e.message??'Reset link পাঠানো যায়নি।');}
  }
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:_navy,
    body:SafeArea(child:Center(child:SingleChildScrollView(padding:const EdgeInsets.all(24),child:Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Container(width:76,height:76,alignment:Alignment.center,decoration:BoxDecoration(gradient:const LinearGradient(colors:[Color(0xFF1D6EFF),Color(0xFF071A3D)]),border:Border.all(color:_gold,width:1.5),borderRadius:BorderRadius.circular(23),boxShadow:[BoxShadow(color:_blue.withOpacity(.35),blurRadius:22)]),
          child:const Text('EA',style:TextStyle(color:Colors.white,fontSize:27,fontWeight:FontWeight.w900))),
        const SizedBox(height:20),const Text('EXPOSE AIR',textAlign:TextAlign.center,style:TextStyle(color:Colors.white,fontSize:27,fontWeight:FontWeight.w900,letterSpacing:1.1)),
        const SizedBox(height:5),const Text('Your conversations. Your space.',textAlign:TextAlign.center,style:TextStyle(color:Colors.white70)),
        const SizedBox(height:28),Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[Color(0xFF17396F),_panel]),border:Border.all(color:_gold.withOpacity(.55),width:1),borderRadius:BorderRadius.circular(24),boxShadow:[BoxShadow(color:Colors.black.withOpacity(.28),blurRadius:24,offset:const Offset(0,12))]),
          child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
            Text(signup?'Create account':'Welcome back',style:const TextStyle(fontSize:22,fontWeight:FontWeight.w800,color:Colors.white)),
            const SizedBox(height:18),
            if(signup)...[_field(name,'Full name',Icons.person_outline),const SizedBox(height:12)],
            _field(email,'Email address',Icons.email_outlined,type:TextInputType.emailAddress),const SizedBox(height:12),
            TextField(controller:password,obscureText:obscure,decoration:InputDecoration(style:const TextStyle(color:Colors.white),prefixIcon:const Icon(Icons.lock_outline,color:_gold),
              hintText:'Password',filled:true,fillColor:const Color(0xFF0B2148),hintStyle:const TextStyle(color:Colors.white60),prefixIconColor:_gold,border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.none),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:BorderSide.all(color:Colors.white24)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:_gold,width:1.4)),
              suffixIcon:IconButton(onPressed:()=>setState(()=>obscure=!obscure),icon:Icon(obscure?Icons.visibility_outlined:Icons.visibility_off_outlined)))),
            if(!signup)Align(alignment:Alignment.centerRight,child:TextButton(onPressed:busy?null:resetPassword,child:const Text('Forgot password?'))),
            const SizedBox(height:10),FilledButton(onPressed:busy?null:submit,style:FilledButton.styleFrom(backgroundColor:_gold,foregroundColor:_navy,padding:const EdgeInsets.symmetric(vertical:15),shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14))),
              child:busy?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):Text(signup?'Create account':'Sign in')),
            const SizedBox(height:16),Center(child:Wrap(alignment:WrapAlignment.center,children:[
              Text(signup?'Already have an account? ':"Don't have an account? ",style:const TextStyle(color:Colors.white70,fontSize:13)),
              GestureDetector(onTap:busy?null:()=>setState(()=>signup=!signup),child:Text(signup?'Sign in':'Sign up',style:const TextStyle(color:_gold,fontWeight:FontWeight.w800)))
            ]))
          ])),
        const SizedBox(height:18),const Text('PRIVATE MESSENGER',textAlign:TextAlign.center,style:TextStyle(color:_gold,fontSize:10,letterSpacing:2,fontWeight:FontWeight.w700))
      ])))));
  Widget _field(TextEditingController c,String hint,IconData icon,{TextInputType type=TextInputType.text})=>TextField(controller:c,keyboardType:type,
    style:const TextStyle(color:Colors.white),decoration:InputDecoration(prefixIcon:Icon(icon,color:_gold),hintText:hint,hintStyle:const TextStyle(color:Colors.white60),filled:true,fillColor:const Color(0xFF0B2148),
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:Colors.white24)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),borderSide:const BorderSide(color:_gold,width:1.4))));
}
