import 'package:flutter/material.dart';
import 'city_wallet.dart';
import 'city_effects.dart';

class CityCoin extends StatelessWidget {
  const CityCoin({super.key,this.size=22});
  final double size;
  @override Widget build(BuildContext context) => Container(
    width:size,height:size,
    decoration:BoxDecoration(shape:BoxShape.circle,
      gradient:const LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color(0xffffe4a0),Color(0xffe6a126)]),
      border:Border.all(color:const Color(0xffbc7e14))),
    child:Center(child:Text('C',style:TextStyle(fontSize:size*.52,
      fontWeight:FontWeight.w900,color:const Color(0xff75470d)))),
  );
}

class CityShop extends StatefulWidget {
  const CityShop({super.key,required this.wallet,required this.onChanged});
  final CityWallet wallet;
  final VoidCallback onChanged;
  @override State<CityShop> createState()=>_CityShopState();
}
class _CityShopState extends State<CityShop>{
  String filter='theme';
  bool inventory=false;
  String query='';
  CityWallet get wallet=>widget.wallet;

  void act(CityReward item) async {
    if(wallet.owned.contains(item.id)){
      setState(() {
        if(wallet.active(item.kind)==item.id){wallet.reset(item.kind);}
        else {wallet.equip(item);}
      });
      widget.onChanged();
      return;
    }
    if(wallet.balance<item.price)return;
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
      title:Text('Купить «${item.name}»?'),
      content:Text('Спишется ${item.price} CityCoins. Покупка останется в твоём инвентаре.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Отмена')),
        FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Купить'))],
    ));
    if(!mounted||ok!=true)return;
    if(!wallet.buy(item))return;
    setState((){});
    widget.onChanged();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Открыто: ${item.name}')));
  }

  @override Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;
    final items=cityRewards.where((r)=>(inventory?wallet.owned.contains(r.id):r.kind==filter)&&r.name.toLowerCase().contains(query.trim().toLowerCase())).toList();
    return Scaffold(appBar:AppBar(title:const Text('Магазин CityWay')),
      body:SafeArea(child:Center(child:ConstrainedBox(
        constraints:const BoxConstraints(maxWidth:560),
        child:ListView(padding:const EdgeInsets.all(16),children:[
          Container(padding:const EdgeInsets.all(22),
            decoration:BoxDecoration(borderRadius:BorderRadius.circular(28),
              gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
                colors:[Color.lerp(c.primary,Colors.black,.55)!,Color.lerp(c.primary,Colors.black,.20)!])),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Text('ТВОЙ БАЛАНС',style:TextStyle(color:Colors.white70,fontSize:11,letterSpacing:1.4,fontWeight:FontWeight.w700)),
              const SizedBox(height:10),
              Row(children:[const CityCoin(size:40),const SizedBox(width:12),
                Expanded(child:CityCount(value:wallet.balance,style:const TextStyle(color:Colors.white,fontSize:36,fontWeight:FontWeight.w900)))]),
              const SizedBox(height:6),
              const Text('CityCoins · монеты за открытия',style:TextStyle(color:Colors.white70)),
            ])),
          const SizedBox(height:20),
          Text('Сделай CityWay своим',style:TextStyle(fontSize:24,fontWeight:FontWeight.w800,color:c.onSurface)),
          const SizedBox(height:8),
          SegmentedButton<bool>(segments:[const ButtonSegment(value:false,icon:Icon(Icons.storefront_outlined),label:Text('Магазин')),ButtonSegment(value:true,icon:const Icon(Icons.inventory_2_outlined),label:Text('Моё · ${wallet.owned.length}'))],selected:{inventory},onSelectionChanged:(v)=>setState(()=>inventory=v.first)),
          const SizedBox(height:10),
          TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Поиск предметов')),
          const SizedBox(height:10),
          if(!inventory)Wrap(spacing:8,runSpacing:6,children:[
            for(final t in const [('theme','Темы'),('frame','Рамки'),('badge','Значки')])
              ChoiceChip(label:Text(t.$2),selected:filter==t.$1,onSelected:(_)=>setState(()=>filter=t.$1)),
          ]),
          const SizedBox(height:12),
          Text('Примерь любой предмет бесплатно прямо в приложении.',style:TextStyle(color:c.onSurfaceVariant,fontSize:13)),
          const SizedBox(height:12),
          if(items.isEmpty)Padding(padding:const EdgeInsets.all(16),child:Text(inventory&&wallet.owned.isEmpty?'Твоя коллекция пока пуста. Купи первый предмет в магазине.':'Ничего не найдено.')),
          for(final item in items)Padding(key:ValueKey(item.id),padding:const EdgeInsets.only(bottom:10),child:CityStagger(index:items.indexOf(item),child:rewardCard(c,item))),
          const SizedBox(height:12),
          Text('Как заработать?',style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:c.onSurface)),
          const SizedBox(height:8),
          for(final r in const [('Приветственный бонус',100),('Новое посещённое место',40),('Отзыв о месте',25),('Фото к отзыву',20),('Фото в дневнике нового места',25),('Первый сохранённый маршрут',60),('Новое достижение',50)])
            ListTile(contentPadding:EdgeInsets.zero,leading:const CityCoin(),title:Text(r.$1),trailing:Text('+${r.$2}',style:TextStyle(color:c.primary,fontWeight:FontWeight.w800))),
          Text('Каждая награда начисляется один раз. Монеты виртуальные, без денежной стоимости.',style:TextStyle(color:c.onSurfaceVariant,fontSize:12)),
          const SizedBox(height:22),
          Text('История операций',style:TextStyle(fontSize:21,fontWeight:FontWeight.w800,color:c.onSurface)),
          if(wallet.history.isEmpty)const Padding(padding:EdgeInsets.all(12),child:Text('Пока нет операций.')),
          for(final entry in wallet.history.take(20))ListTile(contentPadding:EdgeInsets.zero,
            leading:Icon((entry['amount'] is num && (entry['amount'] as num)<0)?Icons.shopping_bag_outlined:Icons.add_circle_outline,color:c.primary),
            title:Text(entry['title']?.toString()??'Операция'),
            subtitle:Text((entry['date']?.toString()??'').split('T').first),
            trailing:Text('${entry['amount'] is num && (entry['amount'] as num)>0?'+':''}${entry['amount']}',style:const TextStyle(fontWeight:FontWeight.w800))),
        ]),
      ))));
  }

  Widget rewardCard(ColorScheme c,CityReward item){
    final owned=wallet.owned.contains(item.id);
    final active=wallet.active(item.kind)==item.id;
    final tint=Color(item.color);
    return Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(
      color:c.surface,border:Border.all(color:active?c.primary:c.outlineVariant),
      borderRadius:BorderRadius.circular(22)),
      child:Row(children:[
        Container(width:64,height:64,decoration:BoxDecoration(
          gradient:LinearGradient(colors:[tint,tint.withValues(alpha:.55)]),
          borderRadius:BorderRadius.circular(18)),
          child:Icon(switch(item.kind){'theme'=>Icons.palette_outlined,'frame'=>Icons.account_circle_outlined,_=>Icons.workspace_premium_outlined},color:Colors.white,size:32)),
        const SizedBox(width:12),
        Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text(item.name,style:const TextStyle(fontSize:16,fontWeight:FontWeight.w800)),
          const SizedBox(height:3),Text(item.description,style:TextStyle(fontSize:12,color:c.onSurfaceVariant)),
          if(owned)Text(active?'Активно':'В коллекции',style:TextStyle(color:c.primary,fontSize:11,fontWeight:FontWeight.w800)),
          if(!owned&&wallet.balance<item.price)Text('Не хватает ${item.price-wallet.balance} монет',style:TextStyle(fontSize:11,color:c.onSurfaceVariant)),
          const SizedBox(height:6),
          Wrap(spacing:6,runSpacing:4,children:[OutlinedButton.icon(onPressed:()=>Navigator.pop(context,item),icon:const Icon(Icons.visibility_outlined,size:17),label:const Text('Примерить')),FilledButton.tonal(
            onPressed:owned||wallet.balance>=item.price?()=>act(item):null,
            child:owned?Text(active?'Снять':'Применить'):Row(mainAxisSize:MainAxisSize.min,children:[
              const CityCoin(size:18),const SizedBox(width:6),Text('${item.price}'),
            ])),]),
        ])),
      ]));
  }
}
