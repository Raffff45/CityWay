import 'package:flutter/material.dart';
import 'city_passport.dart';
import 'city_wallet.dart';
import 'city_shop.dart';
import 'city_effects.dart';
import 'city_fonts.dart';

class CityPassportScreen extends StatefulWidget {
  const CityPassportScreen({super.key,required this.wallet,required this.name,
    required this.onChanged});
  final CityWallet wallet;
  final String name;
  final VoidCallback onChanged;
  @override State<CityPassportScreen> createState()=>_CityPassportScreenState();
}

class _CityPassportScreenState extends State<CityPassportScreen>{
  bool earnedOnly=false;
  CityWallet get wallet=>widget.wallet;
  Set<String> get claims=>wallet.claimed;
  void claim(String id,int coins,String title){
    final earned=wallet.grant(id,coins,title);
    if(earned==0)return;
    setState((){});
    widget.onChanged();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Паспорт: +$earned CityCoins')));
  }

  IconData symbol(CityStamp s)=>switch(s.id){
    'panfilov_park'=>Icons.park_rounded,
    'cathedral'=>Icons.church_rounded,
    'hotel_kazakhstan'=>Icons.apartment_rounded,
    'republic_palace'=>Icons.music_note_rounded,
    'central_museum'=>Icons.museum_rounded,
    'kok_tobe_tower'=>Icons.landscape_rounded,
    'circus'=>Icons.festival_rounded,
    'schoolchildren_palace'=>Icons.school_rounded,
    _=>Icons.theater_comedy_rounded,
  };
  Color rarityColor(CityStamp s,ColorScheme c)=>switch(s.rarity){
    'Легендарный'=>const Color(0xffb88122),
    'Редкий'=>c.primary,
    _=>c.tertiary,
  };

  @override Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;
    final earned=passportCount(claims);
    return Scaffold(appBar:AppBar(title:const Text('Паспорт путешественника')),
      body:SafeArea(child:Center(child:ConstrainedBox(
        constraints:const BoxConstraints(maxWidth:560),
        child:ListView(padding:const EdgeInsets.all(20),children:[
          CityReveal(child:Container(padding:const EdgeInsets.all(22),
            decoration:BoxDecoration(borderRadius:BorderRadius.circular(26),
              gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,
                colors:[Color.lerp(c.primary,Colors.black,.65)!,Color.lerp(c.primary,Colors.black,.25)!]),
              border:Border.all(color:const Color(0xffcbb47c),width:1.5)),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Row(children:[const Icon(Icons.public_rounded,color:Color(0xffffd990),size:32),
                const SizedBox(width:10),const Expanded(child:Text('CITYWAY · АЛМАТЫ',
                  style:TextStyle(color:Color(0xffffd990),fontSize:12,letterSpacing:2,fontWeight:FontWeight.w800))),
                const Icon(Icons.explore_outlined,color:Color(0xffffd990))]),
              const SizedBox(height:22),
              Text('Цифровой паспорт',style:CityFonts.editorial(fontSize:30,color:const Color(0xffffd990),height:1.15)),
              const Text('КОЛЛЕКЦИЯ ОТКРЫТИЙ',style:TextStyle(color:Colors.white70,fontSize:11,letterSpacing:1.8,fontWeight:FontWeight.w700)),
              const SizedBox(height:18),
              const Text('Владелец паспорта',style:TextStyle(color:Colors.white70,fontSize:11)),
              const SizedBox(height:4),Text(widget.name,maxLines:2,overflow:TextOverflow.ellipsis,style:CityFonts.editorial(fontSize:24,color:Colors.white)),
              const SizedBox(height:12),
              LinearProgressIndicator(value:earned/cityStamps.length,backgroundColor:Colors.white24,color:const Color(0xffffd990),minHeight:7),
              const SizedBox(height:8),
              Row(children:[Expanded(child:Text('$earned из ${cityStamps.length} штампов',style:const TextStyle(color:Colors.white70))),Text('${(earned/cityStamps.length*100).round()}%',style:CityFonts.mono(fontSize:15,color:const Color(0xffffd990)))]),
            ]))),
          const SizedBox(height:16),
          Text('Собирай коллекции',style:TextStyle(fontSize:24,fontWeight:FontWeight.w800,color:c.onSurface)),
          const SizedBox(height:6),
          Text('Отмечай посещённые места, открывай штампы и забирай монеты. Уже открытые штампы остаются в паспорте.',style:TextStyle(color:c.onSurfaceVariant)),
          const SizedBox(height:10),
          FilterChip(label:const Text('Только открытые штампы'),selected:earnedOnly,onSelected:(v)=>setState(()=>earnedOnly=v)),
          const SizedBox(height:12),
          for(final collection in passportCollections)...[
            collectionHeader(c,collection),
            const SizedBox(height:8),
            stampGrid(c,collection.stamps.where((s)=>!earnedOnly||stampEarned(s,claims)).toList()),
            if(earnedOnly&&collection.progress(claims)==0)
              const Padding(padding:EdgeInsets.all(10),child:Text('Штампов пока нет.')),
            const SizedBox(height:18),
          ],
          Text('Паспорт основан на личных отметках о посещении, а не на проверке геолокации. Коллекции — тематические маршруты, а не административные районы.',style:TextStyle(color:c.onSurfaceVariant,fontSize:12)),
        ]),
      ))));
  }

  Widget collectionHeader(ColorScheme c,PassportCollection collection){
    final count=collection.progress(claims);
    final total=collection.stamps.length;
    final paid=claims.contains(collection.claimId);
    return Container(padding:const EdgeInsets.all(14),decoration:BoxDecoration(
      color:c.primaryContainer,borderRadius:BorderRadius.circular(20)),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(collection.name,style:TextStyle(fontSize:19,fontWeight:FontWeight.w800,color:c.onPrimaryContainer))),
          Text('$count/$total',style:TextStyle(fontWeight:FontWeight.w800,color:c.onPrimaryContainer))]),
        const SizedBox(height:4),
        Text(collection.subtitle,style:TextStyle(fontSize:12,color:c.onPrimaryContainer)),
        const SizedBox(height:10),
        LinearProgressIndicator(value:count/total,minHeight:7,borderRadius:BorderRadius.circular(8)),
        const SizedBox(height:8),
        Row(children:[const CityCoin(size:20),const SizedBox(width:6),Expanded(child:Text('+ ${collection.coins} за комплект',style:TextStyle(color:c.onPrimaryContainer,fontWeight:FontWeight.w700))),
          if(collection.complete(claims)&&!paid)FilledButton.tonal(onPressed:()=>claim(collection.claimId,collection.coins,collection.name),child:const Text('Забрать'))
          else Icon(paid?Icons.check_circle_rounded:Icons.lock_outline,color:c.onPrimaryContainer)]),
      ]));
  }

  Widget stampGrid(ColorScheme c,List<CityStamp> stamps)=>LayoutBuilder(builder:(context,box){
    final columns=box.maxWidth>=310&&MediaQuery.textScalerOf(context).scale(14)<=18?2:1;
    final width=(box.maxWidth-(columns-1)*10)/columns;
    return Wrap(spacing:10,runSpacing:10,children:[
      for(final stamp in stamps)SizedBox(key:ValueKey(stamp.id),width:width,
        child:CityStagger(index:cityStamps.indexOf(stamp),child:stampCard(c,stamp))),
    ]);
  });

  Widget stampCard(ColorScheme c,CityStamp stamp){
    final unlocked=stampEarned(stamp,claims);
    final paid=claims.contains(stampRewardId(stamp));
    final tint=unlocked?rarityColor(stamp,c):c.outline;
    return Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(
      color:c.surfaceContainerLow,borderRadius:BorderRadius.circular(22),
      border:Border.all(color:tint.withValues(alpha:unlocked ? .65 : .25))),
      child:Column(children:[
        Container(width:80,height:80,decoration:BoxDecoration(shape:BoxShape.circle,
          color:tint.withValues(alpha:.10),border:Border.all(color:tint,width:2)),
          child:Padding(padding:const EdgeInsets.all(5),child:DecoratedBox(
            decoration:BoxDecoration(shape:BoxShape.circle,border:Border.all(color:tint.withValues(alpha:.6))),
            child:unlocked?CityStampMotion(child:Icon(symbol(stamp),color:tint,size:34)):Icon(Icons.lock_outline,color:tint,size:29)))),
        const SizedBox(height:8),Text(unlocked?stamp.rarity:'Закрыт',style:TextStyle(color:tint,fontSize:11,fontWeight:FontWeight.w800)),
        const SizedBox(height:5),Text(stamp.name,textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:15)),
        const SizedBox(height:7),Row(mainAxisAlignment:MainAxisAlignment.center,children:[
          const CityCoin(size:17),const SizedBox(width:5),Text('+${stamp.coins}',style:CityFonts.mono(fontSize:13,color:c.onSurfaceVariant)),
        ]),
        const SizedBox(height:7),
        if(unlocked&&!paid)SizedBox(width:double.infinity,child:FilledButton.tonal(onPressed:()=>claim(stampRewardId(stamp),stamp.coins,stamp.name),child:const Text('Забрать')))
        else if(paid)Text('Получено',style:TextStyle(color:c.onSurfaceVariant,fontSize:12)),
        TextButton(onPressed:()=>Navigator.pop(context,stamp.id),child:const Text('Открыть место')),
      ]));
  }
}
