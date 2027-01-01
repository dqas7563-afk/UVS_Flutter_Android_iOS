import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const supabaseUrl = 'https://cetwebumbxxnlaltbxes.supabase.co';
const supabasePublishableKey = 'sb_publishable_8hr5k-M7_4I5dNliduf47w_dP4hIoyt';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );
  runApp(const UVS());
}

const plum = Color(0xFF543248), cream = Color(0xFFFAF8F4);
class UVS extends StatelessWidget {
  const UVS({super.key});
  @override Widget build(BuildContext context) => MaterialApp(title:'UVS',debugShowCheckedModeBanner:false,
    theme:ThemeData(useMaterial3:true,scaffoldBackgroundColor:cream,colorScheme:ColorScheme.fromSeed(seedColor:plum)),home:const Start());
}
class Start extends StatefulWidget {const Start({super.key}); @override State<Start> createState()=>_StartState();}
class _StartState extends State<Start>{
  @override void initState(){super.initState();Future.delayed(const Duration(seconds:2),(){if(mounted)Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>const Welcome()));});}
  @override Widget build(BuildContext context)=>Scaffold(body:Stack(children:[
    Positioned.fill(child:Container(color:cream)),Positioned(left:0,right:0,bottom:0,height:230,child:Image.asset('assets/images/fabric.png',fit:BoxFit.cover)),
    Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.local_florist_outlined,size:70,color:plum),
    const Text('UVS',style:TextStyle(fontFamily:'serif',fontSize:68,color:plum)),const Text('P R E M I U M   M E S S A G I N G',style:TextStyle(fontSize:10,color:Colors.grey)),
    const SizedBox(height:28),const Text('Connected in Every Dimension',style:TextStyle(color:Colors.grey))]))])); 
}
class Welcome extends StatelessWidget{const Welcome({super.key});
 @override Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Column(children:[
  Align(alignment:Alignment.centerRight,child:TextButton(onPressed:()=>go(context),child:const Text('Skip'))),
  Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:20),child:ClipRRect(borderRadius:BorderRadius.circular(28),child:Image.asset('assets/images/people.png',width:double.infinity,fit:BoxFit.cover)))),
  const SizedBox(height:20),const Text('Connect with\\nElegance',textAlign:TextAlign.center,style:TextStyle(fontSize:32,fontFamily:'serif',height:1.1)),
  const SizedBox(height:12),const Padding(padding:EdgeInsets.symmetric(horizontal:36),child:Text('Experience elegant messaging, voice and video tailored for your lifestyle',textAlign:TextAlign.center)),
  const SizedBox(height:20),const Text('●  ○  ○',style:TextStyle(color:plum)),const SizedBox(height:14),
  Padding(padding:const EdgeInsets.symmetric(horizontal:24),child:SizedBox(width:double.infinity,height:50,child:FilledButton(style:FilledButton.styleFrom(backgroundColor:plum),onPressed:()=>go(context),child:const Text('Get Started')))),
  const SizedBox(height:24)])));
 void go(BuildContext context)=>Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>const Home()));
}
class Chat {Chat(this.name,this.text,this.asset,this.time);final String name,asset,time;String text;}
final chats=[Chat('Aisha Mahmoud','Hey, I sent you the project files...','aisha','10:24 AM'),Chat('Omar Al-Kurd','Voice message (0:45)','omar','9:15 AM'),Chat('UVS Engineering Team','Kareem: The build passed successfully!','','Yesterday'),Chat('Sarah Sterling',"Let's catch up later today.",'sarah','Yesterday')];
class Avatar extends StatelessWidget{const Avatar(this.asset,{super.key,this.radius=23});final String asset;final double radius;
 @override Widget build(BuildContext context)=>CircleAvatar(radius:radius,backgroundColor:const Color(0xFFE8DEE5),backgroundImage:asset.isEmpty?null:AssetImage('assets/images/$asset.png'),child:asset.isEmpty?const Icon(Icons.groups,color:plum):null);
}
class Home extends StatefulWidget{const Home({super.key});@override State<Home> createState()=>_HomeState();}
class _HomeState extends State<Home>{int tab=0;String search='';
 @override Widget build(BuildContext context)=>Scaffold(body:SafeArea(child:Column(children:[
  Padding(padding:const EdgeInsets.fromLTRB(20,12,16,8),child:Row(children:[const Text('UVS',style:TextStyle(fontSize:32,fontFamily:'serif',color:plum)),const SizedBox(width:6),const CircleAvatar(radius:4,backgroundColor:Colors.green),const Spacer(),IconButton(onPressed:()=>notice('No notifications'),icon:const Icon(Icons.notifications_none)),IconButton(onPressed:()=>notice('Profile'),icon:const Icon(Icons.account_circle_outlined))])),
  if(tab==0)Padding(padding:const EdgeInsets.fromLTRB(16,0,16,12),child:TextField(onChanged:(v)=>setState(()=>search=v),decoration:InputDecoration(hintText:'Search chats, contacts, calls...',prefixIcon:const Icon(Icons.search),filled:true,fillColor:const Color(0xFFF0ECE9),border:OutlineInputBorder(borderRadius:BorderRadius.circular(12),borderSide:BorderSide.none)))),
  Expanded(child:tab==0?chatList():tab==1?simpleList('Recent Calls',Icons.call):tab==2?simpleList('Stories',Icons.play_circle_outline):settings()),
 ])),floatingActionButton:tab==0?FloatingActionButton.small(backgroundColor:plum,foregroundColor:Colors.white,onPressed:()=>showModalBottomSheet<void>(context:context,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[const ListTile(title:Text('New chat')),...chats.map((c)=>ListTile(title:Text(c.name),onTap:(){Navigator.pop(ctx);open(c);})),]))),child:const Icon(Icons.edit)):null,
 bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(i)=>setState(()=>tab=i),destinations:const [NavigationDestination(icon:Icon(Icons.chat_bubble_outline),label:'Chats'),NavigationDestination(icon:Icon(Icons.call_outlined),label:'Calls'),NavigationDestination(icon:Icon(Icons.video_library_outlined),label:'Stories'),NavigationDestination(icon:Icon(Icons.settings_outlined),label:'Settings')]));
 Widget chatList(){final list=chats.where((c)=>('${c.name} ${c.text}').toLowerCase().contains(search.toLowerCase())).toList();return Column(children:[
  SizedBox(height:88,child:ListView(scrollDirection:Axis.horizontal,children:[for(final c in chats)Padding(padding:const EdgeInsets.symmetric(horizontal:9),child:Column(children:[Avatar(c.asset,radius:26),const SizedBox(height:4),Text(c.name.split(' ').first,style:const TextStyle(fontSize:11))]))])),
  Expanded(child:ListView.builder(padding:const EdgeInsets.all(12),itemCount:list.length,itemBuilder:(context,i){final c=list[i];return Card(color:Colors.white,elevation:0,child:ListTile(onTap:()=>open(c),leading:Avatar(c.asset),title:Text(c.name,style:const TextStyle(fontWeight:FontWeight.w600,fontSize:14)),subtitle:Text(c.text,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:12)),trailing:Text(c.time,style:const TextStyle(fontSize:10))));}))
 ]);}
 Widget simpleList(String title,IconData icon)=>ListView(children:[ListTile(title:Text(title,style:const TextStyle(fontSize:22))),for(final c in chats)ListTile(leading:Avatar(c.asset),title:Text(c.name),trailing:Icon(icon,color:plum),onTap:()=>notice('Demo only'))]);
 Widget settings()=>ListView(children:[const ListTile(title:Text('UVS Member'),subtitle:Text('Available')),for(final name in ['Account','Privacy','Notifications','Appearance','About UVS'])ListTile(title:Text(name),trailing:const Icon(Icons.chevron_right),onTap:()=>notice('$name demo'))]);
 void open(Chat c)async{await Navigator.push(context,MaterialPageRoute(builder:(_)=>Conversation(chat:c)));setState((){});}
 void notice(String text)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(text)));
}
class Conversation extends StatefulWidget{const Conversation({super.key,required this.chat});final Chat chat;@override State<Conversation> createState()=>_ConversationState();}
class _ConversationState extends State<Conversation>{final input=TextEditingController();final messages=<(String,bool)>[];
 @override void initState(){super.initState();messages.add((widget.chat.text,false));}
 @override void dispose(){input.dispose();super.dispose();}
 void send(){final text=input.text.trim();if(text.isEmpty)return;setState((){messages.add((text,true));widget.chat.text=text;input.clear();});}
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Row(children:[Avatar(widget.chat.asset,radius:18),const SizedBox(width:8),Flexible(child:Text(widget.chat.name,style:const TextStyle(fontSize:16)))])),body:Column(children:[
  Expanded(child:ListView.builder(padding:const EdgeInsets.all(16),itemCount:messages.length,itemBuilder:(ctx,i){final m=messages[i];return Align(alignment:m.$2?Alignment.centerRight:Alignment.centerLeft,child:Container(margin:const EdgeInsets.only(bottom:8),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:m.$2?plum:Colors.white,borderRadius:BorderRadius.circular(18)),child:Text(m.$1,style:TextStyle(color:m.$2?Colors.white:Colors.black))));})),
  SafeArea(child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[Expanded(child:TextField(controller:input,onSubmitted:(_)=>send(),decoration:const InputDecoration(hintText:'Write a message...'))),IconButton(onPressed:send,icon:const Icon(Icons.send,color:plum))])))]));
}
