import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/city_wallet.dart';
import 'package:cityway/city_passport.dart';

void main(){
  test('passport stamps derive from unique earned visits and survive reload',(){
    final w=CityWallet();
    final stamp=cityStamps.first;
    expect(passportCount(w.claimed),0);
    w.collect(onboarded:false,visits:[stamp.id],reviews:[],savedRoute:false,photoPlaces:[],achievements:[]);
    expect(stampEarned(stamp,w.claimed),true);
    expect(passportPending(w.claimed),1);
    expect(w.grant(stampRewardId(stamp),stamp.coins,stamp.name),stamp.coins);
    expect(w.grant(stampRewardId(stamp),stamp.coins,stamp.name),0);
    final restored=CityWallet.decode(w.encode());
    expect(passportCount(restored.claimed),1);
    expect(passportPending(restored.claimed),0);
  });
  test('collection completion requires every stamp and reward is unique',(){
    final w=CityWallet();
    final c=passportCollections.first;
    final ids=c.stamps.map((s)=>s.id).toList();
    w.collect(onboarded:false,visits:ids.take(ids.length-1),reviews:[],savedRoute:false,photoPlaces:[],achievements:[]);
    expect(c.complete(w.claimed),false);
    w.collect(onboarded:false,visits:ids,reviews:[],savedRoute:false,photoPlaces:[],achievements:[]);
    expect(c.complete(w.claimed),true);
    expect(w.grant(c.claimId,c.coins,c.name),c.coins);
    expect(w.grant(c.claimId,c.coins,c.name),0);
  });
}
