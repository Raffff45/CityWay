import 'package:latlong2/latlong.dart';
import 'guide_service.dart';

class PersonalSuggestion{
  final GuideOption place;
  final double score;
  final String reason;
  const PersonalSuggestion(this.place,this.score,this.reason);
}
class PersonalService{
  // A stable calendar-day selection independent of incoming catalog order.
  static String? dailyPick(Iterable<String> ids,DateTime now){
    final sorted=ids.toSet().toList()..sort();
    if(sorted.isEmpty)return null;
    final day=DateTime.utc(now.year,now.month,now.day).millisecondsSinceEpoch~/86400000;
    return sorted[day%sorted.length];
  }
  static int monthlyPlaces(Map<String,String> dates,Set<String> visited,DateTime now){
    final today=DateTime(now.year,now.month,now.day);
    var count=0;
    for(final id in visited){
      final raw=dates[id];
      if(raw==null)continue;
      final date=GuideConfig.validDate(raw.split('T').first);
      if(date==null)continue;
      final value=DateTime.parse(date);
      if(value.year==today.year&&value.month==today.month&&!value.isAfter(today))count++;
    }
    return count;
  }
  static List<PersonalSuggestion> recommend({required List<GuideOption> catalog,
    required Set<String> interests,required Map<String,double> ratings,LatLng? origin,int limit=6}){
    final affinity=<String,double>{for(final c in interests)c:4};
    for(final p in catalog){
      if(p.favorite)affinity[p.category]=(affinity[p.category]??0)+2;
      final rating=ratings[p.id];
      if(rating!=null&&rating.isFinite)affinity[p.category]=(affinity[p.category]??0)+(rating-3);
    }
    final ranked=<PersonalSuggestion>[];
    for(final p in catalog){
      if(p.visited)continue;
      final preference=(affinity[p.category]??0).clamp(-10,15).toDouble();
      final d=origin==null?null:const Distance(roundResult:false).distance(origin,p.point)/1000;
      final score=preference+(p.favorite?3:0)-(d??0)*.65;
      final reason=p.favorite?'В вашем избранном':interests.contains(p.category)?'Ваши интересы · ${p.category}':preference>0?'Похоже на любимые места · ${p.category}':d!=null?'~${d.toStringAsFixed(1)} км по прямой':p.category;
      ranked.add(PersonalSuggestion(p,score,reason));
    }
    ranked.sort((a,b){final d=b.score.compareTo(a.score);return d==0?a.place.id.compareTo(b.place.id):d;});
    final selected=<PersonalSuggestion>[];
    final used=<String>{};
    for(final p in ranked){if(selected.length>=limit)break;if(used.add(p.place.category))selected.add(p);}
    for(final p in ranked){if(selected.length>=limit)break;if(!selected.contains(p))selected.add(p);}
    return selected;
  }
  static List<Map<String,dynamic>> upcoming(List<Map<String,dynamic>> routes,DateTime now){
    final today=DateTime(now.year,now.month,now.day);
    final result=routes.where((r){
      final date=GuideConfig.validDate(r['tripDate']);
      return date!=null&&!DateTime.parse(date).isBefore(today);
    }).toList();
    result.sort((a,b)=>a['tripDate'].toString().compareTo(b['tripDate'].toString()));
    return result;
  }
  static String dateLabel(Object? value,DateTime now){
    final date=GuideConfig.validDate(value);
    if(date==null)return 'Без даты';
    final d=DateTime.parse(date);
    final days=DateTime.utc(d.year,d.month,d.day).difference(DateTime.utc(now.year,now.month,now.day)).inDays;
    return days==0?'Сегодня':days==1?'Завтра':date;
  }
  static String _escape(String text)=>text.replaceAll(r'\',r'\\').replaceAll('\r\n','\n').replaceAll('\r','\n').replaceAll('\n',r'\n').replaceAll(',',r'\,').replaceAll(';',r'\;');
  static String _date(DateTime d)=>d.toIso8601String().split('T').first.replaceAll('-','');
  static String calendar({required String name,required String date,required List<String> places,required DateTime now}){
    final valid=GuideConfig.validDate(date);
    if(valid==null)throw const FormatException('Invalid calendar date');
    final start=DateTime.parse(valid);
    final end=DateTime(start.year,start.month,start.day+1);
    final stamp=now.toUtc().toIso8601String().split('.').first.replaceAll('-','').replaceAll(':','');
    return [
      'BEGIN:VCALENDAR','VERSION:2.0','PRODID:-//CityWay//Guide//RU','CALSCALE:GREGORIAN',
      'BEGIN:VEVENT','UID:${now.microsecondsSinceEpoch}@cityway.local','DTSTAMP:${stamp}Z',
      'DTSTART;VALUE=DATE:${_date(start)}','DTEND;VALUE=DATE:${_date(end)}',
      'SUMMARY:${_escape(name)}','DESCRIPTION:${_escape(places.join(' → '))}',
      'BEGIN:VALARM','ACTION:DISPLAY','TRIGGER:-P1D','DESCRIPTION:Запланированная прогулка CityWay','END:VALARM',
      'END:VEVENT','END:VCALENDAR','',
    ].join('\r\n');
  }
}
