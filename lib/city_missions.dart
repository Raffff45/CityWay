import 'package:flutter/material.dart';
import 'city_wallet.dart';
import 'city_shop.dart';
import 'city_effects.dart';
import 'city_fonts.dart';

class CityMissionsScreen extends StatefulWidget {
  const CityMissionsScreen({super.key,required this.wallet,required this.onChanged});
  final CityWallet wallet;
  final VoidCallback onChanged;
  @override State<CityMissionsScreen> createState()=>_CityMissionsScreenState();
}
class _CityMissionsScreenState extends State<CityMissionsScreen> {
  CityWallet get wallet=>widget.wallet;
  void claim(int Function(DateTime) action){
    final earned=action(DateTime.now());
    if(earned<=0)return;
    setState((){});
    widget.onChanged();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('Получено +$earned CityCoins')));
  }
  @override Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;
    final now=DateTime.now();
    final streak=wallet.streak(now);
    final completed=cityMissions.where((m)=>wallet.missionClaimed(m,now)).length;
    final check=wallet.checkedIn(now);
    final step=streak==0?0:((streak-1)%7)+1;
    return Scaffold(appBar:AppBar(title:const Text('Ежедневные миссии')),
      body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:560),
        child:ListView(padding:const EdgeInsets.all(20),children:[
          CityReveal(child:Container(padding:const EdgeInsets.all(20),
            decoration:BoxDecoration(borderRadius:BorderRadius.circular(28),
              gradient:LinearGradient(colors:[Color.lerp(c.primary,Colors.black,.6)!,Color.lerp(c.primary,Colors.black,.2)!])),
            child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              const Text('СЕРИЯ АКТИВНОСТИ',style:TextStyle(color:Colors.white70,fontWeight:FontWeight.w700,letterSpacing:1.4,fontSize:11)),
              const SizedBox(height:10),
              Row(children:[const Icon(Icons.local_fire_department_rounded,color:Color(0xffffb86b),size:40),
                const SizedBox(width:8),Expanded(child:Text('$streak дней подряд',style:CityFonts.editorial(fontSize:28,color:Colors.white,height:1.15)))]),
              const SizedBox(height:16),
              Row(children:[for(var i=1;i<=7;i++)Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:2),
                child:Column(children:[CircleAvatar(radius:15,backgroundColor:i<=step?const Color(0xffffcf70):Colors.white24,
                  child:i<=step?const Icon(Icons.check,size:17,color:Color(0xff69430c)):Text('$i',style:const TextStyle(color:Colors.white,fontSize:11))),
                  const SizedBox(height:5),if(i==7)const Icon(Icons.card_giftcard,color:Color(0xffffcf70),size:15)else const SizedBox(height:15)])))]),
              const SizedBox(height:12),
              const Text('Каждый 7-й день серии: +75 CityCoins',style:TextStyle(color:Colors.white70)),
              const SizedBox(height:10),
              SizedBox(width:double.infinity,child:FilledButton.icon(
                style:FilledButton.styleFrom(backgroundColor:Colors.white,foregroundColor:Color.lerp(c.primary,Colors.black,.5)),
                onPressed:check?null:()=>claim(wallet.checkIn),icon:Icon(check?Icons.check:Icons.card_giftcard),
                label:Text(check?'Сегодня уже получено':'Забрать ежедневный бонус +15'))),
            ]))),
          const SizedBox(height:20),
          Row(children:[Expanded(child:Text('Задания дня',style:TextStyle(fontSize:24,fontWeight:FontWeight.w800,color:c.onSurface))),
            const CityCoin(),const SizedBox(width:5),Text('${wallet.balance}',style:const TextStyle(fontWeight:FontWeight.w800))]),
          const SizedBox(height:8),
          LinearProgressIndicator(value:completed/cityMissions.length,borderRadius:BorderRadius.circular(8),minHeight:8),
          const SizedBox(height:6),
          Text('Получено $completed из ${cityMissions.length} наград',style:TextStyle(color:c.onSurfaceVariant)),
          const SizedBox(height:12),
          for(final m in cityMissions)Padding(padding:const EdgeInsets.only(bottom:10),child:CityStagger(index:cityMissions.indexOf(m),child:missionCard(c,m,now))),
          Container(padding:const EdgeInsets.all(16),decoration:BoxDecoration(
            color:c.tertiaryContainer.withValues(alpha:.35),borderRadius:BorderRadius.circular(22),
            border:Border.all(color:c.tertiary.withValues(alpha:.35))),
            child:Row(children:[
              CircleAvatar(radius:25,backgroundColor:c.tertiaryContainer,foregroundColor:c.onTertiaryContainer,child:const Icon(Icons.card_giftcard_rounded,size:26)),
              const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                const Text('Бонус 7-го дня',style:TextStyle(fontWeight:FontWeight.w800,fontSize:16)),
                Text(step==7?'Последний день серии выполнен':'До бонуса: ${7-step} дн.',style:TextStyle(color:c.onSurfaceVariant,fontSize:12)),
              ])),const CityCoin(),const SizedBox(width:5),Text('+75',style:CityFonts.mono(fontSize:15,color:c.onSurface)),
            ])),
          const SizedBox(height:16),
          Text('Задания обновляются по местному календарю. Повторные отметки, удаление и повторное добавление старых действий не дают новую награду.',style:TextStyle(color:c.onSurfaceVariant,fontSize:12)),
        ])))));
  }
  Widget missionCard(ColorScheme c,CityMission m,DateTime now){
    final done=wallet.missionDone(m,now);
    final paid=wallet.missionClaimed(m,now);
    return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[CircleAvatar(backgroundColor:c.primaryContainer,foregroundColor:c.onPrimaryContainer,
        child:Icon(switch(m.id){'visit'=>Icons.explore_outlined,'review'=>Icons.rate_review_outlined,_=>Icons.photo_camera_outlined})),
        const SizedBox(width:10),Expanded(child:Text(m.name,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:16))),
        const CityCoin(),const SizedBox(width:4),Text('+${m.coins}',style:const TextStyle(fontWeight:FontWeight.w800))]),
      const SizedBox(height:8),Text(m.description,style:TextStyle(color:c.onSurfaceVariant)),
      const SizedBox(height:10),
      Row(children:[Expanded(child:LinearProgressIndicator(value:done?1:0,minHeight:6,borderRadius:BorderRadius.circular(8))),const SizedBox(width:8),Text(done?'1 / 1':'0 / 1',style:CityFonts.mono(fontSize:12,color:c.onSurfaceVariant))]),
      const SizedBox(height:10),
      SizedBox(width:double.infinity,child:FilledButton.tonal(
        onPressed:done&&!paid?()=>claim((date)=>wallet.claimMission(m,date)):null,
        child:Text(paid?'Получено':done?'Забрать награду':'Ещё не выполнено'))),
    ])));
  }
}
