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
