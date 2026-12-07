import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cityway/guide_service.dart';
import 'package:cityway/personal_service.dart';
import 'package:cityway/personal_files.dart';
import 'package:cityway/local_store.dart';

void main(){
  const p=LatLng(43.25,76.94);
  test('recommendations prefer interests and exclude visited places',(){
    final list=PersonalService.recommend(catalog:const [
      GuideOption('1','Cafe','Кофе',p),
      GuideOption('2','Park','Парки',p,visited:true),
      GuideOption('3','Museum','Культура',p),
    ],interests:{'Кофе'},ratings:{},origin:p);
    expect(list.first.place.id,'1');
    expect(list.map((v)=>v.place.id),isNot(contains('2')));
  });
  test('upcoming trips include today and ignore invalid dates',(){
    final routes=<Map<String,dynamic>>[
      {'tripDate':'2027-01-03'},{'tripDate':'2026-12-30'},{'tripDate':'2027-01-02'},{'tripDate':'2027-02-30'},
    ];
    expect(PersonalService.upcoming(routes,DateTime(2027,1,2,18)).map((r)=>r['tripDate']),['2027-01-02','2027-01-03']);
  });
  test('calendar event has an exclusive end date and escapes punctuation',(){
    final text=PersonalService.calendar(name:'Парк, музей',date:'2027-12-31',places:['А;Б'],now:DateTime.utc(2026,12,7));
    expect(text,contains('DTSTART;VALUE=DATE:20271231'));
    expect(text,contains('DTEND;VALUE=DATE:20280101'));
    expect(text,contains(r'SUMMARY:Парк\, музей'));
    expect(text,contains(r'А\;Б'));
  });
  test('invalid backup cannot replace user data',(){
    expect(()=>PersonalFiles.decodeBackup('{"format":"cityway-backup-v1","data":{}}'),throwsFormatException);
    expect(LocalStore.backupKeys,containsAll(['guide_config','trip_date','visit_dates','reviews']));
  });
}
