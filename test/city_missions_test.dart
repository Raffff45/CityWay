import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/city_wallet.dart';

void main(){
  test('check-in is once per day and seventh consecutive day gives bonus',(){
    final w=CityWallet();
    for(var i=1;i<=7;i++){
      final date=DateTime(2026,12,i);
      expect(w.checkIn(date),i==7?90:15);
      expect(w.checkIn(date),0);
      expect(w.streak(date),i);
    }
    final restored=CityWallet.decode(w.encode());
    expect(restored.balance,180);
    expect(restored.streak(DateTime(2026,12,8)),7);
    expect(restored.streak(DateTime(2026,12,9)),0);
    expect(restored.checkIn(DateTime(2026,12,9)),15);
    expect(restored.streak(DateTime(2026,12,9)),1);
  });

  test('missions count new actions only, reset by calendar day, persist claims',(){
    final w=CityWallet();
    final date=DateTime(2026,12,7);
    int collect(CityWallet wallet, List<String> ids,DateTime? when)=>wallet.collect(
      onboarded:false,visits:ids,reviews:[],savedRoute:false,
      photoPlaces:[],achievements:[],activityDate:when);
    final m=cityMissions.first;
    expect(collect(w,['old'],null),40);
    expect(w.missionDone(m,date),false);
    expect(collect(w,['old'],date),0);
    expect(w.claimMission(m,date),0);
    expect(collect(w,['old','new'],date),40);
    expect(w.missionDone(m,date),true);
    expect(w.claimMission(m,date),20);
    expect(w.claimMission(m,date),0);
    final restored=CityWallet.decode(w.encode());
    final tomorrow=DateTime(2026,12,8);
    expect(restored.missionClaimed(m,date),true);
    expect(restored.missionDone(m,tomorrow),false);
    expect(collect(restored,['new'],tomorrow),0);
    expect(restored.claimMission(m,tomorrow),0);
    expect(collect(restored,['third'],tomorrow),40);
    expect(restored.claimMission(m,tomorrow),20);
  });
}
