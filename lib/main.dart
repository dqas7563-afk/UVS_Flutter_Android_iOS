import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://cetwebumbxxnlaltbxes.supabase.co';
const supabasePublishableKey = 'sb_publishable_8hr5k-M7_4I5dNliduf47w_dP4hIoyt';
const plum = Color(0xFF543248), cream = Color(0xFFFAF8F4);
final db = Supabase.instance.client;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  runApp(const UVS());
}
class UVS extends StatelessWidget {
  const UVS({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    title: 'UVS', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, scaffoldBackgroundColor: cream,
      colorScheme: ColorScheme.fromSeed(seedColor: plum)),
    home: const Gate());
}
class Gate extends StatelessWidget {
  const Gate({super.key});
  @override Widget build(BuildContext context) => StreamBuilder<AuthState>(
    stream: db.auth.onAuthStateChange,
    builder: (context, s) => db.auth.currentSession == null ? const AuthPage() : const HomePage());
}
class AuthPage extends StatefulWidget { const AuthPage({super.key}); @override State<AuthPage> createState()=>_AuthPageState(); }
class _AuthPageState extends State<AuthPage> {
  final email=TextEditingController(), password=TextEditingController(), name=TextEditingController(), username=TextEditingController();
  bool signup=false, busy=false; String error='';
  Future<void> submit() async {
    setState(() {busy=true; error='';});
    try {
      if(signup) {
        final u=username.text.trim().toLowerCase();
        if(!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(u)) throw Exception('اسم المستخدم يجب أن يكون 3-24 حرفاً أو رقماً أو _');
        final r=await db.auth.signUp(email:email.text.trim(),password:password.text,
          data:{'display_name':name.text.trim(),'username':u});
        if(r.session!=null) await db.from('profiles').update({'display_name':name.text.trim(),'username':u}).eq('id',r.user!.id);
        else error='تم إنشاء الحساب. تحقق من بريدك ثم سجّل الدخول.';
      } else { await db.auth.signInWithPassword(email:email.text.trim(),password:password.text); }
    } catch(e) { error=e.toString().replaceFirst('Exception: ',''); }
    if(mounted)setState(()=>busy=false);
  }
  @override Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Center(child:SingleChildScrollView(
    padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      const Icon(Icons.local_florist_outlined,color:plum,size:64),
      const Text('UVS',textAlign:TextAlign.center,style:TextStyle(fontSize:54,fontFamily:'serif',color:plum)),
      const SizedBox(height:30),Text(signup?'إنشاء حساب':'تسجيل الدخول',textAlign:TextAlign.center,style:const TextStyle(fontSize:24)),
      if(signup)...[TextField(controller:name,decoration:const InputDecoration(labelText:'الاسم الظاهر')),TextField(controller:username,decoration:const InputDecoration(labelText:'اسم المستخدم'))],
      TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'البريد الإلكتروني')),
      TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'كلمة المرور')),
      if(error.isNotEmpty)Text(error,style:const TextStyle(color:Colors.red)),
      const SizedBox(height:16),FilledButton(onPressed:busy?null:submit,style:FilledButton.styleFrom(backgroundColor:plum),
        child:Text(busy?'انتظر...':signup?'إنشاء الحساب':'دخول')),
      TextButton(onPressed:()=>setState(()=>signup=!signup),child:Text(signup?'لدي حساب - دخول':'إنشاء حساب جديد'))
    ])))));
}
class HomePage extends StatefulWidget { const HomePage({super.key}); @override State<HomePage> createState()=>_HomePageState(); }
class _HomePageState extends State<HomePage> {
  int tab=0;
  @override void initState(){super.initState(); _syncProfile();}
  Future<void> _syncProfile() async {
    final u=db.auth.currentUser; if(u==null)return;
    final meta=u.userMetadata??{}; final username=meta['username'];
    if(username==null)return;
    try { await db.from('profiles').update({'username':username,'display_name':meta['display_name']??'UVS User'}).eq('id',u.id); } catch (_) {}
  }
  Future<List<Map<String,dynamic>>> chats() async {
    final r=await db.from('conversation_members').select('conversation_id, conversations(id,kind,title,last_message_at)')
      .eq('user_id',db.auth.currentUser!.id).isFilter('archived_at',null);
    return r.map((e)=>Map<String,dynamic>.from(e['conversations'] as Map)).toList();
  }
  Future<void> newChat() async {
    final user=await showModalBottomSheet<Map<String,dynamic>>(context:context,isScrollControlled:true,builder:(_)=>const SearchSheet());
    if(user==null||!mounted)return;
    try {
      final uid=db.auth.currentUser!.id, other=user['id'] as String;
      final pair=[uid,other]..sort();
      var row=await db.from('conversations').select('id').eq('kind','direct')
        .eq('direct_user_low',pair[0]).eq('direct_user_high',pair[1]).maybeSingle();
      String id;
      if(row==null) {
        row=await db.from('conversations').insert({'kind':'direct','created_by':uid,'direct_user_low':pair[0],'direct_user_high':pair[1]}).select('id').single();
        id=row['id'].toString();
        await db.from('conversation_members').insert({'conversation_id':id,'user_id':other,'role':'member'});
      } else { id=row['id'].toString(); }
      if(mounted)await Navigator.push(context,MaterialPageRoute(builder:(_)=>ChatPage(id:id,title:user['display_name']?.toString()??'UVS')));
      if(mounted)setState((){});
    } catch(e) { if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر إنشاء المحادثة: '+e.toString()))); }
  }
  Future<void> newGroup() async {
    final title=TextEditingController(), members=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('إنشاء مجموعة'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:title,decoration:const InputDecoration(labelText:'اسم المجموعة')),
        TextField(controller:members,decoration:const InputDecoration(labelText:'أسماء المستخدمين مفصولة بفواصل'))
      ]),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('إلغاء')),
        FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('إنشاء'))]));
    if(ok!=true||!mounted)return;
    try {
      // Refresh and verify the authenticated session before creating a group.
      await db.auth.refreshSession();
      final session=db.auth.currentSession;
      final signedInUser=await db.auth.getUser();
      if(session==null || signedInUser.user==null) {
        throw Exception('انتهت جلسة الدخول. سجّل الدخول مجدداً ثم حاول إنشاء المجموعة.');
      }
      final uid=signedInUser.user!.id;
      final names=members.text.split(',').map((x)=>x.trim().replaceFirst('@','').toLowerCase()).where((x)=>x.isNotEmpty).toSet().toList();
      final profiles=names.isEmpty?[]:await db.from('profiles').select('id,username').inFilter('username',names);
      final ids=profiles.map((x)=>x['id'].toString()).where((x)=>x!=uid).toSet().toList();
      final created=await db.from('conversations').insert({'kind':'group','title':title.text.trim().isEmpty?'مجموعة UVS':title.text.trim(),'created_by':uid}).select('id').single();
      final cid=created['id'].toString();
      if(ids.isNotEmpty) await db.from('conversation_members').insert(ids.map((id)=>{'conversation_id':cid,'user_id':id,'role':'member'}).toList());
      if(mounted)await Navigator.push(context,MaterialPageRoute(builder:(_)=>ChatPage(id:cid,title:title.text.trim().isEmpty?'مجموعة UVS':title.text.trim())));
      if(mounted)setState((){});
    } catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر إنشاء المجموعة: '+e.toString())));}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('UVS',style:TextStyle(fontFamily:'serif',fontSize:30,color:plum)),
      actions:[IconButton(onPressed:newGroup,tooltip:'مجموعة جديدة',icon:const Icon(Icons.group_add)),
        IconButton(onPressed:()=>setState((){}),icon:const Icon(Icons.refresh)),IconButton(onPressed:()=>db.auth.signOut(),icon:const Icon(Icons.logout))]),
    body:tab==0?FutureBuilder<List<Map<String,dynamic>>>(future:chats(),builder:(c,s){
      if(s.hasError)return Center(child:Text('خطأ: '+s.error.toString()));
      if(!s.hasData)return const Center(child:CircularProgressIndicator());
      if(s.data!.isEmpty)return const Center(child:Text('لا توجد محادثات. اضغط + لبدء محادثة.'));
      return RefreshIndicator(onRefresh:()async=>setState((){}),child:ListView(children:s.data!.map((x)=>ListTile(
        leading:const CircleAvatar(child:Icon(Icons.person,color:plum)),title:Text(x['title']?.toString()??'محادثة UVS'),
        subtitle:Text(x['kind']=='group'?'مجموعة':'محادثة مباشرة'),
        onTap:()async{await Navigator.push(context,MaterialPageRoute(builder:(_)=>ChatPage(id:x['id'].toString(),title:x['title']?.toString()??'محادثة UVS')));if(mounted)setState((){});}
      )).toList()));
    }):tab==1?const SearchPage():const ProfilePage(),
    floatingActionButton:tab==0?FloatingActionButton(backgroundColor:plum,foregroundColor:Colors.white,onPressed:newChat,child:const Icon(Icons.edit)):null,
    bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:const [
      NavigationDestination(icon:Icon(Icons.chat),label:'المحادثات'),
      NavigationDestination(icon:Icon(Icons.people),label:'المستخدمون'),
      NavigationDestination(icon:Icon(Icons.settings),label:'الإعدادات')]));
}
class SearchSheet extends StatefulWidget { const SearchSheet({super.key}); @override State<SearchSheet> createState()=>_SearchSheetState(); }
class _SearchSheetState extends State<SearchSheet> {
  final q=TextEditingController(); List<Map<String,dynamic>> users=[]; bool busy=false;
  Future<void> search() async {
    if(q.text.trim().length<3)return; setState(()=>busy=true);
    try { final r=await db.from('profiles').select('id,username,display_name').or('username.ilike.%'+q.text.trim()+'%,display_name.ilike.%'+q.text.trim()+'%').neq('id',db.auth.currentUser!.id).limit(25);
      users=List<Map<String,dynamic>>.from(r); } catch(_) {}
    if(mounted)setState(()=>busy=false);
  }
  @override Widget build(BuildContext context)=>Padding(padding:EdgeInsets.only(left:16,right:16,top:20,bottom:MediaQuery.of(context).viewInsets.bottom+20),
    child:SizedBox(height:440,child:Column(children:[const Text('بدء محادثة',style:TextStyle(fontSize:20)),TextField(controller:q,onChanged:(_)=>search(),decoration:const InputDecoration(hintText:'ابحث بالاسم أو username')),
      if(busy)const LinearProgressIndicator(),Expanded(child:ListView(children:users.map((u)=>ListTile(title:Text(u['display_name']??'UVS User'),
        subtitle:Text('@'+(u['username']??'')),onTap:()=>Navigator.pop(context,u))).toList()))])));
}
class SearchPage extends StatefulWidget { const SearchPage({super.key}); @override State<SearchPage> createState()=>_SearchPageState(); }
class _SearchPageState extends State<SearchPage> {
  final q=TextEditingController(); List<Map<String,dynamic>> users=[]; bool busy=false;
  Future<void> search() async {
    if(q.text.trim().length<3)return;setState(()=>busy=true);
    try { final r=await db.from('profiles').select('id,username,display_name').or('username.ilike.%'+q.text.trim()+'%,display_name.ilike.%'+q.text.trim()+'%').neq('id',db.auth.currentUser!.id).limit(30);users=List<Map<String,dynamic>>.from(r); }
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
    if(mounted)setState(()=>busy=false);
  }
  @override Widget build(BuildContext context)=>Column(children:[Padding(padding:const EdgeInsets.all(16),child:TextField(controller:q,onChanged:(_)=>search(),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'ابحث عن مستخدم',border:OutlineInputBorder()))),
    if(busy)const LinearProgressIndicator(),Expanded(child:ListView(children:users.map((u)=>ListTile(title:Text(u['display_name']??'UVS User'),subtitle:Text('@'+(u['username']??'')),leading:const CircleAvatar(child:Icon(Icons.person)),
      onTap:()async{try{final uid=db.auth.currentUser!.id,other=u['id'] as String,pair=[uid,other]..sort();
        var r=await db.from('conversations').select('id').eq('kind','direct').eq('direct_user_low',pair[0]).eq('direct_user_high',pair[1]).maybeSingle();String id;
        if(r==null){r=await db.from('conversations').insert({'kind':'direct','created_by':uid,'direct_user_low':pair[0],'direct_user_high':pair[1]}).select('id').single();id=r['id'].toString();await db.from('conversation_members').insert({'conversation_id':id,'user_id':other});}else{id=r['id'].toString();}
        if(mounted)await Navigator.push(context,MaterialPageRoute(builder:(_)=>ChatPage(id:id,title:u['display_name']??'UVS')));
      }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}}
    )).toList()))]);
}
class ChatPage extends StatefulWidget { const ChatPage({super.key,required this.id,required this.title}); final String id,title; @override State<ChatPage> createState()=>_ChatPageState(); }
class _ChatPageState extends State<ChatPage> {
  final input=TextEditingController(); final picker=ImagePicker(); bool busy=false;
  Future<void> send() async {
    final body=input.text.trim();if(body.isEmpty)return;input.clear();setState(()=>busy=true);
    try{await db.from('messages').insert({'conversation_id':widget.id,'sender_id':db.auth.currentUser!.id,'message_type':'text','body':body});}
    catch(e){input.text=body;if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('فشل الإرسال: '+e.toString())));}
    if(mounted)setState(()=>busy=false);
  }
  Future<void> attach() async {
    try{final f=await picker.pickImage(source:ImageSource.gallery,imageQuality:85);if(f==null)return;setState(()=>busy=true);
      final uid=db.auth.currentUser!.id,ext=f.name.split('.').last.toLowerCase(),path=widget.id+'/'+uid+'/'+DateTime.now().microsecondsSinceEpoch.toString()+'.'+ext;
      await db.storage.from('uvs-media').uploadBinary(path,await f.readAsBytes(),fileOptions:FileOptions(contentType:f.mimeType??'image/jpeg'));
      await db.from('messages').insert({'conversation_id':widget.id,'sender_id':uid,'message_type':'image','media_path':path});
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('فشل رفع الصورة: '+e.toString())));}
    if(mounted)setState(()=>busy=false);
  }
  Future<void> markRead()async{try{await db.from('conversation_members').update({'last_read_at':DateTime.now().toUtc().toIso8601String()}).eq('conversation_id',widget.id).eq('user_id',db.auth.currentUser!.id);}catch(_){}}
  @override void initState(){super.initState();markRead();}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.title)),body:Column(children:[
    Expanded(child:StreamBuilder<List<Map<String,dynamic>>>(stream:db.from('messages').stream(primaryKey:['id']).eq('conversation_id',widget.id).order('created_at'),
      builder:(c,s){if(s.hasError)return Center(child:Text(s.error.toString()));if(!s.hasData)return const Center(child:CircularProgressIndicator());
        final list=s.data!.where((m)=>m['deleted_at']==null).toList();
        return ListView.builder(padding:const EdgeInsets.all(12),itemCount:list.length,itemBuilder:(c,i){final m=list[i],mine=m['sender_id']==db.auth.currentUser!.id;
          return Align(alignment:mine?Alignment.centerRight:Alignment.centerLeft,child:Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(12),constraints:const BoxConstraints(maxWidth:280),
            decoration:BoxDecoration(color:mine?plum:Colors.white,borderRadius:BorderRadius.circular(16)),
            child:m['message_type']=='image'&&m['media_path']!=null?FutureBuilder<String>(future:db.storage.from('uvs-media').createSignedUrl(m['media_path'],3600),
              builder:(c,u)=>u.hasData?Image.network(u.data!,width:210):const SizedBox(width:180,height:100,child:Center(child:CircularProgressIndicator())))
              :Text(m['body']?.toString()??'',style:TextStyle(color:mine?Colors.white:Colors.black))));
        });})),
    SafeArea(child:Padding(padding:const EdgeInsets.all(8),child:Row(children:[IconButton(onPressed:busy?null:attach,icon:const Icon(Icons.attach_file,color:plum)),
      Expanded(child:TextField(controller:input,minLines:1,maxLines:4,onSubmitted:(_)=>send(),decoration:const InputDecoration(hintText:'اكتب رسالة...',border:OutlineInputBorder()))),
      IconButton(onPressed:busy?null:send,icon:const Icon(Icons.send,color:plum))])))
  ]));
}
class ProfilePage extends StatelessWidget { const ProfilePage({super.key}); @override Widget build(BuildContext context)=>FutureBuilder<Map<String,dynamic>>(
  future:db.from('profiles').select().eq('id',db.auth.currentUser!.id).single(),builder:(c,s){final p=s.data;return ListView(padding:const EdgeInsets.all(18),children:[
    const CircleAvatar(radius:38,child:Icon(Icons.person,size:40)),const SizedBox(height:12),
    Center(child:Text(p?['display_name']?.toString()??'UVS Member',style:const TextStyle(fontSize:20))),
    Center(child:Text('@'+(p?['username']?.toString()??''))),
    ListTile(leading:const Icon(Icons.email),title:Text(db.auth.currentUser!.email??'')),
    ListTile(leading:const Icon(Icons.logout),title:const Text('تسجيل الخروج'),onTap:()=>db.auth.signOut())
  ]);});
}
