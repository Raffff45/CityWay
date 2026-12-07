import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/city_wallet.dart';
import 'package:cityway/city_shop.dart';
import 'package:cityway/city_passport_screen.dart';
import 'package:cityway/city_passport.dart';
import 'package:cityway/city_missions.dart';
import 'package:cityway/city_theme.dart';

void main(){
  for(final width in [320.0,390.0]){
    for(final dark in [false,true]){
      testWidgets('Stitch collection screens fit width $width dark=$dark',(tester)async{
        tester.view.devicePixelRatio=1;
        tester.view.physicalSize=Size(width,844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final wallet=CityWallet();
        wallet.grant('visit:${cityStamps.first.id}',40,'Посещение');
        final before=wallet.encode();
        final screens=<Widget>[
          CityShop(wallet:wallet,onChanged:(){}),
          CityPassportScreen(wallet:wallet,name:'Путешественник Алматы',onChanged:(){}),
          CityMissionsScreen(wallet:wallet,onChanged:(){}),
        ];
        for(final screen in screens){
          await tester.pumpWidget(MaterialApp(theme:cityTheme(dark),home:screen));
          await tester.pumpAndSettle();
          expect(tester.takeException(),isNull);
          await tester.drag(find.byType(ListView).first,const Offset(0,-500));
          await tester.pumpAndSettle();
          expect(tester.takeException(),isNull);
        }
        expect(wallet.encode(),before);
      });
    }
  }
}
