import 'package:flutter/material.dart';

class CityLogo extends StatelessWidget {
  const CityLogo({super.key,this.size=40});
  final double size;
  @override Widget build(BuildContext context) => ClipRRect(
    borderRadius:BorderRadius.circular(size*.22),
    child:Image.asset('assets/illustrations/cityway_logo.webp',
      width:size,height:size,fit:BoxFit.cover,
      errorBuilder:(_,__,___)=>SizedBox(width:size,height:size,
        child:Icon(Icons.explore_rounded,size:size*.8,color:Theme.of(context).colorScheme.primary))),
  );
}
