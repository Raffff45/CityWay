import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cityway/local_store.dart';
import 'package:cityway/personal_files.dart';

void main(){
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  late LocalStore store;
  var isOpen=false;
  setUp(()async{
    dir=await Directory.systemTemp.createTemp('cityway-store-test-');
    SharedPreferences.setMockInitialValues({
      'name':'Raf','onboarded':true,'dark':true,
      'favorites':['a'],'visited':['b'],'mode':'walking',
      'recent_places':['a'],'travel_budget':'9000',
      'guide_config':'{"hours":4}',
      'posts':'[{"place":"a","body":"Memory","author":"Raf"}]',
    });
    store=LocalStore.openAt('${dir.path}/cityway.sqlite',await SharedPreferences.getInstance());
    isOpen=true;
  });
  tearDown(()async{if(isOpen)store.close();isOpen=false;await dir.delete(recursive:true);});
  test('migration preserves personal settings, diary and recent places',(){
    expect(store.getString('name'),'Raf');
    expect(store.getBool('dark'),true);
    expect(store.getStringList('favorites'),['a']);
    expect(store.getStringList('recent_places'),['a']);
    expect(store.getString('travel_budget'),'9000');
    expect(store.getString('guide_config'),'{"hours":4}');
    expect(store.getString('posts'),contains('Memory'));
  });
  test('reopening never replaces new data with stale preferences',()async{
    store.save({'name':'New name','favorites':['c']});
    store.close();isOpen=false;
    store=LocalStore.openAt('${dir.path}/cityway.sqlite',await SharedPreferences.getInstance());
    isOpen=true;
    expect(store.getString('name'),'New name');
    expect(store.getStringList('favorites'),['c']);
    expect(store.getString('posts'),contains('Memory'));
  });
  test('malformed collection rolls back the entire transaction',(){
    expect(()=>store.save({'name':'Lost name','favorites':[Object()]}),throwsA(isA<Error>()));
    expect(store.getString('name'),'Raf');
    expect(store.getStringList('favorites'),['a']);
    expect(()=>store.save({'name':'Lost name','favorites':12}),throwsA(isA<TypeError>()));
    expect(store.getString('name'),'Raf');
    expect(store.getStringList('favorites'),['a']);
    store.save({'name':'Saved'});
    expect(store.getString('name'),'Saved');
  });
  test('incomplete backup cannot overwrite current profile',(){
    expect(()=>store.restoreSnapshot({'name':'Lost'}),throwsFormatException);
    expect(store.getString('name'),'Raf');
    expect(()=>PersonalFiles.decodeBackup('{"format":"cityway-backup-v1","data":{}}'),throwsFormatException);
  });
}
