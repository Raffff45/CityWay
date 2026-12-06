import 'package:flutter/material.dart';

// Tone-map the actual OSM tiles: geography, labels and interactions remain intact.
const lightMapMatrix = <double>[
  .25,.44,.10,0,48,
  .24,.43,.10,0,49,
  .23,.42,.12,0,64,
  0,0,0,1,0,
];
const darkMapMatrix = <double>[
  -.14,-.23,-.06,0,139,
  -.14,-.23,-.06,0,145,
  -.14,-.23,-.06,0,167,
  0,0,0,1,0,
];

/// Compact 26dp capsule following the exported Figma geometry.
/// The surrounding 34dp hit area leaves room for touch without inflating the layout.
class CityChip extends StatelessWidget {
  const CityChip({super.key, required this.label, required this.onTap,
    this.icon, this.selected = false, this.secondary = false});
  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool selected, secondary;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final background = selected ? (secondary ? c.primaryContainer : c.primary) : (secondary ? c.surfaceContainerLow : c.surface);
    final foreground = selected ? (secondary ? c.onPrimaryContainer : c.onPrimary) : c.onSurface;
    return Semantics(button:true,selected:selected,child:GestureDetector(onTap:onTap,behavior:HitTestBehavior.opaque,child: SizedBox(height:34,child:Center(child:AnimatedContainer(duration:const Duration(milliseconds:150),padding:const EdgeInsets.symmetric(horizontal:12,vertical:4),decoration:BoxDecoration(color:background,borderRadius:BorderRadius.circular(99),border:Border.all(color:selected?background:c.outlineVariant),boxShadow:secondary?null:const [BoxShadow(color:Color(0x09000000),blurRadius:2,offset:Offset(0,1))]),child:Row(mainAxisSize:MainAxisSize.min,children:[if(icon!=null)...[Icon(icon,size:15,color:selected?foreground:c.primary),const SizedBox(width:4)],Text(label,style:TextStyle(fontSize:secondary?11:12,fontWeight:FontWeight.w700,height:1.33,color:foreground))]))))));
  }
}

class CityGallery extends StatefulWidget {
  const CityGallery({super.key,required this.keys,required this.image,required this.badge});
  final List<String> keys;
  final Widget Function(String key,double height,double radius) image;
  final Widget badge;
  @override State<CityGallery> createState()=>_CityGalleryState();
}
class _CityGalleryState extends State<CityGallery> {
  int index=0;
  @override Widget build(BuildContext context){
    final c=Theme.of(context).colorScheme;
    return Column(children:[
      Container(height:224,clipBehavior:Clip.antiAlias,decoration:BoxDecoration(borderRadius:BorderRadius.circular(24),border:Border.all(color:c.outlineVariant)),child:Stack(children:[Positioned.fill(child:AnimatedSwitcher(duration:const Duration(milliseconds:200),child:KeyedSubtree(key:ValueKey(widget.keys[index]),child:widget.image(widget.keys[index],224,23)))),Positioned(left:12,bottom:12,child:Container(padding:const EdgeInsets.fromLTRB(4,2,8,2),decoration:BoxDecoration(color:c.surface,borderRadius:BorderRadius.circular(99)),child:widget.badge))])),
      if(widget.keys.length>1)...[const SizedBox(height:8),Row(children:[for(int i=0;i<widget.keys.length;i++)... [if(i>0)const SizedBox(width:8),Expanded(child:InkWell(onTap:()=>setState(()=>index=i),borderRadius:BorderRadius.circular(12),child:AnimatedContainer(duration:const Duration(milliseconds:150),padding:const EdgeInsets.all(2),decoration:BoxDecoration(border:Border.all(color:i==index?c.primary:c.outlineVariant,width:i==index?2:1),borderRadius:BorderRadius.circular(12)),child:widget.image(widget.keys[i],64,8))))]])]
    ]);
  }
}
