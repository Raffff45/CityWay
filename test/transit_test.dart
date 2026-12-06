import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:cityway/transit_service.dart';
import 'package:cityway/route_service.dart';
void main(){
  const a=LatLng(43.25,76.90),b=LatLng(43.25,76.92),c=LatLng(43.25,76.94);
  test('short stop distances are not rounded to zero',(){
    final d=TransitService.km(a,const LatLng(43.25,76.901));
    expect(d,greaterThan(.05));
    expect(d,lessThan(.15));
  });
  test('all directions evaluated and full alternative trips are available',(){
    const origin=LatLng(43.25,76.899);
    const destination=LatLng(43.25,76.941);
    const lines=[
      BusLine('120','Long',[BusStop('A',a),BusStop('Detour',LatLng(43.26,76.92)),BusStop('C',c)]),
      BusLine('4','Direct',[BusStop('A',a),BusStop('C',c)]),
      BusLine('6','Alternative',[BusStop('Different A',LatLng(43.2503,76.90)),BusStop('Different C',LatLng(43.2503,76.94))]),
    ];
    final result=TransitService.buildOptions(origin,[destination],lines);
    expect(result.stages.first.meters,greaterThan(50));
    expect(result.stages.where((s)=>s.ride!=null).first.ride!.ref,'4');
    expect(result.alternatives,isNotEmpty);
    expect(result.alternatives.any((r)=>r.stages.any((s)=>s.ride?.ref=='6')),isTrue);
  });
  test('four distinct direct lines yield three full alternatives',(){
    const lines=[
      BusLine('120','First',[BusStop('A',a),BusStop('C',c)]),
      BusLine('4','Second',[BusStop('A',a),BusStop('C',c)]),
      BusLine('6','Third',[BusStop('A',a),BusStop('C',c)]),
      BusLine('32','Fourth',[BusStop('A',a),BusStop('C',c)]),
    ];
    final result=TransitService.buildOptions(a,[c],lines);
    expect(result.alternatives.length,3);
    final routes=[result,...result.alternatives];
    expect(routes.map((r)=>r.stages.firstWhere((s)=>s.ride!=null).ride!.ref).toSet(),{'120','4','6','32'});
    final reversed=TransitService.buildOptions(a,[c],lines.reversed.toList());
    expect(reversed.stages.firstWhere((s)=>s.ride!=null).ride!.ref,result.stages.firstWhere((s)=>s.ride!=null).ride!.ref);
  });
  test('different close stops are not merged simply because names match',(){
    final raw=jsonEncode({'elements':[
      {'type':'relation','id':20,'tags':{'type':'route','route':'bus','ref':'7'},'members':[{'type':'node','ref':1,'role':'stop'},{'type':'node','ref':2,'role':'stop'},{'type':'node','ref':3,'role':'stop'}]},
      {'type':'node','id':1,'lat':43.25,'lon':76.90,'tags':{'name':'Парк'}},
      {'type':'node','id':2,'lat':43.25,'lon':76.9004,'tags':{'name':'Парк'}},
      {'type':'node','id':3,'lat':43.25,'lon':76.94,'tags':{'name':'Музей'}},
    ]});
    expect(TransitService.parse(raw).single.stops.length,3);
  });
  test('distance and time summary are consistent with stages',(){
    const lines=[BusLine('4','Bus',[BusStop('A',a),BusStop('C',c)])];
    final route=TransitService.buildFromLines(const LatLng(43.25,76.899),[const LatLng(43.25,76.941)],lines);
    expect(route.km*1000,closeTo(route.stages.fold<double>(0,(n,s)=>n+s.meters),.0001));
    expect(route.seconds/60,closeTo(route.stages.fold<double>(0,(n,s)=>n+s.minutes),.0001));
  });
  test('metro and trolleybus transfer',(){
    const lines=[
      BusLine('A','Metro',[BusStop('A',a),BusStop('B',b)],kind:TransitKind.metro),
      BusLine('1','Trolley',[BusStop('B',b),BusStop('C',c)],kind:TransitKind.trolleybus),
    ];
    final route=TransitService.buildFromLines(a,[c],lines);
    expect(route.instructions.any((v)=>v.contains('Метро')),isTrue);
    expect(route.instructions.any((v)=>v.contains('Троллейбус')),isTrue);
    expect(route.schematic,isTrue);
  });
  test('direction cannot be reversed',(){
    const lines=[BusLine('1','Bus',[BusStop('A',a),BusStop('B',b)])];
    expect(()=>TransitService.buildFromLines(b,[a],lines),throwsException);
  });
  test('journey stages and only forward alternatives with matching stops',(){
    const start=LatLng(43.25,76.899),end=LatLng(43.25,76.941);
    const lines=[
      BusLine('120','First',[BusStop('Скрябина',a),BusStop('Промежуточная',b),BusStop('Алтынсарина',c)]),
      BusLine('4','Second',[BusStop('Скрябина',a),BusStop('Алтынсарина',c)]),
      BusLine('6','Reverse',[BusStop('Алтынсарина',c),BusStop('Скрябина',a)]),
    ];
    final route=TransitService.buildFromLines(start,[end],lines,destinationNames:['Музей']);
    final ride=route.stages.where((s)=>s.kind==JourneyKind.bus).single;
    expect(ride.from,'Скрябина');
    expect(ride.to,'Алтынсарина');
    expect({ride.ride!.ref,...ride.alternatives.map((o)=>o.ref)},{'120','4'});
    expect(ride.ride!.stops.first.name,'Скрябина');
    expect(ride.alternatives.single.stops.last.name,'Алтынсарина');
    expect(route.stages.first.kind,JourneyKind.walk);
    expect(route.stages.last.kind,JourneyKind.arrival);
    expect(route.stages.last.to,'Музей');
  });
  test('route master supplies number and direction count is distinct',(){
    final json=jsonEncode({'elements':[
      {'type':'relation','id':10,'tags':{'type':'route_master','route_master':'bus','ref':'42'},'members':[{'type':'relation','ref':11},{'type':'relation','ref':12}]},
      {'type':'relation','id':11,'tags':{'type':'route','route':'bus'},'members':[{'type':'node','ref':1,'role':''},{'type':'node','ref':2,'role':'stop'}]},
      {'type':'relation','id':12,'tags':{'type':'route','route':'bus'},'members':[{'type':'node','ref':2,'role':'stop'},{'type':'node','ref':1,'role':''}]},
      {'type':'node','id':1,'lat':43.25,'lon':76.9,'tags':{'highway':'bus_stop','name':'A'}},
      {'type':'node','id':2,'lat':43.25,'lon':76.92,'tags':{'public_transport':'stop_position','name':'B'}},
    ]});
    final lines=TransitService.parse(json);
    expect(lines.length,2);
    expect(lines.every((l)=>l.ref=='42'),isTrue);
    expect(TransitService.routeCounts(lines)[TransitKind.bus],1);
    expect(lines.map((l)=>l.stops.first.name).toSet(),{'A','B'});
  });
  test('stop area fills missing name without replacing a named stop',(){
    final raw=jsonEncode({'elements':[
      {'type':'relation','id':100,'tags':{'type':'route','route':'bus','ref':'42'},'members':[{'type':'node','ref':1,'role':'stop'},{'type':'node','ref':2,'role':'stop'},{'type':'node','ref':3,'role':'stop'},{'type':'node','ref':4,'role':'stop'}]},
      {'type':'node','id':1,'lat':43.25,'lon':76.90,'tags':{'public_transport':'stop_position','name':' '}},
      {'type':'node','id':2,'lat':43.25,'lon':76.92,'tags':{'highway':'bus_stop','name:kk':'Алтынсарин'}},
      {'type':'node','id':3,'lat':43.25,'lon':76.94,'tags':{'public_transport':'stop_position'}},
      {'type':'node','id':4,'lat':43.25,'lon':76.96,'tags':{'public_transport':'stop_position'}},
      {'type':'node','id':5,'lat':43.25,'lon':76.9401,'tags':{'public_transport':'platform','name':'Парк'}},
      {'type':'relation','id':101,'tags':{'public_transport':'stop_area','name:ru':'Скрябина'},'members':[{'type':'node','ref':1,'role':'stop'}]},
      {'type':'relation','id':102,'tags':{'public_transport':'stop_area'},'members':[{'type':'node','ref':3,'role':'stop'},{'type':'node','ref':5,'role':'platform'}]},
    ]});
    final lines=TransitService.parse(raw);
    expect(lines.single.stops.map((s)=>s.name).toList(),['Скрябина','Алтынсарин','Парк',TransitService.unknownStopName]);
    expect(TransitService.stopNameCoverage(lines),(total:4,unnamed:1));
  });
  test('disconnected stop sequences cannot create fictitious ride edges',(){
    const x=LatLng(43.25,77.04),y=LatLng(43.25,77.05);
    const line=BusLine('120','Broken',[BusStop('A',a),BusStop('B',b),BusStop('C',x),BusStop('D',y)]);
    final pieces=TransitService.splitGaps(line);
    expect(pieces.length,2);
    expect(pieces.every((l)=>l.partial),isTrue);
    expect(pieces.first.stops.last.name,'B');
    expect(pieces.last.stops.first.name,'C');
    expect(()=>TransitService.buildFromLines(a,[y],pieces),throwsException);
  });
  test('single direction legacy stop roles are recognized',(){
    final raw=jsonEncode({'elements':[
      {'type':'relation','id':20,'tags':{'type':'route','route':'bus','ref':'4'},'members':[{'type':'node','ref':1,'role':'forward_stop'},{'type':'node','ref':2,'role':'forward:platform'},{'type':'node','ref':3,'role':'bus_stop'}]},
      {'type':'node','id':1,'lat':43.25,'lon':76.9,'tags':{'name':'A'}},
      {'type':'node','id':2,'lat':43.25,'lon':76.92,'tags':{'name':'B'}},
      {'type':'node','id':3,'lat':43.25,'lon':76.94,'tags':{'name':'C'}},
    ]});
    expect(TransitService.parse(raw).single.stops.map((s)=>s.name).toList(),['A','B','C']);
  });
  test('three vehicles connect a trip requiring two transfers',(){
    const p1=LatLng(43.25,76.90),p2=LatLng(43.25,76.93),p3=LatLng(43.25,76.96),p4=LatLng(43.25,76.99);
    const lines=[
      BusLine('1','First',[BusStop('A',p1),BusStop('B',p2)]),
      BusLine('2','Second',[BusStop('B',p2),BusStop('C',p3)]),
      BusLine('3','Third',[BusStop('C',p3),BusStop('D',p4)]),
    ];
    final route=TransitService.buildFromLines(p1,[p4],lines);
    expect(route.stages.where((s)=>s.ride!=null).map((s)=>s.ride!.ref),['1','2','3']);
    expect(route.seconds/60,closeTo(route.stages.fold<double>(0,(n,s)=>n+s.minutes),.0001));
  });
  test('mixed legacy relation retains only explicitly forward sequence',(){
    final raw=jsonEncode({'elements':[
      {'type':'relation','id':10,'tags':{'type':'route','route':'bus','ref':'9'},'members':[{'type':'node','ref':1,'role':'forward_stop'},{'type':'node','ref':4,'role':'backward_stop'},{'type':'node','ref':2,'role':'forward:stop'},{'type':'node','ref':3,'role':'forward_stop'}]},
      for(var i=1;i<=4;i++){'type':'node','id':i,'lat':43.25,'lon':76.89+i*.01,'tags':{'name':'Stop $i'}},
    ]});
    final line=TransitService.parse(raw).single;
    expect(line.partial,isTrue);
    expect(line.stops.map((s)=>s.name),['Stop 1','Stop 2','Stop 3']);
  });
  test('slower bus remains selectable when walking is faster',(){
    const lines=[BusLine('4','Detour',[BusStop('A',a),BusStop('Detour',LatLng(43.28,76.91)),BusStop('B',b)])];
    final route=TransitService.buildOptions(a,[b],lines,destinationNames:['Музей']);
    expect(route.stages.any((s)=>s.ride?.ref=='4'),isTrue);
    final walking=route.alternatives.singleWhere((r)=>r.stages.every((s)=>s.ride==null));
    expect(walking.seconds,lessThan(route.seconds));
    expect(walking.stages.last.to,'Музей');
    expect(walking.schematic,isTrue);
  });
  test('short-distance option is independently optimized',(){
    const origin=LatLng(43.25,76.90),target=LatLng(43.25,76.96);
    const lines=[
      BusLine('50','Direct',[BusStop('A',origin),BusStop('B',target)],kind:TransitKind.bus),
      BusLine('A','Fast detour',[BusStop('A',origin),BusStop('Detour',LatLng(43.28,76.93)),BusStop('B',target)],kind:TransitKind.metro),
    ];
    final fastest=TransitService.buildFromLines(origin,[target],lines);
    final shorter=TransitService.buildFromLines(origin,[target],lines,distanceWeight:3);
    expect(shorter.km,lessThan(fastest.km));
    expect(shorter.seconds/60,closeTo(shorter.stages.fold<double>(0,(n,v)=>n+v.minutes),.0001));
    final options=TransitService.buildOptions(origin,[target],lines);
    expect(options.stages.any((s)=>s.ride?.ref=='50'),isTrue);
    expect(options.alternatives.any((v)=>v.stages.any((s)=>s.ride?.ref=='A')),isTrue);
  });
  test('diagnostic compares each first vehicle without changing normal choice',(){
    const lines=[
      BusLine('120','Long',[BusStop('A',a),BusStop('Detour',LatLng(43.26,76.92)),BusStop('C',c)]),
      BusLine('4','Direct',[BusStop('A',a),BusStop('C',c)]),
      BusLine('50','Disconnected',[BusStop('A',a),BusStop('Away',LatLng(43.29,76.90))]),
    ];
    final report=TransitService.debugReport(a,c,lines);
    expect(report,contains('bus/120'));
    expect(report,contains('bus/4'));
    expect(report,contains('bus/50'));
    expect(report.split('\n').firstWhere((line)=>line.startsWith('bus/50')),contains('NO_CONNECTED_TRIP'));
    expect(TransitService.buildFromLines(a,[c],lines).stages.firstWhere((s)=>s.ride!=null).ride!.ref,'4');
    expect(TransitService.buildFromLines(a,[c],lines,firstLineKey:'bus/120').stages.firstWhere((s)=>s.ride!=null).ride!.ref,'120');
  });
  test('graph respects entry-only and exit-only stops',(){
    const lines=[BusLine('7','Directed',[
      BusStop('A',a,canExit:false),
      BusStop('B',b,canBoard:false),
      BusStop('C',c),
    ])];
    final trip=TransitService.buildFromLines(a,[c],lines,maxVehicles:1);
    expect(trip.stages.firstWhere((s)=>s.ride!=null).ride!.stops.first.name,'A');
    expect(()=>TransitService.buildFromLines(b,[c],lines,firstLineKey:'bus/7'),throwsException);
  });
  test('graph limits transfers and reconstructs all three rides',(){
    const p=LatLng(43.25,76.96);
    const lines=[
      BusLine('1','A-B',[BusStop('A',a),BusStop('B',b)]),
      BusLine('2','B-C',[BusStop('B',b),BusStop('C',c)]),
      BusLine('3','C-D',[BusStop('C',c),BusStop('D',p)]),
    ];
    final route=TransitService.buildFromLines(a,[p],lines);
    expect(route.stages.where((s)=>s.ride!=null).map((s)=>s.ride!.ref),['1','2','3']);
    expect(()=>TransitService.buildFromLines(a,[p],lines,maxVehicles:1),throwsException);
  });
  test('station directory includes Kalkaman',(){
    expect(TransitService.metroStations.length,12);
    expect(TransitService.metroStations.last,'Калкаман');
  });
}
