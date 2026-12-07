import 'dart:convert';
import 'package:flutter/material.dart';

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
    if(images.isNotEmpty)AspectRatio(aspectRatio:4/3,child:ClipRRect(borderRadius:BorderRadius.circular(16),child:InkWell(onTap:()=>open(context,0),child:GalleryPhoto(data:images.first,fit:BoxFit.cover)))),
    if(images.length>1)...[
      const SizedBox(height:8),
      SizedBox(height:78,child:ListView.separated(scrollDirection:Axis.horizontal,itemCount:images.length,separatorBuilder:(_,__)=>const SizedBox(width:8),itemBuilder:(ctx,i)=>InkWell(onTap:()=>open(context,i),child:ClipRRect(borderRadius:BorderRadius.circular(8),child:GalleryPhoto(data:images[i],width:78,height:78,fit:BoxFit.cover,thumbnail:true))))),
    ],
    const SizedBox(height:6),Text('${images.length} фото · нажмите для просмотра',style:Theme.of(context).textTheme.bodySmall),
  ]);
  void open(BuildContext context,int index)=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>_FullAlbum(images:images,index:index)));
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
    body:PageView.builder(controller:controller,itemCount:widget.images.length,onPageChanged:(i)=>setState(()=>page=i),itemBuilder:(_,i)=>InteractiveViewer(minScale:1,maxScale:4,child:Center(child:GalleryPhoto(data:widget.images[i])))),
  );
}
