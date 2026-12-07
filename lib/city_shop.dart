import 'package:flutter/material.dart';
import 'city_wallet.dart';
import 'city_effects.dart';
import 'city_fonts.dart';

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
  String filter='all';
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
    final items=cityRewards.where((r)=>(inventory?wallet.owned.contains(r.id):filter=='all'||r.kind==filter)&&r.name.toLowerCase().contains(query.trim().toLowerCase())).toList();
    return Scaffold(appBar:AppBar(title:const Text('Магазин CityCoins')),
      body:SafeArea(child:Center(child:ConstrainedBox(
        constraints:const BoxConstraints(maxWidth:560),
        child:ListView(key:const ValueKey('city-shop-list'),padding:const EdgeInsets.all(20),children:[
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
            for(final t in const [('all','Все'),('theme','Темы'),('frame','Рамки'),('badge','Значки')])
              ChoiceChip(label:Text(t.$2),selected:filter==t.$1,onSelected:(_)=>setState(()=>filter=t.$1)),
          ]),
          const SizedBox(height:12),
          Text('Примерь любой предмет бесплатно прямо в приложении.',style:TextStyle(color:c.onSurfaceVariant,fontSize:13)),
          const SizedBox(height:12),
          if(items.isEmpty)Padding(padding:const EdgeInsets.all(16),child:Text(inventory&&wallet.owned.isEmpty?'Твоя коллекция пока пуста. Купи первый предмет в магазине.':'Ничего не найдено.')),
          LayoutBuilder(builder:(context,box){
            final columns=box.maxWidth>=310&&MediaQuery.textScalerOf(context).scale(14)<=18?2:1;
            final width=(box.maxWidth-(columns-1)*10)/columns;
            return Wrap(spacing:10,runSpacing:10,children:[
              for(var i=0;i<items.length;i++)SizedBox(key:ValueKey(items[i].id),width:width,
                child:CityStagger(index:i,child:rewardCard(c,items[i]))),
            ]);
          }),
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

  Widget rewardArt(CityReward item){
    final tint=Color(item.color);
    final dark=Color.lerp(tint,Colors.black,.52)!;
    final colors=LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[tint,dark]);
    Widget art;
    if(item.kind=='theme'){
      art=Container(width:62,height:94,padding:const EdgeInsets.all(5),
        decoration:BoxDecoration(color:const Color(0xff181523),borderRadius:BorderRadius.circular(12)),
        child:Column(children:[
          Container(height:9,width:30,decoration:BoxDecoration(color:Colors.white24,borderRadius:BorderRadius.circular(5))),
          const SizedBox(height:5),Expanded(child:Container(decoration:BoxDecoration(color:Color.lerp(tint,Colors.white,.82),borderRadius:BorderRadius.circular(6)),
            child:Column(children:[const SizedBox(height:6),Container(height:25,margin:const EdgeInsets.symmetric(horizontal:4),decoration:BoxDecoration(gradient:colors,borderRadius:BorderRadius.circular(5))),
              const SizedBox(height:5),Row(children:[for(var i=0;i<2;i++)Expanded(child:Container(height:12,margin:const EdgeInsets.symmetric(horizontal:3),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(3))))]),
              const Spacer(),Container(height:6,margin:const EdgeInsets.all(4),decoration:BoxDecoration(color:tint,borderRadius:BorderRadius.circular(5))),
            ]))),
        ]));
    }else if(item.kind=='frame'){
      final stops=switch(item.id){
        'aurora-frame'=>[const Color(0xff38d6c1),tint,const Color(0xffe781d8)],
        'ice-frame'=>[const Color(0xffd6fbff),tint,const Color(0xffadd8ff)],
        'rose-frame'=>[const Color(0xffffd7c7),tint,const Color(0xfff6acb3)],
        _=>[const Color(0xffffdf84),tint,const Color(0xfff7e1ad)],
      };
      art=Container(width:76,height:76,padding:const EdgeInsets.all(6),
        decoration:BoxDecoration(shape:BoxShape.circle,gradient:LinearGradient(colors:stops,begin:Alignment.topLeft,end:Alignment.bottomRight)),
        child:const CircleAvatar(backgroundColor:Color(0xff28243b),foregroundColor:Colors.white70,child:Icon(Icons.person,size:34)));
    }else{
      art=Container(width:72,height:72,decoration:BoxDecoration(shape:BoxShape.circle,color:dark,border:Border.all(color:const Color(0xffe8bc68),width:2)),
        child:Icon(switch(item.id){'photographer'=>Icons.camera_alt_outlined,'wanderer'=>Icons.hiking,'legend'=>Icons.emoji_events_rounded,_=>Icons.explore_rounded},color:const Color(0xffffdc9c),size:38));
    }
    return Container(height:112,width:double.infinity,decoration:BoxDecoration(gradient:colors,borderRadius:BorderRadius.circular(16)),
      child:Center(child:art));
  }
  Widget rewardCard(ColorScheme c,CityReward item){
    final owned=wallet.owned.contains(item.id);
    final active=wallet.active(item.kind)==item.id;
    final affordable=wallet.balance>=item.price;
    return Container(padding:const EdgeInsets.all(10),decoration:BoxDecoration(
      color:c.surface,border:Border.all(color:active?c.primary:c.outlineVariant.withValues(alpha:.6)),
      borderRadius:BorderRadius.circular(20)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        rewardArt(item),const SizedBox(height:9),
        Text(switch(item.kind){'theme'=>'ТЕМА','frame'=>'РАМКА',_=>'ЗНАЧОК'},style:TextStyle(fontSize:10,letterSpacing:1,color:c.primary,fontWeight:FontWeight.w800)),
        const SizedBox(height:4),
        Text(item.name,style:const TextStyle(fontSize:15,fontWeight:FontWeight.w800)),
        const SizedBox(height:4),Text(item.description,style:TextStyle(fontSize:12,color:c.onSurfaceVariant)),
        const SizedBox(height:8),
        if(owned)Text(active?'Активно':'В коллекции',style:TextStyle(color:c.primary,fontSize:12,fontWeight:FontWeight.w800))
        else Row(children:[const CityCoin(size:19),const SizedBox(width:5),Expanded(child:Text('${item.price}',style:CityFonts.mono(fontSize:17,color:c.onSurface)))]),
        if(!owned&&!affordable)Padding(padding:const EdgeInsets.only(top:4),child:Text('Не хватает ${item.price-wallet.balance}',style:TextStyle(fontSize:11,color:c.onSurfaceVariant))),
        const SizedBox(height:8),
        SizedBox(width:double.infinity,child:OutlinedButton(key:ValueKey('try-on-${item.id}'),onPressed:()=>Navigator.pop(context,item),child:const Text('Примерить'))),
        const SizedBox(height:4),
        SizedBox(width:double.infinity,child:FilledButton.tonal(key:ValueKey('buy-${item.id}'),onPressed:owned||affordable?()=>act(item):null,
          child:Text(owned?(active?'Снять':'Применить'):'Купить'))),
      ]));
  }
}
