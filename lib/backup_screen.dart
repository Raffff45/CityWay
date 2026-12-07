import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'local_store.dart';
import 'personal_files.dart';

class BackupScreen extends StatefulWidget{
  final LocalStore store;
  const BackupScreen({super.key,required this.store});
  @override State<BackupScreen> createState()=>_BackupScreenState();
}
class _BackupScreenState extends State<BackupScreen>{
  List<File> files=[];
  bool busy=true;
  String? error;
  @override void initState(){super.initState();load();}
  Future<void> load()async{
    try{final next=await PersonalFiles.listBackups();if(mounted)setState((){files=next;error=null;busy=false;});}
    catch(e){if(mounted)setState((){error=e.toString();busy=false;});}
  }
  Future<void> create()async{
    setState((){busy=true;error=null;});
    try{final file=await PersonalFiles.backup(widget.store);if(mounted){ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Копия сохранена: ${file.path}')));await load();}}
    catch(e){if(mounted)setState((){error=e.toString();busy=false;});}
  }
  Future<void> restore(File file)async{
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Восстановить копию?'),content:const Text('Текущий профиль будет заменён. Перед этим автоматически сохраняется его резервная копия.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Восстановить'))]));
    if(ok!=true||!mounted)return;
    setState((){busy=true;error=null;});
    try{await PersonalFiles.restore(widget.store,file);if(mounted)Navigator.pop(context,true);}
    catch(e){if(mounted)setState((){error=e.toString();busy=false;});}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Резервные копии')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Копии сохраняют личный профиль, места, маршруты, отзывы и фотографии. Файлы не зашифрованы: храните их в безопасном месте.'),
      const SizedBox(height:12),FilledButton.icon(onPressed:busy?null:create,icon:const Icon(Icons.save_alt),label:const Text('Создать резервную копию')),
      if(busy)const LinearProgressIndicator(),
      if(error!=null)Text(error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      if(files.isEmpty&&!busy)const Text('Копий пока нет.'),
      for(final file in files)Card(child:ListTile(leading:const Icon(Icons.description_outlined),title:Text(file.uri.pathSegments.last),
        subtitle:Text(file.path),onTap:busy?null:()=>restore(file),
        trailing:IconButton(tooltip:'Копировать путь',onPressed:busy?null:()async{await Clipboard.setData(ClipboardData(text:file.path));if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Путь скопирован')));},icon:const Icon(Icons.copy)))),
    ]));
}
