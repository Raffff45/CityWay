import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/city_onboarding.dart';

void main(){
  testWidgets('returning user can skip without resetting name or interests',(tester)async{
    String? name;Set<String>? interests;
    await tester.pumpWidget(MaterialApp(home:CityOnboarding(returning:true,profileName:'Raf',placeCount:7527,initialInterests:const {'Парки'},onFinish:(n,i){name=n;interests=i;})));
    await tester.pumpAndSettle();
    expect(find.text('С возвращением, Raf!'),findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(name,'Raf');expect(interests,{'Парки'});
  });
  testWidgets('first launch leads to local profile and does not bypass name',(tester)async{
    String? name;
    await tester.pumpWidget(MaterialApp(home:CityOnboarding(onFinish:(n,i){name=n;})));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.pumpAndSettle();
    final input=find.byKey(const ValueKey('onboarding-name'));
    expect(input,findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('onboarding-next'))).onPressed,isNull);
    await tester.enterText(input,'Raf');await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-next')));await tester.pumpAndSettle();
    expect(name,'Raf');
  });
}
