import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/personal_service.dart';

void main(){
  test('daily suggestion is stable, order-independent and changes next day',(){
    final date=DateTime(2026,12,7);
    final first=PersonalService.dailyPick(['b','a','c','a'],date);
    expect(first,PersonalService.dailyPick(['c','b','a'],date));
    expect(first,isNot(PersonalService.dailyPick(['a','b','c'],DateTime(2026,12,8))));
    expect(PersonalService.dailyPick([],date),isNull);
  });
  test('monthly challenge counts only visited places in current month, not future dates',(){
    expect(PersonalService.monthlyPlaces({
      'a':'2026-12-01T12:00:00','b':'2026-11-30','c':'2026-12-07',
      'd':'2026-12-09','e':'2026-12-02','f':'invalid','g':'2026-12-32',
    },{'a','b','c','d','f','g'},DateTime(2026,12,7)),2);
  });
}
