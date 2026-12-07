import 'dart:convert';
import 'package:flutter/material.dart';
import 'city_effects.dart';

class GalleryAlbum{
  static const maxPhotos=6;
  static List<String> photos(Map<String,dynamic> entry){
    final list=entry['photos'];
    if(list is List)return list.whereType<String>().where((p)=>p.isNotEmpty).take(maxPhotos).toList(growable:false);
    final old=entry['photo'];
    return old is String&&old.isNotEmpty?[old]:[];
  }
  static Map<String,dynamic> fields(List<String> images){
    final list=images.where((p)=>p.isNotEmpty).toSet().take(maxPhotos).toList();
    return {'photos':list,'photo':null};
  }
}

class GalleryPhoto extends StatelessWidget{
  final String data;
  final double? width,height;
  final BoxFit fit;
  final bool thumbnail;
  const GalleryPhoto({super.key,required this.data,this.width,this.height,this.fit=BoxFit.contain,this.thumbnail=false});
  @override Widget build(BuildContext context){
    try{
      return Image.memory(base64Decode(data),width:width,height:height,fit:fit,cacheWidth:thumbnail?320:null,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image_outlined)));
    }catch(_){return const Center(child:Icon(Icons.broken_image_outlined));}
  }
}

class GalleryPhotoStrip extends StatelessWidget{
  final List<String> images;
  const GalleryPhotoStrip({super.key,required this.images});
  @override Widget build(BuildContext context)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    if(images.isNotEmpty)AspectRatio(aspectRatio:4/3,child:ClipRRect(borderRadius:BorderRadius.circular(24),child:InkWell(onTap:()=>open(context,0),child:Stack(fit:StackFit.expand,children:[GalleryPhoto(data:images.first,fit:BoxFit.cover),Positioned(right:12,bottom:12,child:Container(padding:const EdgeInsets.all(8),decoration:BoxDecoration(color:Colors.black54,borderRadius:BorderRadius.circular(12)),child:const Icon(Icons.fullscreen,color:Colors.white,size:22)))])))),
    if(images.length>1)...[
      const SizedBox(height:8),
      SizedBox(height:78,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:images.length,separatorBuilder:(_,__)=>const SizedBox(width:8),itemBuilder:(ctx,i)=>InkWell(onTap:()=>open(context,i),child:ClipRRect(borderRadius:BorderRadius.circular(8),child:GalleryPhoto(data:images[i],width:78,height:78,fit:BoxFit.cover,thumbnail:true))))),
    ],
    const SizedBox(height:6),Text('${images.length} фото · нажмите для просмотра',style:Theme.of(context).textTheme.bodySmall),
  ]);
  void open(BuildContext context,int index)=>Navigator.of(context).push(CityDetailRoute<void>(reduced:MediaQuery.disableAnimationsOf(context),builder:(_)=>_FullAlbum(images:images,index:index)));
}
class _FullAlbum extends StatefulWidget{
  final List<String> images;
  final int index;
  const _FullAlbum({required this.images,required this.index});
  @override State<_FullAlbum> createState()=>_FullAlbumState();
}
class _FullAlbumState extends State<_FullAlbum>{
  late final PageController controller=PageController(initialPage:widget.index);
  late int page=widget.index;
  @override void dispose(){controller.dispose();super.dispose();}
  @override Widget build(BuildContext context)=>Scaffold(backgroundColor:Colors.black,
    appBar:AppBar(backgroundColor:Colors.black,foregroundColor:Colors.white,title:Text('${page+1} / ${widget.images.length}')),
    body:SafeArea(child:Column(children:[
      Expanded(child:PageView.builder(controller:controller,itemCount:widget.images.length,onPageChanged:(i)=>setState(()=>page=i),itemBuilder:(_,i)=>InteractiveViewer(minScale:1,maxScale:4,child:Center(child:GalleryPhoto(data:widget.images[i]))))),
      if(widget.images.length>1)SizedBox(height:84,child:ListView.separated(
        padding:const EdgeInsets.symmetric(horizontal:16,vertical:8),scrollDirection:Axis.horizontal,
        itemCount:widget.images.length,separatorBuilder:(_,__)=>const SizedBox(width:8),
        itemBuilder:(ctx,i)=>Semantics(button:true,selected:i==page,label:'Фото ${i+1}',child:InkWell(
          onTap:(){if(MediaQuery.disableAnimationsOf(context)){controller.jumpToPage(i);}else{controller.animateToPage(i,duration:const Duration(milliseconds:250),curve:Curves.easeOutCubic);}},
          child:AnimatedContainer(duration:cityDuration(context,180),width:68,padding:const EdgeInsets.all(3),
            decoration:BoxDecoration(borderRadius:BorderRadius.circular(12),border:Border.all(color:i==page?Colors.white:Colors.white30,width:i==page?2:1)),
            child:ClipRRect(borderRadius:BorderRadius.circular(8),child:GalleryPhoto(data:widget.images[i],fit:BoxFit.cover,thumbnail:true))),
        )),
      )),
      const Padding(padding:EdgeInsets.fromLTRB(12,8,12,14),child:Text('Свайп — следующее фото · Щипок — масштаб',textAlign:TextAlign.center,style:TextStyle(color:Colors.white60,fontSize:12))),
    ])),
  );
}
