import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/city_wallet.dart';
import 'package:cityway/city_shop.dart';
import 'package:cityway/city_theme.dart';

void main() {
  test('premium palettes recolor full surfaces in both brightness modes', () {
    for (final dark in [false,true]) {
      final standard=cityTheme(dark);
      final colors=<Color>{};
      for(final item in cityRewards.where((r)=>r.kind=='theme')){
        final premium=cityTheme(dark,accent:Color(item.color));
        expect(premium.scaffoldBackgroundColor,isNot(standard.scaffoldBackgroundColor));
        expect(premium.colorScheme.surface,isNot(standard.colorScheme.surface));
        expect(premium.navigationBarTheme.backgroundColor,premium.colorScheme.surface);
        expect(premium.colorScheme.primary,isNot(standard.colorScheme.primary));
        colors.add(premium.scaffoldBackgroundColor);
      }
      expect(colors.length,cityRewards.where((r)=>r.kind=='theme').length);
    }
  });

  testWidgets('try-on returns item even without coins and never mutates wallet', (tester) async {
    final wallet=CityWallet();
    final before=wallet.encode();
    CityReward? selected;
    var writes=0;
    await tester.pumpWidget(MaterialApp(home:Builder(builder:(context)=>Scaffold(
      body:TextButton(onPressed:()async{
        selected=await Navigator.of(context).push<CityReward>(MaterialPageRoute(
          builder:(_)=>CityShop(wallet:wallet,onChanged:()=>writes++)));
      },child:const Text('Open shop')),
    ))));
    await tester.tap(find.text('Open shop'));
    await tester.pumpAndSettle();
    // The redesigned shop uses a scrollable, animated product grid.
    // Select the exact reward rather than an arbitrary matching label.
    final item=cityRewards.first;
    final first=find.byKey(ValueKey('try-on-${item.id}'));
    final list=find.byKey(const ValueKey('city-shop-list'));
    final scrollable=find.descendant(of:list,matching:find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(first,150,scrollable:scrollable);
    await tester.ensureVisible(first);
    await tester.pumpAndSettle();
    expect(first.hitTestable(),findsOneWidget);
    final buy=find.byKey(ValueKey('buy-${item.id}'));
    expect(tester.widget<FilledButton>(buy).onPressed,isNull);
    await tester.tap(first);
    await tester.pumpAndSettle();
    expect(selected,cityRewards.first);
    expect(wallet.encode(),before);
    expect(writes,0);
  });
}
