import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/travel_tools.dart';

void main(){
  test('expenses roundtrip and monthly totals',(){
    const a=TravelExpense(id:'1',date:'2026-12-07',note:'Кофе',amount:1200,category:0);
    const b=TravelExpense(id:'2',date:'2026-11-30',note:'Парк',amount:500,category:1);
    final decoded=TravelExpense.decode(TravelExpense.encode([a,b]));
    expect(TravelExpense.total(TravelExpense.forMonth(decoded,DateTime(2026,12,7))),1200);
    expect(TravelExpense.money(1234567),'1 234 567');
    expect(TravelExpense.readBudget(null),30000);
  });
  test('calendar month transition crosses year boundaries',(){
    expect(monthShift(DateTime(2026,12),1),DateTime(2027,1));
    expect(dayKey(DateTime(2026,12,7)),'2026-12-07');
  });
  test('malformed expense data rejected',(){
    expect(()=>TravelExpense.validate('[{"id":"a","date":"2026-12-01","note":"","amount":-1,"category":0}]'),throwsFormatException);
  });
}
