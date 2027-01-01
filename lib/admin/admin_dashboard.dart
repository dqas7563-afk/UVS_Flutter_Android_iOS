import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key, required this.client});
  final SupabaseClient client;
  @override State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  static const plum = Color(0xFF543248), cream = Color(0xFFFAF8F4);
  int tab = 0;
  bool loading = true;
  String? role, error;
  List<Map<String,dynamic>> users=[], verifications=[], reports=[], bans=[];
  final search = TextEditingController();

  @override void initState() { super.initState(); _loadAccess(); }
  @override void dispose() { search.dispose(); super.dispose(); }

  Future<void> _loadAccess() async {
    final uid=widget.client.auth.currentUser?.id;
    if(uid==null){setState(() { loading = false; error = 'سجّل الدخول أولاً'; });return;}
    try {
      final row=await widget.client.from('admin_roles').select('role')
        .eq('user_id',uid).eq('is_active',true).maybeSingle();
      if(row==null){setState(() { loading = false; role = null; });return;}
      role=row['role'] as String?;
      await _loadData();
    } catch(e){setState(() { loading = false; error = 'تعذر التحقق من الصلاحيات: $e'; });}
  }

  Future<void> _loadData() async {
    setState(() { loading = true; error = null; });
    try {
      users=List<Map<String,dynamic>>.from(await widget.client.from('profiles')
        .select('id,username,display_name,verification_status,created_at')
        .order('created_at',ascending:false).limit(100));
      if (role == 'super_admin' || role == 'verifier') {
        verifications=List<Map<String,dynamic>>.from(await widget.client.from('verification_requests')
          .select('id,user_id,applicant_type,legal_name,status,created_at')
          .order('created_at',ascending:false).limit(100));
      }
      if (['super_admin','moderator','support'].contains(role)) {
        final r=await Future.wait([
          widget.client.from('user_reports').select('id,reporter_id,target_user_id,target_type,reason,status,created_at').order('created_at',ascending:false).limit(100),
          widget.client.from('user_bans').select('id,user_id,reason,expires_at,is_active,created_at').order('created_at',ascending:false).limit(100),
        ]);
        reports=List<Map<String,dynamic>>.from(r[0]);
        bans=List<Map<String,dynamic>>.from(r[1]);
      }
    } catch(e){error='فشل تحميل البيانات: $e';}
    if(mounted)setState(()=>loading=false);
  }

  Future<String?> _reason(String title) async {
    final c=TextEditingController();
    final v=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(title),content:TextField(controller:c,minLines:2,maxLines:4),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إلغاء')),
        FilledButton(onPressed:()=>c.text.trim().length>=3?Navigator.pop(ctx,c.text.trim()):null,child:const Text('تأكيد'))
      ]));
    c.dispose(); return v;
  }
  void _msg(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}

  Future<void> _ban(Map<String,dynamic> u) async {
    final why=await _reason('سبب الحظر'); if(why==null)return;
    try {await widget.client.rpc('admin_apply_ban',params:{'p_user_id':u['id'],'p_reason':why,'p_expires_at':null});_msg('تم الحظر');await _loadData();}
    catch(e){_msg('تعذر الحظر: $e');}
  }
  Future<void> _unban(Map<String,dynamic> b) async {
    final why=await _reason('سبب رفع الحظر');if(why==null)return;
    try {await widget.client.rpc('admin_lift_ban',params:{'p_ban_id':b['id'],'p_reason':why});_msg('تم رفع الحظر');await _loadData();}
    catch(e){_msg('تعذر رفع الحظر: $e');}
  }
  Future<void> _verify(Map<String,dynamic> v,String decision) async {
    final why=await _reason('ملاحظة المراجعة');if(why==null)return;
    try {await widget.client.rpc('admin_review_verification',params:{'p_request_id':v['id'],'p_decision':decision,'p_reason':why});_msg('تم تحديث التوثيق');await _loadData();}
    catch(e){_msg('تعذر التحديث: $e');}
  }
  Future<void> _report(Map<String,dynamic> v,String status) async {
    final why=await _reason('قرار معالجة البلاغ');if(why==null)return;
    try {await widget.client.rpc('admin_resolve_report',params:{'p_report_id':v['id'],'p_status':status,'p_resolution':why});_msg('تم تحديث البلاغ');await _loadData();}
    catch(e){_msg('تعذر التحديث: $e');}
  }

  @override Widget build(BuildContext context)=>Directionality(textDirection:TextDirection.rtl,child:Scaffold(
    backgroundColor:cream,
    appBar:AppBar(backgroundColor:cream,foregroundColor:plum,title:const Text('UVS Control Center'),
      actions:[IconButton(onPressed:_loadData,icon:const Icon(Icons.refresh))]),
    body:loading?const Center(child:CircularProgressIndicator()):
      error!=null?_notice(error!):role==null?_notice('هذا الحساب غير مخوّل. على المدير العام منحه دوراً أولاً.'):
      Column(children:[
        _header(),
        SingleChildScrollView(scrollDirection:Axis.horizontal,padding:const EdgeInsets.all(8),child:Row(children:[
          _tab('الرئيسية',0),_tab('المستخدمون',1),_tab('التوثيق',2),_tab('البلاغات',3),_tab('الحظر',4)
        ])),
        Expanded(child:_content())
      ])
  ));

  Widget _header()=>Container(width:double.infinity,padding:const EdgeInsets.all(18),
    decoration:const BoxDecoration(gradient:LinearGradient(colors:[plum,Color(0xFF805A70)]),
      borderRadius:BorderRadius.vertical(bottom:Radius.circular(22))),
    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('مركز إدارة UVS',style:TextStyle(color:Colors.white,fontSize:22,fontWeight:FontWeight.bold)),
      Text('الصلاحية: $role',style:const TextStyle(color:Colors.white70)),
      const SizedBox(height:10),
      Wrap(spacing:8,runSpacing:8,children:[
        _metric('المستخدمون',users.length),
        _metric('طلبات التوثيق',verifications.where((x)=>x['status']=='pending').length),
        _metric('البلاغات المفتوحة',reports.where((x)=>x['status']=='open').length),
        _metric('الحظر النشط',bans.where((x)=>x['is_active']==true).length)
      ])
    ]));
  Widget _metric(String s,int n)=>Container(padding:const EdgeInsets.all(9),
    decoration:BoxDecoration(color:Colors.white.withOpacity(.15),borderRadius:BorderRadius.circular(10)),
    child:Text('$s: $n',style:const TextStyle(color:Colors.white,fontSize:12)));
  Widget _tab(String s,int i)=>Padding(padding:const EdgeInsets.symmetric(horizontal:3),
    child:ChoiceChip(label:Text(s),selected:tab==i,selectedColor:plum.withOpacity(.15),onSelected:(_)=>setState(()=>tab=i)));
  Widget _content(){switch(tab){case 1:return _users();case 2:return _verifications();case 3:return _reports();case 4:return _bans();default:return _overview();}}
  Widget _overview()=>ListView(padding:const EdgeInsets.all(12),children:[
    _heading('آخر طلبات التوثيق'),...verifications.take(5).map(_verificationCard),
    _heading('أحدث البلاغات'),...reports.take(5).map(_reportCard)]);
  Widget _users(){
    final q=search.text.toLowerCase().trim();
    final rows=users.where((u)=>(u['username']??'').toString().toLowerCase().contains(q)||(u['display_name']??'').toString().toLowerCase().contains(q)).toList();
    return Column(children:[
      Padding(padding:const EdgeInsets.all(12),child:TextField(controller:search,onChanged:(_)=>setState((){}),
        decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'ابحث بالاسم أو اسم المستخدم',border:OutlineInputBorder()))),
      Expanded(child:ListView(children:rows.map((u)=>Card(child:ListTile(
        leading:const CircleAvatar(child:Icon(Icons.person)),
        title:Text(u['display_name']?.toString()??'مستخدم UVS'),
        subtitle:Text('@${u['username']??'—'} • ${u['verification_status']??'unverified'}'),
        trailing:['super_admin','moderator'].contains(role)?IconButton(icon:const Icon(Icons.block,color:Colors.red),onPressed:()=>_ban(u)):null
      ))).toList()))
    ]);
  }
  Widget _verifications()=>ListView(padding:const EdgeInsets.all(12),children:verifications.map(_verificationCard).toList());
  Widget _verificationCard(Map<String,dynamic> v)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text(v['legal_name']?.toString()??'طلب توثيق',style:const TextStyle(fontWeight:FontWeight.bold)),
    Text('${v['applicant_type']=='business'?'شركة':'فرد'} • ${v['status']}'),
    if(['pending','reviewing','needs_info'].contains(v['status']))Wrap(children:[
      TextButton(onPressed:()=>_verify(v,'approved'),child:const Text('قبول')),
      TextButton(onPressed:()=>_verify(v,'needs_info'),child:const Text('طلب مستندات')),
      TextButton(onPressed:()=>_verify(v,'rejected'),child:const Text('رفض'))
    ])
  ])));
  Widget _reports()=>ListView(padding:const EdgeInsets.all(12),children:reports.map(_reportCard).toList());
  Widget _reportCard(Map<String,dynamic> v)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('بلاغ ${v['target_type']} • ${v['status']}',style:const TextStyle(fontWeight:FontWeight.bold)),
    Text(v['reason']?.toString()??''),
    if(['open','reviewing'].contains(v['status']))Wrap(children:[
      TextButton(onPressed:()=>_report(v,'reviewing'),child:const Text('قيد المراجعة')),
      TextButton(onPressed:()=>_report(v,'resolved'),child:const Text('حل البلاغ')),
      TextButton(onPressed:()=>_report(v,'dismissed'),child:const Text('رفض البلاغ'))
    ])
  ])));
  Widget _bans()=>ListView(padding:const EdgeInsets.all(12),children:bans.map((b)=>Card(child:ListTile(
    leading:Icon(b['is_active']==true?Icons.block:Icons.check_circle,color:b['is_active']==true?Colors.red:Colors.green),
    title:Text(b['reason']?.toString()??'حظر'),subtitle:Text('User ID: ${b['user_id']}'),
    trailing:b['is_active']==true?(['super_admin','moderator'].contains(role)?TextButton(onPressed:()=>_unban(b),child:const Text('رفع الحظر')):const SizedBox.shrink()):const Text('مرفوع')
  ))).toList());
  Widget _heading(String s)=>Padding(padding:const EdgeInsets.all(8),child:Text(s,style:const TextStyle(color:plum,fontSize:17,fontWeight:FontWeight.bold)));
  Widget _notice(String s)=>Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(s,textAlign:TextAlign.center)));
}
