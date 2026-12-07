import 'dart:convert';
import 'package:flutter/material.dart';
import 'city_theme.dart';
import 'package:flutter/services.dart';
import 'guide_service.dart';
import 'design_assets.dart';
import 'city_logo.dart';
import 'city_fonts.dart';
import 'city_shop.dart';
import 'city_effects.dart';

class CityOnboarding extends StatefulWidget{
  final void Function(String,Set<String>) onFinish;
  final bool returning;
  final bool initialDark;
  final Future<String?> Function(BuildContext)? pickAvatar;
  final void Function(String?,bool)? onAppearance;
  final String profileName;
  final int placeCount;
  final Set<String> initialInterests;
  const CityOnboarding({super.key,required this.onFinish,this.returning=false,this.profileName='',this.placeCount=0,this.initialInterests=const {},this.initialDark=false,this.pickAvatar,this.onAppearance});
  @override State<CityOnboarding> createState()=>_CityOnboardingState();
}

class _CityOnboardingState extends State<CityOnboarding>{
  int step=0;
  String? avatarData;
  late bool dark=widget.initialDark;
  bool picking=false;
  Future<void> chooseAvatar() async {
    if(picking||widget.pickAvatar==null)return;
    setState(()=>picking=true);
    try {
      final result=await widget.pickAvatar!(context);
      if(mounted&&result!=null)setState(()=>avatarData=result);
    } finally {
      if(mounted)setState(()=>picking=false);
    }
  }
  late final name=TextEditingController(text:widget.returning?widget.profileName:'');
  late final interests=<String>{...(widget.initialInterests.isEmpty?{'Парки','Культура','Кофе'}:widget.initialInterests)};
  late final pages=PageController();
  static const photos=['guide_almaty','guide_walk','coffee','guide_panorama'];
  static const headings=['Открой город\nзаново.','Твой день —\nтвой маршрут.','Сохраняй\nвпечатления.','Исследуй город.\nСобирай награды.'];
  static const descriptions=['За каждым поворотом знакомых улиц скрывается маленькое открытие. Найди своё любимое место в Алматы.','Выбери настроение, интересы, время и бюджет. CityWay соберёт твою персональную прогулку.','Фотографии, заметки и любимые места — твоя личная история города, которую хочется пересматривать.','Открывай штампы в паспорте путешественника, выполняй миссии и получай CityCoins для персонализации приложения.'];
  static const icons=[Icons.explore_outlined,Icons.route_outlined,Icons.photo_library_outlined,Icons.workspace_premium_outlined];
  int get last=>widget.returning?headings.length-1:headings.length;
  bool get profileStep=>!widget.returning&&step==last;
  @override void dispose(){name.dispose();pages.dispose();super.dispose();}
  void finish(){
    FocusManager.instance.primaryFocus?.unfocus();
    if(!widget.returning)widget.onAppearance?.call(avatarData,dark);
    widget.onFinish(widget.returning?widget.profileName:name.text.trim(),{...interests});
  }
  void go(int target){
    if(target<0||target>last)return;
    FocusManager.instance.primaryFocus?.unfocus();
    if(MediaQuery.disableAnimationsOf(context)){pages.jumpToPage(target);}else{pages.animateToPage(target,duration:const Duration(milliseconds:420),curve:Curves.easeInOutCubic);}
  }
  Widget feature(BuildContext context,int index){
    final c=Theme.of(context).colorScheme;
    return LayoutBuilder(builder:(ctx,limits)=>SingleChildScrollView(
      padding:const EdgeInsets.fromLTRB(24,10,24,8),
      child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        SizedBox(height:(limits.maxHeight*.62).clamp(140.0,420.0).toDouble(),width:double.infinity,
          child:ClipRRect(borderRadius:BorderRadius.circular(30),child:Stack(fit:StackFit.expand,children:[
            Image.asset(localPhoto(photos[index]),fit:BoxFit.cover,errorBuilder:(_,__,___)=>ColoredBox(color:c.primary)),
            const DecoratedBox(decoration:BoxDecoration(gradient:LinearGradient(begin:Alignment.topCenter,end:Alignment.bottomCenter,colors:[Color(0x050f172a),Color(0x10111b30),Color(0xe61b1735)],stops:[0,.35,1]))),
            Positioned(top:16,left:16,child:Container(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),decoration:BoxDecoration(color:const Color(0x99212636),borderRadius:BorderRadius.circular(50)),child:const Row(mainAxisSize:MainAxisSize.min,children:[Icon(Icons.location_on_outlined,color:Colors.white,size:16),SizedBox(width:5),Text('АЛМАТЫ',style:TextStyle(color:Colors.white,fontSize:11,letterSpacing:1.3,fontWeight:FontWeight.w800))]))),
            Positioned(bottom:18,left:18,right:18,child:TweenAnimationBuilder<double>(
              key:ValueKey('intro-$index-$step'),duration:MediaQuery.disableAnimationsOf(context)?Duration.zero:const Duration(milliseconds:650),tween:Tween(begin:0,end:1),curve:Curves.easeOutCubic,
              builder:(ctx,value,child)=>Opacity(opacity:value,child:Transform.translate(offset:Offset(0,18*(1-value)),child:child)),
              child:Row(children:[
                Container(width:54,height:54,decoration:BoxDecoration(color:const Color(0x38ffffff),border:Border.all(color:const Color(0x44ffffff)),borderRadius:BorderRadius.circular(18)),child:Center(child:index==3?const CityCoin(size:32):Icon(icons[index],color:Colors.white,size:28))),
                const SizedBox(width:12),
                Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
                  Text(switch(index){0=>'${widget.placeCount} мест',1=>'Личный путеводитель',2=>'Твой фотодневник',_=>'CityCoins и паспорт'},style:const TextStyle(color:Colors.white,fontSize:18,fontWeight:FontWeight.w800)),
                  const Text('CITYWAY · ALMATY',style:TextStyle(color:Color(0xffe2dcff),fontSize:10,letterSpacing:1.2)),
                ])),
              ]),
            )),
            const Positioned(top:16,right:14,child:Text('Иллюстрация',style:TextStyle(color:Colors.white,fontSize:10,shadows:[Shadow(blurRadius:6,color:Colors.black)]))),
          ]))),
        const SizedBox(height:20),
        if(widget.returning&&index==0)Padding(padding:const EdgeInsets.only(bottom:8),child:Text('С возвращением, ${widget.profileName}!',style:TextStyle(color:c.primary,fontWeight:FontWeight.w800,fontSize:15))),
        Text(headings[index],style:CityFonts.editorial(fontSize:34,height:1.13,letterSpacing:-.5,color:c.onSurface)),
        const SizedBox(height:10),
        Text(descriptions[index],style:TextStyle(color:c.onSurfaceVariant,fontSize:15,height:1.5)),
        const SizedBox(height:16),CityStagger(index:0,child:Wrap(spacing:8,runSpacing:6,children:[
          for(final label in switch(index){0=>['Карта','Каталог'],1=>['Время','Бюджет'],2=>['Фото','Заметки'],_=>['Штампы','Миссии','Темы']})
            Chip(label:Text(label),avatar:Icon(icons[index],size:16,color:c.primary)),
        ])),
      ]),
    ));
  }
  Widget profile(BuildContext context){
    final c=Theme.of(context).colorScheme;
    return SingleChildScrollView(padding:const EdgeInsets.fromLTRB(24,10,24,20),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Container(width:double.infinity,padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:LinearGradient(colors:[c.primaryContainer,c.surfaceContainerLow]),borderRadius:BorderRadius.circular(26)),child:Row(children:[
        Semantics(button:true,label:'Выбрать аватар',child:InkWell(key:const ValueKey('onboarding-avatar'),onTap:picking?null:chooseAvatar,borderRadius:BorderRadius.circular(40),child:Stack(clipBehavior:Clip.none,children:[
          ClipOval(child:avatarData==null?Image.asset(localPhoto('avatar'),width:68,height:68,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const CityLogo(size:68)):Image.memory(base64Decode(avatarData!),width:68,height:68,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const CityLogo(size:68))),
          Positioned(right:-2,bottom:-2,child:CircleAvatar(radius:15,backgroundColor:c.primary,foregroundColor:c.onPrimary,child:const Icon(Icons.camera_alt_outlined,size:15))),
        ]))),
        const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text('Твой профиль',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:c.onSurface)),
          const SizedBox(height:5),Text('Добавь фото или оставь стандартное.',style:TextStyle(color:c.onSurfaceVariant)),
          TextButton(onPressed:picking?null:chooseAvatar,child:Text(picking?'Загрузка…':'Выбрать фото')),
        ])),
      ])),
      const SizedBox(height:20),const Text('Как тебя зовут?',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800)),const SizedBox(height:10),
      TextField(key:const ValueKey('onboarding-name'),controller:name,maxLength:40,textCapitalization:TextCapitalization.words,onChanged:(_)=>setState((){}),decoration:const InputDecoration(labelText:'Имя',prefixIcon:Icon(Icons.person_outline)),textInputAction:TextInputAction.done),
      if(avatarData!=null)TextButton(onPressed:()=>setState(()=>avatarData=null),child:const Text('Вернуть стандартный аватар')),
      const SizedBox(height:12),const Text('Оформление',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800)),
      const SizedBox(height:8),Text('Выбери светлую или тёмную тему. Её можно изменить позже.',style:TextStyle(color:c.onSurfaceVariant)),
      const SizedBox(height:10),Row(children:[
        Expanded(child:themeOption(false)),const SizedBox(width:10),Expanded(child:themeOption(true)),
      ]),
      const SizedBox(height:20),const Text('Что тебе интересно?',style:TextStyle(fontSize:22,fontWeight:FontWeight.w800)),const SizedBox(height:8),
      Text('Подберём места специально для тебя.',style:TextStyle(color:c.onSurfaceVariant)),const SizedBox(height:12),
      Wrap(spacing:8,runSpacing:6,children:[for(final item in guideCategories)FilterChip(label:Text(item,style:TextStyle(color:interests.contains(item)?c.onPrimary:c.onSurface)),selected:interests.contains(item),onSelected:(v)=>setState((){if(v){interests.add(item);}else{interests.remove(item);}}))]),
      const SizedBox(height:16),Row(children:[Icon(Icons.lock_outline,size:18,color:c.primary),const SizedBox(width:8),Expanded(child:Text('Настройки и фото остаются на устройстве.',style:TextStyle(color:c.onSurfaceVariant,fontSize:12)))]),
    ]));
  }
  Widget themeOption(bool value){
    final preview=cityTheme(value).colorScheme;
    final selected=dark==value;
    return Semantics(button:true,selected:selected,child:InkWell(key:ValueKey(value?'onboarding-dark':'onboarding-light'),onTap:()=>setState(()=>dark=value),borderRadius:BorderRadius.circular(20),child:AnimatedContainer(duration:cityDuration(context,180),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:preview.surface,borderRadius:BorderRadius.circular(20),border:Border.all(color:selected?preview.primary:preview.outlineVariant,width:selected?2:1)),child:Column(children:[
      Row(children:[Icon(value?Icons.dark_mode_rounded:Icons.light_mode_rounded,color:preview.primary,size:22),const Spacer(),Icon(selected?Icons.check_circle:Icons.radio_button_unchecked,color:preview.primary,size:18)]),
      const SizedBox(height:12),Container(height:24,decoration:BoxDecoration(color:preview.primaryContainer,borderRadius:BorderRadius.circular(8))),
      const SizedBox(height:7),Container(height:7,decoration:BoxDecoration(color:preview.outlineVariant,borderRadius:BorderRadius.circular(4))),
      const SizedBox(height:12),Text(value?'Тёмная':'Светлая',style:TextStyle(color:preview.onSurface,fontWeight:FontWeight.w700,fontSize:13)),
    ]))));
  }
  @override Widget build(BuildContext context)=>widget.returning?buildIntro(context):Theme(data:cityTheme(dark),child:Builder(builder:buildIntro));
  Widget buildIntro(BuildContext context){
    final c=Theme.of(context).colorScheme;
    final reduce=MediaQuery.disableAnimationsOf(context);
    return Scaffold(body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:520),child:Column(children:[
      Padding(padding:const EdgeInsets.fromLTRB(24,14,16,6),child:Row(children:[
        const CityLogo(size:38),
        const SizedBox(width:8),
        Expanded(child:Text('CityWay',maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontSize:23,fontWeight:FontWeight.w900,letterSpacing:-.8))),
        const SizedBox(width:4),
        if(!profileStep)Flexible(child:TextButton(key:const ValueKey('onboarding-skip'),onPressed:widget.returning?finish:()=>go(last),style:TextButton.styleFrom(padding:const EdgeInsets.symmetric(horizontal:8,vertical:8)),child:Text(widget.returning?'В город':'Пропустить',maxLines:1,overflow:TextOverflow.ellipsis,textAlign:TextAlign.end))),
      ])),
      Padding(padding:const EdgeInsets.symmetric(horizontal:24),child:Row(children:[
        for(int i=0;i<=last;i++)Expanded(child:AnimatedContainer(duration:reduce?Duration.zero:const Duration(milliseconds:250),height:4,margin:const EdgeInsets.only(right:4),decoration:BoxDecoration(color:i<=step?c.primary:c.outlineVariant,borderRadius:BorderRadius.circular(5)))),
      ])),
      Expanded(child:PageView.builder(controller:pages,itemCount:last+1,onPageChanged:(value)=>setState(()=>step=value),itemBuilder:(ctx,index)=>index==headings.length?profile(ctx):feature(ctx,index))),
      Padding(padding:const EdgeInsets.fromLTRB(24,8,24,18),child:Row(children:[
        if(step>0)...[IconButton.outlined(tooltip:'Назад',onPressed:()=>go(step-1),icon:const Icon(Icons.arrow_back)),const SizedBox(width:10)],
        Expanded(child:FilledButton.icon(key:const ValueKey('onboarding-next'),onPressed:profileStep&&(name.text.trim().isEmpty||picking)?null:(){
          HapticFeedback.selectionClick();
          if(step<last){go(step+1);}else{finish();}
        },icon:Icon(step==last?Icons.explore_outlined:Icons.arrow_forward_rounded),label:Text(step==last?'Начать путешествие':'Далее'),style:FilledButton.styleFrom(minimumSize:const Size(0,56)))),
      ])),
    ])))));
  }
}
