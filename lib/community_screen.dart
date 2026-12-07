import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'community_api.dart';
import 'community_details.dart';

class CommunityScreen extends StatefulWidget{
  final CommunityApi api;
  final List<CommunityPlace> places;
  final CommunityPlace? selectedPlace;
  const CommunityScreen({super.key,required this.api,required this.places,this.selectedPlace});
  @override State<CommunityScreen> createState()=>_CommunityScreenState();
}
class _CommunityScreenState extends State<CommunityScreen>{
  CommunityApi get api=>widget.api;
  bool busy=false;
  String? error;
  List<Map<String,dynamic>> entries=[];
  double? average;
  int count=0;
  int? nextPage;
  @override void initState(){super.initState();run(()async{await api.loadUrl();if(api.configured)await fetch();});}
  Future<void> run(Future<void> Function() task)async{
    if(busy)return;
    setState((){busy=true;error=null;});
    try{await task();}catch(e){if(mounted)setState(()=>error=e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> fetch({bool append=false})async{
    final r=await api.feed(place:widget.selectedPlace?.id,before:append?nextPage:null);
    if(!mounted)return;
    setState((){
      final batch=(r['posts'] as List).map((v)=>Map<String,dynamic>.from(v as Map)).toList();
      entries=append?[...entries,...batch.where((v)=>!entries.any((p)=>p['id']==v['id']))]:batch;
      nextPage=(r['next'] as num?)?.toInt();
      average=(r['average'] as num?)?.toDouble();count=(r['count'] as num?)?.toInt()??0;
    });
  }
  Future<void> reload()=>run(()=>fetch());
  Future<void> settings()async{
    var value=api.url;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Сервер сообщества'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Используйте доверенный HTTPS-сервер. При смене адреса потребуется заново войти. Личные данные не отправляются.'),
        TextFormField(initialValue:value,onChanged:(v)=>value=v,decoration:const InputDecoration(labelText:'Адрес сервера')),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Подключить'))]));
    if(ok==true&&mounted)await run(()async{await api.configure(value);if(!mounted)return;setState((){entries=[];average=null;count=0;nextPage=null;});await fetch();});
  }
  Future<void> openProfile(String username)async{
    await Navigator.of(context).push<void>(MaterialPageRoute(builder:(_)=>CommunityProfileScreen(api:api,username:username)));
    if(mounted)await reload();
  }
  Future<void> openComments(int id)async{
    await Navigator.of(context).push<void>(MaterialPageRoute(builder:(_)=>CommunityCommentsScreen(api:api,postId:id)));
    if(mounted)await reload();
  }
  Future<void> account({required bool register})async{
    var user='',password='';
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(register?'Создать аккаунт':'Войти в сообщество'),
      content:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(onChanged:(v)=>user=v,decoration:const InputDecoration(labelText:'Логин (3–30 символов)')),
        TextField(onChanged:(v)=>password=v,obscureText:true,decoration:const InputDecoration(labelText:'Пароль (от 10 символов)')),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Продолжить'))]));
    if(ok==true&&mounted)await run(()async{await api.authenticate(user.trim(),password,register:register);await fetch();});
  }
  Future<CommunityPlace?> selectPlace()async{
    var query='';
    return showModalBottomSheet<CommunityPlace>(context:context,isScrollControlled:true,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh){
      final list=widget.places.where((p)=>p.name.toLowerCase().contains(query)).toList();
      return SafeArea(child:FractionallySizedBox(heightFactor:.75,child:Column(children:[
        Padding(padding:const EdgeInsets.all(12),child:TextField(onChanged:(v)=>refresh(()=>query=v.toLowerCase()),decoration:const InputDecoration(labelText:'Поиск места'))),
        Expanded(child:ListView.builder(itemCount:list.length,itemBuilder:(_,i)=>ListTile(title:Text(list[i].name),onTap:()=>Navigator.pop(ctx,list[i])))),
      ])));
    }));
  }
  Future<void> compose()async{
    final place=widget.selectedPlace??await selectPlace();if(place==null||!mounted)return;
    var body='';String? photo;int? stars=widget.selectedPlace==null?null:5;
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(
      title:Text(place.name),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Публикация будет видна всем пользователям этого сервера. Новая оценка заменит ваш прежний отзыв об этом месте.'),
        DropdownButtonFormField<int>(initialValue:stars??0,items:[for(int i=0;i<=5;i++)DropdownMenuItem(value:i,child:Text(i==0?'Впечатление без оценки':'Оценка: $i / 5'))],onChanged:(v)=>refresh(()=>stars=v==0?null:v)),
        TextField(maxLength:500,maxLines:4,onChanged:(v)=>body=v,decoration:const InputDecoration(labelText:'Впечатление')),
        if(photo!=null)...[Image.memory(base64Decode(photo!),height:100,errorBuilder:(_,__,___)=>const SizedBox.shrink()),TextButton(onPressed:()=>refresh(()=>photo=null),child:const Text('Убрать фото'))],
        OutlinedButton.icon(onPressed:()async{
          try{
            final image=await ImagePicker().pickImage(source:ImageSource.gallery,maxWidth:800,maxHeight:800,imageQuality:65);
            if(image==null)return;final bytes=await image.readAsBytes();
            if(!ctx.mounted)return;
            if(bytes.length>750000){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Фото слишком большое')));return;}
            refresh(()=>photo=base64Encode(bytes));
          }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Не удалось открыть фото')));}
        },icon:const Icon(Icons.image_outlined),label:const Text('Фото')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Опубликовать'))])));
    if(ok==true&&mounted)await run(()async{await api.publish(place,body.trim(),rating:stars,photo:photo);await fetch();});
  }
  Future<void> remove(int id)async{
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Удалить публикацию?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Удалить'))]));
    if(ok==true&&mounted)await run(()async{await api.delete(id);await fetch();});
  }
  Widget card(Map<String,dynamic> p){
    final author=p['username']?.toString()??'';final own=api.username==author;
    final rating=(p['rating'] as num?)?.toInt();
    return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[const CircleAvatar(child:Icon(Icons.person_outline)),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[InkWell(onTap:()=>openProfile(author),child:Text(p['displayName']?.toString()??author,style:const TextStyle(fontWeight:FontWeight.bold))),Text(p['placeName'].toString())])),
        if(api.signedIn)PopupMenuButton<String>(onSelected:(v){if(v=='delete'){remove(p['id'] as int);}else{run(()async{await api.report(p['id'] as int);if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Жалоба отправлена администратору')));});}},itemBuilder:(_)=>[if(own)const PopupMenuItem(value:'delete',child:Text('Удалить'))else const PopupMenuItem(value:'report',child:Text('Пожаловаться'))]),
      ]),const SizedBox(height:8),
      if(rating!=null)Text('★ $rating / 5',style:const TextStyle(fontWeight:FontWeight.bold)),
      Text(p['body'].toString()),
      if(p['photo'] is String)Padding(padding:const EdgeInsets.only(top:8),child:Image.memory(base64Decode(p['photo'] as String),height:180,width:double.infinity,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const SizedBox.shrink())),
      Row(children:[
        TextButton.icon(onPressed:!api.signedIn||busy?null:()=>run(()async{await api.like(p['id'] as int,p['liked']!=1&&p['liked']!=true);await fetch();}),icon:Icon(p['liked']==1||p['liked']==true?Icons.favorite:Icons.favorite_border,color:p['liked']==1||p['liked']==true?Colors.red:null),label:Text("${p['likes']??0}")),
        TextButton.icon(onPressed:busy?null:()=>openComments(p['id'] as int),icon:const Icon(Icons.chat_bubble_outline),label:Text("${p['comments']??0}")),
        const Spacer(),
        Text(p['created']?.toString().split('T').first??'',style:Theme.of(context).textTheme.bodySmall),
      ]),
    ])));
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.selectedPlace?.name??'Сообщество'),actions:[IconButton(tooltip:'Сервер сообщества',onPressed:busy?null:settings,icon:const Icon(Icons.settings_outlined)),IconButton(onPressed:busy||!api.configured?null:reload,icon:const Icon(Icons.refresh))]),
    body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:ListView(padding:const EdgeInsets.all(16),children:[
      if(!api.configured)const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Сервер сообщества не подключён. Личные отзывы и фотодневник работают как раньше. Нажмите на шестерёнку, чтобы указать адрес сервера.')))
      else...[
        if(api.signedIn)ListTile(leading:const CircleAvatar(child:Icon(Icons.person)),title:Text(api.username!),onTap:()=>openProfile(api.username!),trailing:TextButton(onPressed:busy?null:()=>run(()async{await api.logout();await fetch();}),child:const Text('Выйти')))
        else Wrap(spacing:8,children:[FilledButton(onPressed:busy?null:()=>account(register:false),child:const Text('Войти')),OutlinedButton(onPressed:busy?null:()=>account(register:true),child:const Text('Регистрация'))]),
        if(widget.selectedPlace!=null)ListTile(leading:const Icon(Icons.star),title:Text(average==null?'Нет общих оценок':'${average!.toStringAsFixed(1)} / 5'),subtitle:Text('$count оценок пользователей')),
        if(api.signedIn)FilledButton.icon(onPressed:busy?null:compose,icon:const Icon(Icons.add),label:const Text('Опубликовать')),
        if(busy)const LinearProgressIndicator(),
        if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
        if(entries.isEmpty&&!busy&&error==null)const Padding(padding:EdgeInsets.all(12),child:Text('Публикаций пока нет.')),
        for(final p in entries)card(p),
        if(nextPage!=null)OutlinedButton(onPressed:busy?null:()=>run(()=>fetch(append:true)),child:const Text('Показать ещё')),
      ],
    ]))),
  );
}
