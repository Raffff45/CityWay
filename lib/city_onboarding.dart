import 'package:flutter/material.dart';
import 'guide_service.dart';

class CityOnboarding extends StatefulWidget{
  final void Function(String,Set<String>) onFinish;
  const CityOnboarding({super.key,required this.onFinish});
  @override State<CityOnboarding> createState()=>_CityOnboardingState();
}
class _CityOnboardingState extends State<CityOnboarding>{
  int step=0;
  final name=TextEditingController();
  final interests=<String>{'Парки','Культура','Кофе'};
  @override void dispose(){name.dispose();super.dispose();}
  @override Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;
    const headings=['Твой город. Твои открытия.','Создай свой идеальный день','Давай познакомимся'];
    const descriptions=['Открой интересные места Алматы, отмечай посещения и сохраняй любимые локации.','Подбери маршрут по интересам, времени и бюджету. Выбери пешую прогулку, машину или автобус.','Профиль хранится на этом устройстве. Не нужно регистрироваться или вводить пароль.'];
    const icons=[Icons.explore_rounded,Icons.route_rounded,Icons.person_outline_rounded];
    return Scaffold(body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:480),
      child:Column(children:[
        Padding(padding:const EdgeInsets.fromLTRB(24,12,24,8),child:Row(children:[
          Text('CityWay',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:c.primary)),
          const Spacer(),if(step>0)TextButton(onPressed:()=>setState(()=>step--),child:const Text('Назад')),
          if(step<2)TextButton(onPressed:()=>setState(()=>step=2),child:const Text('Пропустить')),
        ])),
        Padding(padding:const EdgeInsets.symmetric(horizontal:24),child:Row(children:[
          for(int i=0;i<3;i++)Expanded(child:AnimatedContainer(duration:const Duration(milliseconds:250),height:5,margin:const EdgeInsets.symmetric(horizontal:3),decoration:BoxDecoration(color:i<=step?c.primary:c.outlineVariant,borderRadius:BorderRadius.circular(5)))),
        ])),
        Expanded(child:AnimatedSwitcher(duration:const Duration(milliseconds:300),transitionBuilder:(child,animation)=>FadeTransition(opacity:animation,child:SlideTransition(position:Tween<Offset>(begin:const Offset(.07,0),end:Offset.zero).animate(animation),child:child)),
          child:SingleChildScrollView(key:ValueKey(step),padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Container(height:180,width:double.infinity,decoration:BoxDecoration(gradient:LinearGradient(colors:[c.primary,c.primary.withValues(alpha:.65)]),borderRadius:BorderRadius.circular(30)),child:Icon(icons[step],size:94,color:c.onPrimary)),
            const SizedBox(height:22),Text(headings[step],style:const TextStyle(fontSize:32,fontWeight:FontWeight.w800,height:1.12)),const SizedBox(height:10),Text(descriptions[step],style:const TextStyle(fontSize:16,height:1.4)),
            if(step==2)...[
              const SizedBox(height:20),TextField(controller:name,maxLength:40,textCapitalization:TextCapitalization.words,onChanged:(_)=>setState((){}),decoration:const InputDecoration(labelText:'Ваше имя',prefixIcon:Icon(Icons.person_outline))),
              const SizedBox(height:10),const Text('Ваши интересы',style:TextStyle(fontSize:18,fontWeight:FontWeight.w700)),const SizedBox(height:8),
              Wrap(spacing:8,runSpacing:5,children:[for(final item in guideCategories)FilterChip(label:Text(item),selected:interests.contains(item),onSelected:(v)=>setState((){if(v){interests.add(item);}else{interests.remove(item);}}))]),
            ],
          ])))),
        Padding(padding:const EdgeInsets.all(24),child:SizedBox(width:double.infinity,child:FilledButton.icon(
          onPressed:step==2&&name.text.trim().isEmpty?null:(){if(step<2){setState(()=>step++);}else{widget.onFinish(name.text.trim(),{...interests});}},
          icon:Icon(step==2?Icons.explore:Icons.arrow_forward),label:Text(step==2?'Начать исследование':'Далее'),
        ))),
      ]),
    ))));
  }
}
