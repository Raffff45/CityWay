import 'package:flutter/material.dart';
import 'community_api.dart';

class CommunityProfileScreen extends StatefulWidget{
  final CommunityApi api;
  final String username;
  const CommunityProfileScreen({super.key,required this.api,required this.username});
  @override State<CommunityProfileScreen> createState()=>_CommunityProfileScreenState();
}
class _CommunityProfileScreenState extends State<CommunityProfileScreen>{
  Map<String,dynamic>? profile;
  List<Map<String,dynamic>> posts=[];
  int? next;
  bool busy=false;
  String? error;
  @override void initState(){super.initState();load();}
  Future<void> load({bool append=false})async{
    if(busy)return;
    setState((){busy=true;error=null;});
    try{
      final p=await widget.api.profile(widget.username);
      final f=await widget.api.feed(author:widget.username,before:append?next:null);
      if(!mounted)return;
      final batch=(f['posts'] as List).map((v)=>Map<String,dynamic>.from(v as Map)).toList();
      setState((){profile=p;posts=append?[...posts,...batch]:batch;next=(f['next'] as num?)?.toInt();});
    }catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> edit()async{
    var name=profile?['displayName']?.toString()??widget.username;
    var bio=profile?['bio']?.toString()??'';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Публичный профиль'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextFormField(initialValue:name,maxLength:40,onChanged:(v)=>name=v,decoration:const InputDecoration(labelText:'Имя')),
        TextFormField(initialValue:bio,maxLength:200,maxLines:3,onChanged:(v)=>bio=v,decoration:const InputDecoration(labelText:'О себе')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Сохранить'))]));
    if(ok!=true||!mounted)return;
    setState(()=>busy=true);
    try{await widget.api.updateProfile(name.trim(),bio.trim());}
    catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
    if(mounted&&error==null)await load();
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text('@${widget.username}')),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:ListView(padding:const EdgeInsets.all(16),children:[
      const CircleAvatar(radius:36,child:Icon(Icons.person,size:36)),const SizedBox(height:12),
      Text(profile?['displayName']?.toString()??widget.username,textAlign:TextAlign.center,style:Theme.of(context).textTheme.headlineSmall),
      Text('@${widget.username}',textAlign:TextAlign.center),
      if(profile!=null)...[
        const SizedBox(height:10),Text(profile!['bio'].toString(),textAlign:TextAlign.center),
        const SizedBox(height:8),Text("${profile!['posts']} публикаций · ${profile!['reviews']} отзывов",textAlign:TextAlign.center),
      ],
      if(widget.api.username==widget.username)OutlinedButton.icon(onPressed:busy?null:edit,icon:const Icon(Icons.edit),label:const Text('Редактировать профиль')),
      if(busy)const LinearProgressIndicator(),
      if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      for(final p in posts)Card(child:ListTile(title:Text(p['placeName'].toString()),subtitle:Text(p['body'].toString()),trailing:Text("♥ ${p['likes']??0}"),onTap:()=>Navigator.of(context).push<void>(MaterialPageRoute(builder:(_)=>CommunityCommentsScreen(api:widget.api,postId:p['id'] as int))))),
      if(next!=null)OutlinedButton(onPressed:busy?null:()=>load(append:true),child:const Text('Показать ещё')),
    ]))));
}

class CommunityCommentsScreen extends StatefulWidget{
  final CommunityApi api;
  final int postId;
  const CommunityCommentsScreen({super.key,required this.api,required this.postId});
  @override State<CommunityCommentsScreen> createState()=>_CommunityCommentsScreenState();
}
class _CommunityCommentsScreenState extends State<CommunityCommentsScreen>{
  final input=TextEditingController();
  List<Map<String,dynamic>> comments=[];
  int? next;
  bool busy=false;
  String? error;
  @override void initState(){super.initState();load();}
  @override void dispose(){input.dispose();super.dispose();}
  Future<void> run(Future<void> Function() fn)async{
    if(busy)return;
    setState((){busy=true;error=null;});
    try{await fn();}catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> fetch({bool append=false})async{
    final result=await widget.api.comments(widget.postId,before:append?next:null);
    if(!mounted)return;
    final batch=(result['comments'] as List).map((v)=>Map<String,dynamic>.from(v as Map)).toList();
    setState((){comments=append?[...comments,...batch]:batch;next=(result['next'] as num?)?.toInt();});
  }
  Future<void> load()=>run(()=>fetch());
  Future<void> send()=>run(()async{
    final body=input.text.trim();if(body.isEmpty)return;
    await widget.api.comment(widget.postId,body);
    if(!mounted)return;input.clear();await fetch();
  });
  Future<void> action(Map<String,dynamic> c,String value)async{
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(value=='delete'?'Удалить комментарий?':'Отправить жалобу?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Подтвердить'))]));
    if(ok!=true||!mounted)return;
    await run(()async{
      if(value=='delete'){await widget.api.deleteComment(c['id'] as int);await fetch();}
      else{await widget.api.reportComment(c['id'] as int);if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Жалоба отправлена')));}
    });
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Комментарии'),actions:[IconButton(onPressed:busy?null:load,icon:const Icon(Icons.refresh))]),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:Column(children:[
      if(busy)const LinearProgressIndicator(),
      if(error!=null)Padding(padding:const EdgeInsets.all(8),child:Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error))),
      Expanded(child:ListView(padding:const EdgeInsets.all(12),children:[
        if(comments.isEmpty&&!busy&&error==null)const Text('Комментариев пока нет.'),
        for(final c in comments)Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.person_outline)),title:Text(c['displayName']?.toString()??c['username'].toString()),subtitle:Text(c['body'].toString()),
          trailing:widget.api.signedIn?PopupMenuButton<String>(enabled:!busy,onSelected:(v)=>action(c,v),itemBuilder:(_)=>[if(c['username']==widget.api.username)const PopupMenuItem(value:'delete',child:Text('Удалить'))else const PopupMenuItem(value:'report',child:Text('Пожаловаться'))]):null)),
        if(next!=null)OutlinedButton(onPressed:busy?null:()=>run(()=>fetch(append:true)),child:const Text('Более ранние')),
      ])),
      if(widget.api.signedIn)SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(12),child:Row(children:[
        Expanded(child:TextField(controller:input,maxLength:400,minLines:1,maxLines:3,decoration:const InputDecoration(hintText:'Комментарий'))),
        IconButton(onPressed:busy?null:send,tooltip:'Отправить',icon:const Icon(Icons.send)),
      ])))else const Padding(padding:EdgeInsets.all(12),child:Text('Войдите, чтобы написать комментарий.')),
    ]))),
  );
}
