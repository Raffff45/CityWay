import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/city_wallet.dart';

void main() {
  test('coins are awarded once per unique activity, including across restarts', () {
    final wallet=CityWallet();
    int collect(CityWallet w) => w.collect(onboarded:true,visits:['a','a'],
      reviews:[{'place':'a','photo':'photo'}],savedRoute:true,
      photoPlaces:['a','a'],achievements:['first-place']);
    expect(collect(wallet),320);
    expect(collect(wallet),0);
    final restored=CityWallet.decode(wallet.encode());
    expect(restored.balance,320);
    expect(collect(restored),0);
  });
  test('shop rejects insufficient balance and duplicate purchases', () {
    final wallet=CityWallet();
    final theme=cityRewards.first;
    expect(wallet.buy(theme),false);
    wallet.grant('test',200,'Test');
    expect(wallet.buy(theme),true);
    expect(wallet.balance,20);
    expect(wallet.theme,theme.id);
    expect(wallet.buy(theme),false);
    wallet.reset('theme');
    expect(wallet.theme,'violet');
    expect(wallet.equip(theme),true);
    expect(wallet.balance,20);
    final restored=CityWallet.decode(wallet.encode());
    expect(restored.theme,theme.id);
    expect(restored.owned.contains(theme.id),true);
  });
}
