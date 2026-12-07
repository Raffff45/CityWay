import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class CommunityPlace{
  final String id,name;
  const CommunityPlace(this.id,this.name);
}
class CommunityApi{
  final http.Client _client=http.Client();
  static const configuredUrl=String.fromEnvironment('CITYWAY_SOCIAL_URL');
  String? token,username;
  String _url=configuredUrl;
  String get url=>_url;
  bool get configured=>validUrl(_url);
  Future<void> loadUrl()async{
    final prefs=await SharedPreferences.getInstance();
    final saved=prefs.getString('cityway_community_url');
    if(saved!=null&&validUrl(saved)&&!signedIn)_url=saved;
  }
  Future<void> configure(String value)async{
    value=value.trim().replaceFirst(RegExp(r'/$'),'');
    if(!validUrl(value))throw const FormatException('Нужен HTTPS-адрес или локальный HTTP на 127.0.0.1');
    if(value!=_url){
      if(signedIn)await logout();
      final prefs=await SharedPreferences.getInstance();
      await prefs.setString('cityway_community_url',value);
      _url=value;
    }
  }
  bool get signedIn=>token!=null;
  static bool validUrl(String value){
    final uri=Uri.tryParse(value);
    return uri!=null&&uri.host.isNotEmpty&&uri.userInfo.isEmpty&&uri.query.isEmpty&&uri.fragment.isEmpty&&
      (uri.scheme=='https'||uri.scheme=='http'&&['localhost','127.0.0.1','::1'].contains(uri.host));
  }
  Future<Map<String,dynamic>> _request(String method,String path,{Map<String,dynamic>? body,Map<String,String>? query})async{
    if(!configured)throw StateError('Сервер сообщества не настроен');
    final uri=Uri.parse('${_url.replaceFirst(RegExp(r'/$'),'')}$path').replace(queryParameters:query);
    final request=http.Request(method,uri)..followRedirects=false;
    request.headers.addAll({'Accept':'application/json',if(token!=null)'Authorization':'Bearer $token'});
    if(body!=null){request.headers['Content-Type']='application/json';request.body=jsonEncode(body);}
    final response=await _client.send(request).timeout(const Duration(seconds:15));
    final result=await http.Response.fromStream(response).timeout(const Duration(seconds:15));
    final data=Map<String,dynamic>.from(jsonDecode(utf8.decode(result.bodyBytes)) as Map);
    if(result.statusCode==401){token=null;username=null;}
    if(result.statusCode<200||result.statusCode>=300)throw StateError(data['error']?.toString()??'HTTP ${result.statusCode}');
    return data;
  }
  Future<void> authenticate(String user,String password,{bool register=false})async{
    final r=await _request('POST',register?'/v1/register':'/v1/login',body:{'username':user,'password':password});
    token=r['token'] as String;username=r['username'] as String;
  }
  Future<void> logout()async{try{if(signedIn)await _request('POST','/v1/logout');}finally{token=null;username=null;}}
  Future<Map<String,dynamic>> feed({String? place,String? author,int? before})=>_request('GET','/v1/feed',query:{if(place!=null)'place':place,if(author!=null)'author':author,if(before!=null)'before':before.toString()});
  Future<Map<String,dynamic>> profile(String user)=>_request('GET','/v1/profiles/${Uri.encodeComponent(user)}');
  Future<void> updateProfile(String name,String bio)async{await _request('POST','/v1/profile',body:{'displayName':name,'bio':bio});}
  Future<void> like(int id,bool liked)async{await _request('POST','/v1/posts/$id/like',body:{'liked':liked});}
  Future<Map<String,dynamic>> comments(int id,{int? before})=>_request('GET','/v1/posts/$id/comments',query:{if(before!=null)'before':before.toString()});
  Future<void> comment(int id,String body)async{await _request('POST','/v1/posts/$id/comments',body:{'body':body});}
  Future<void> deleteComment(int id)async{await _request('DELETE','/v1/comments/$id');}
  Future<void> reportComment(int id)async{await _request('POST','/v1/comments/$id/report');}
  Future<void> publish(CommunityPlace place,String body,{int? rating,String? photo})async{
    await _request('POST','/v1/posts',body:{'place':place.id,'placeName':place.name,'body':body,'rating':rating,'photo':photo});
  }
  Future<void> delete(int id)async{await _request('DELETE','/v1/posts/$id');}
  Future<void> report(int id)async{await _request('POST','/v1/posts/$id/report');}
  void close()=>_client.close();
}
