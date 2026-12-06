import 'package:flutter_test/flutter_test.dart';
import 'package:cityway/aet_catalog.dart';
void main(){
  test('carrier HTML direction lists retain route type and stop order',(){
    const page='<section><span>№42</span><h2>A — B</h2><p>Автобус · Парк</p><h3>В сторону: B</h3><ol><li>A</li><li>Central</li><li>B</li></ol><h3>В сторону: A</h3><ol><li>B</li><li>Central</li><li>A</li></ol></section>';
    final directions=AetCatalog.parse(page);
    expect(directions.length,2);
    expect(directions.first.ref,'42');
    expect(directions.first.kind,'bus');
    expect(directions.first.stops,['A','Central','B']);
  });
  test('detail page uses route type and number from official link',(){
    const page='<h1>Автобус №43 в Алматы</h1><h3>В сторону: Бригадная к-сі</h3><ol><li>Парк</li><li>Музей</li></ol>';
    final links=AetCatalog.routeLinks('<a href="/ru/routes/bus-43/">43</a><a href="https://example.com/ru/routes/bus-4/">Other</a>');
    expect(links.length,1);
    final list=AetCatalog.parse(page,pageUrl:links.single);
    expect(list.single.ref,'43');
    expect(list.single.stops,['Парк','Музей']);
  });
  test('unique equal length anchored gap only',(){
    const forward=AetDirection('bus','42','West',['Парк','Музей','Вокзал']);
    const reverse=AetDirection('bus','42','East',['Вокзал','Другая','Парк']);
    expect(AetCatalog.fillNames(['Парк','?','Вокзал'],[forward,reverse],unknown:'?'),{1:'Музей'});
    expect(AetCatalog.fillNames(['?','Вокзал'],[forward],unknown:'?'),isEmpty);
    expect(AetCatalog.fillNames(['Парк','?','?','Вокзал'],[forward],unknown:'?'),isEmpty);
    const conflicting=AetDirection('bus','42','West',['Парк','Рынок','Вокзал']);
    expect(AetCatalog.fillNames(['Парк','?','Вокзал'],[forward,conflicting],unknown:'?'),isEmpty);
  });
}
