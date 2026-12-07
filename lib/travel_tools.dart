import 'dart:convert';
import 'package:flutter/material.dart';
import 'guide_service.dart';

const expenseCategories=['Кафе и еда','Развлечения','Покупки','Автомобиль','Другое'];
const expenseIcons=[Icons.restaurant_outlined,Icons.local_activity_outlined,Icons.shopping_bag_outlined,Icons.directions_car_outlined,Icons.receipt_long_outlined];
const expenseColors=[Color(0xffbb7544),Color(0xff7660cb),Color(0xffb65c86),Color(0xff427baf),Color(0xff328b73)];
const monthNames=['Январь','Февраль','Март','Апрель','Май','Июнь','Июль','Август','Сентябрь','Октябрь','Ноябрь','Декабрь'];
String dayKey(DateTime date)=>date.toIso8601String().split('T').first;
String monthTitle(DateTime date)=>'${monthNames[date.month-1]} ${date.year}';
DateTime monthStart(DateTime date)=>DateTime(date.year,date.month);
DateTime monthShift(DateTime date,int delta)=>DateTime(date.year,date.month+delta);
Widget toolCard(BuildContext c,Widget child,{EdgeInsets padding=const EdgeInsets.all(16)})=>Container(padding:padding,decoration:BoxDecoration(color:Theme.of(c).colorScheme.surface,borderRadius:BorderRadius.circular(24),border:Border.all(color:Theme.of(c).colorScheme.outlineVariant)),child:child);

class TravelExpense{
  final String id,date,note;
  final int amount,category;
  const TravelExpense({required this.id,required this.date,required this.note,required this.amount,required this.category});
  Map<String,dynamic> toJson()=>{'id':id,'date':date,'note':note,'amount':amount,'category':category};
  static String encode(List<TravelExpense> items)=>jsonEncode(items.map((e)=>e.toJson()).toList());
  static void validate(Object? raw){
    if(raw==null)return;
    if(raw is! String)throw const FormatException('Некорректные расходы');
    final decoded=jsonDecode(raw);
    if(decoded is! List)throw const FormatException('Некорректные расходы');
    final ids=<String>{};
    for(final row in decoded){
      if(row is! Map||row['id'] is! String||row['note'] is! String||GuideConfig.validDate(row['date'])==null||row['amount'] is! int||row['category'] is! int)throw const FormatException('Некорректная запись расходов');
      if(!ids.add(row['id'] as String)||(row['note'] as String).length>120||(row['amount'] as int)<=0||(row['amount'] as int)>100000000||(row['category'] as int)<0||(row['category'] as int)>=expenseCategories.length)throw const FormatException('Некорректная запись расходов');
    }
  }
  static List<TravelExpense> decode(String? raw){
    if(raw==null)return [];
    try{validate(raw);return (jsonDecode(raw) as List).map((e)=>TravelExpense(id:e['id'] as String,date:e['date'] as String,note:e['note'] as String,amount:e['amount'] as int,category:e['category'] as int)).toList();}catch(_){return [];}
  }
  static int readBudget(String? raw)=>(int.tryParse(raw??'')??30000).clamp(0,100000000).toInt();
  static List<TravelExpense> forMonth(List<TravelExpense> items,DateTime date){
    final prefix=dayKey(monthStart(date)).substring(0,7);
    return items.where((e)=>e.date.startsWith(prefix)).toList()..sort((a,b)=>b.date.compareTo(a.date));
  }
  static int total(Iterable<TravelExpense> items)=>items.fold<int>(0,(sum,e)=>sum+e.amount);
  static String money(int value)=>value.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'),(m)=>'${m[1]} ');
}

class TravelCalendar extends StatefulWidget{
  final List<Map<String,dynamic>> routes;
  final String Function(String) placeName;
  final void Function(Map<String,dynamic>,String?) onDateChanged;
  final void Function(BuildContext,Map<String,dynamic>) onExport;
  const TravelCalendar({super.key,required this.routes,required this.placeName,required this.onDateChanged,required this.onExport});
  @override State<TravelCalendar> createState()=>_TravelCalendarState();
}
class _TravelCalendarState extends State<TravelCalendar>{
  DateTime month=monthStart(DateTime.now());
  String selected=dayKey(DateTime.now());
  void shift(int delta)=>setState((){month=monthShift(month,delta);selected=dayKey(month);});
  List<Map<String,dynamic>> forDay(String date)=>widget.routes.where((r)=>r['tripDate']==date).toList();
  Future<void> schedule(Map<String,dynamic> route)async{
    final current=DateTime.tryParse(route['tripDate']?.toString()??'')??DateTime.parse(selected);
    final date=await showDatePicker(context:context,initialDate:current,firstDate:DateTime(1900),lastDate:DateTime(2100,12,31));
    if(date!=null&&mounted){widget.onDateChanged(route,dayKey(date));setState((){month=monthStart(date);selected=dayKey(date);});}
  }
  Widget routeTile(Map<String,dynamic> route){
    final ids=(route['stops'] as List? ?? []).whereType<String>();
    return toolCard(context,ListTile(contentPadding:EdgeInsets.zero,leading:CircleAvatar(child:Icon(route['mode']=='driving'?Icons.directions_car_outlined:Icons.directions_walk)),title:Text(route['name'].toString(),style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text('${ids.length} мест · ${ids.take(2).map(widget.placeName).join(' · ')}',maxLines:2,overflow:TextOverflow.ellipsis),onTap:()=>Navigator.pop(context,route),trailing:PopupMenuButton<String>(onSelected:(action){
      if(action=='date'){schedule(route);}else if(action=='export'){widget.onExport(context,route);}else{widget.onDateChanged(route,null);setState((){});}
    },itemBuilder:(_)=>[const PopupMenuItem(value:'date',child:Text('Назначить дату')),if(route['tripDate']!=null)...[const PopupMenuItem(value:'export',child:Text('Экспорт .ics')),const PopupMenuItem(value:'clear',child:Text('Убрать дату'))]])),padding:const EdgeInsets.symmetric(horizontal:12,vertical:4));
  }
  @override Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;
    final offset=month.weekday-1;
    final count=DateTime(month.year,month.month+1,0).day;
    final dated=forDay(selected);
    final undated=widget.routes.where((r)=>GuideConfig.validDate(r['tripDate'])==null).toList();
    return Scaffold(appBar:AppBar(title:const Text('Календарь прогулок'),actions:[TextButton(onPressed:()=>setState((){month=monthStart(DateTime.now());selected=dayKey(DateTime.now());}),child:const Text('Сегодня'))]),
      body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:ListView(padding:const EdgeInsets.all(16),children:[
        toolCard(context,Column(children:[
          Row(children:[IconButton(onPressed:month.year>1900?()=>shift(-1):null,icon:const Icon(Icons.chevron_left),tooltip:'Предыдущий месяц'),Expanded(child:Text(monthTitle(month),textAlign:TextAlign.center,style:const TextStyle(fontSize:21,fontWeight:FontWeight.w800))),IconButton(onPressed:month.year<2100?()=>shift(1):null,icon:const Icon(Icons.chevron_right),tooltip:'Следующий месяц')]),
          const SizedBox(height:10),Row(children:[for(final day in ['Пн','Вт','Ср','Чт','Пт','Сб','Вс'])Expanded(child:Text(day,textAlign:TextAlign.center,style:TextStyle(color:c.onSurfaceVariant,fontSize:12)))]),
          const SizedBox(height:8),GridView.builder(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),itemCount:offset+count,gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:7,mainAxisSpacing:4,crossAxisSpacing:4),itemBuilder:(ctx,i){
            if(i<offset)return const SizedBox.shrink();
            final number=i-offset+1;final key=dayKey(DateTime(month.year,month.month,number));final events=forDay(key).length;final active=selected==key;final today=key==dayKey(DateTime.now());
            return Semantics(selected:active,button:true,label:'$number, прогулок: $events',child:InkWell(borderRadius:BorderRadius.circular(13),onTap:()=>setState(()=>selected=key),child:AnimatedContainer(duration:const Duration(milliseconds:160),decoration:BoxDecoration(color:active?c.primary:today?c.primaryContainer:c.surface,borderRadius:BorderRadius.circular(13)),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text('$number',style:TextStyle(color:active?c.onPrimary:c.onSurface,fontWeight:FontWeight.w700)),if(events>0)Container(width:6,height:6,decoration:BoxDecoration(color:active?c.onPrimary:c.primary,shape:BoxShape.circle))]))));
          }),
        ])),const SizedBox(height:18),
        Text('Планы на $selected',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:10),
        if(dated.isEmpty)toolCard(context,Row(children:[Icon(Icons.event_available_outlined,color:c.primary,size:32),const SizedBox(width:12),const Expanded(child:Text('Свободный день. Назначьте дату одному из сохранённых маршрутов.'))])),
        for(final r in dated)Padding(padding:const EdgeInsets.only(bottom:8),child:routeTile(r)),
        const SizedBox(height:20),Text('Без даты · ${undated.length}',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:10),
        if(undated.isEmpty)const Text('Новых маршрутов без даты нет. Создайте и сохраните прогулку в разделе «Гид».'),
        for(final r in undated)Padding(padding:const EdgeInsets.only(bottom:8),child:routeTile(r)),
      ]))));
  }
}

class TravelExpenses extends StatefulWidget{
  final List<TravelExpense> initial;
  final int budget;
  final void Function(List<TravelExpense>,int) onChanged;
  const TravelExpenses({super.key,required this.initial,required this.budget,required this.onChanged});
  @override State<TravelExpenses> createState()=>_TravelExpensesState();
}
class _TravelExpensesState extends State<TravelExpenses>{
  late List<TravelExpense> items=List.of(widget.initial);
  late int budget=widget.budget;
  DateTime month=monthStart(DateTime.now());
  void update(VoidCallback fn){setState(fn);widget.onChanged(List.of(items),budget);}
  Future<void> editBudget()async{
    var input=budget.toString();
    final value=await showDialog<int>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title:const Text('Месячный бюджет'),content:TextFormField(initialValue:input,keyboardType:TextInputType.number,maxLength:9,onChanged:(v)=>refresh(()=>input=v),decoration:const InputDecoration(labelText:'Бюджет, ₸',helperText:'0 — без лимита')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:(int.tryParse(input)??-1)<0||(int.tryParse(input)??0)>100000000?null:()=>Navigator.pop(ctx,int.parse(input)),child:const Text('Сохранить'))])));
    if(value!=null&&mounted)update(()=>budget=value);
  }
  Future<void> edit({TravelExpense? old})async{
    var amount=old?.amount.toString()??'';var note=old?.note??'';var category=old?.category??0;var date=old?.date??(month==monthStart(DateTime.now())?dayKey(DateTime.now()):dayKey(month));
    final result=await showDialog<TravelExpense>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,refresh)=>AlertDialog(title:Text(old==null?'Новый расход':'Редактировать расход'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextFormField(initialValue:amount,keyboardType:TextInputType.number,maxLength:9,onChanged:(v)=>refresh(()=>amount=v),decoration:const InputDecoration(labelText:'Сумма, ₸')),
      const SizedBox(height:8),DropdownButtonFormField<int>(initialValue:category,isExpanded:true,decoration:const InputDecoration(labelText:'Категория'),items:[for(int i=0;i<expenseCategories.length;i++)DropdownMenuItem(value:i,child:Text(expenseCategories[i]))],onChanged:(v){if(v!=null)refresh(()=>category=v);}),
      const SizedBox(height:12),TextFormField(initialValue:note,onChanged:(v)=>note=v,maxLength:120,decoration:const InputDecoration(labelText:'Заметка или место')),
      ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.calendar_today_outlined),title:Text(date),onTap:()async{final next=await showDatePicker(context:ctx,initialDate:DateTime.parse(date),firstDate:DateTime(1900),lastDate:DateTime(2100,12,31));if(next!=null&&ctx.mounted)refresh(()=>date=dayKey(next));}),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Отмена')),FilledButton(onPressed:(int.tryParse(amount)??0)<=0||(int.tryParse(amount)??0)>100000000?null:()=>Navigator.pop(ctx,TravelExpense(id:old?.id??DateTime.now().microsecondsSinceEpoch.toString(),date:date,note:note.trim(),amount:int.parse(amount),category:category)),child:const Text('Сохранить'))])));
    if(result!=null&&mounted)update((){items=[for(final e in items)if(e.id!=result.id)e,result];month=monthStart(DateTime.parse(result.date));});
  }
  Future<void> remove(TravelExpense e)async{
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Удалить расход?'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Отмена')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Удалить'))]));
    if(ok==true&&mounted)update(()=>items.removeWhere((v)=>v.id==e.id));
  }
  @override Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;final visible=TravelExpense.forMonth(items,month);final sum=TravelExpense.total(visible);
    return Scaffold(appBar:AppBar(title:const Text('Расходы на прогулки'),actions:[IconButton(tooltip:'Месячный бюджет',onPressed:editBudget,icon:const Icon(Icons.tune))]),
      floatingActionButton:FloatingActionButton.extended(onPressed:()=>edit(),icon:const Icon(Icons.add),label:const Text('Расход')),
      body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),child:ListView(padding:const EdgeInsets.fromLTRB(16,16,16,110),children:[
        Row(children:[IconButton(onPressed:()=>setState(()=>month=monthShift(month,-1)),icon:const Icon(Icons.chevron_left)),Expanded(child:Text(monthTitle(month),textAlign:TextAlign.center,style:const TextStyle(fontSize:20,fontWeight:FontWeight.w800))),IconButton(onPressed:()=>setState(()=>month=monthShift(month,1)),icon:const Icon(Icons.chevron_right))]),
        const SizedBox(height:10),Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(borderRadius:BorderRadius.circular(28),gradient:LinearGradient(colors:[c.primaryContainer,c.surface],begin:Alignment.topLeft,end:Alignment.bottomRight)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Icon(Icons.account_balance_wallet_outlined,color:c.onPrimaryContainer),const SizedBox(width:8),const Expanded(child:Text('Потрачено за месяц')),IconButton(tooltip:'Настроить бюджет',onPressed:editBudget,icon:const Icon(Icons.edit_outlined))]),
          const SizedBox(height:8),Text('${TravelExpense.money(sum)} ₸',style:const TextStyle(fontSize:34,fontWeight:FontWeight.w900,letterSpacing:-1)),const SizedBox(height:10),
          if(budget>0)...[LinearProgressIndicator(value:(sum/budget).clamp(0.0,1.0).toDouble(),minHeight:9,borderRadius:BorderRadius.circular(12),color:sum>budget?c.error:c.primary),const SizedBox(height:8),Text(sum>budget?'Сверх бюджета: ${TravelExpense.money(sum-budget)} ₸':'Осталось: ${TravelExpense.money(budget-sum)} ₸ из ${TravelExpense.money(budget)} ₸')]else const Text('Бюджет не ограничен'),
        ])),
        const SizedBox(height:16),toolCard(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('По категориям',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:12),
          for(int i=0;i<expenseCategories.length;i++)...[
            Row(children:[Icon(expenseIcons[i],color:expenseColors[i],size:20),const SizedBox(width:8),Expanded(child:Text(expenseCategories[i])),Text('${TravelExpense.money(TravelExpense.total(visible.where((e)=>e.category==i)))} ₸',style:const TextStyle(fontWeight:FontWeight.w700))]),
            const SizedBox(height:5),LinearProgressIndicator(value:sum==0?0:TravelExpense.total(visible.where((e)=>e.category==i))/sum,minHeight:6,borderRadius:BorderRadius.circular(8),color:expenseColors[i]),const SizedBox(height:12),
          ],
        ])),
        const SizedBox(height:20),Text('История расходов',style:Theme.of(context).textTheme.titleLarge),const SizedBox(height:10),
        if(visible.isEmpty)toolCard(context,const Text('Пока нет расходов за этот месяц. Добавьте первую запись.')),
        for(final e in visible)Padding(padding:const EdgeInsets.only(bottom:8),child:toolCard(context,ListTile(contentPadding:EdgeInsets.zero,leading:CircleAvatar(backgroundColor:expenseColors[e.category].withValues(alpha:.15),child:Icon(expenseIcons[e.category],color:expenseColors[e.category])),title:Text(e.note.isEmpty?expenseCategories[e.category]:e.note),subtitle:Text('${e.date} · ${expenseCategories[e.category]}'),onTap:()=>edit(old:e),trailing:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.end,children:[Text('${TravelExpense.money(e.amount)} ₸',style:const TextStyle(fontWeight:FontWeight.w800)),InkWell(onTap:()=>remove(e),child:Text('Удалить',style:TextStyle(color:c.error,fontSize:11)))])),padding:const EdgeInsets.symmetric(horizontal:12,vertical:3))),
      ]))));
  }
}
