part of 'transit_service.dart';

class _GraphStop {
  final BusLine line;
  final int index;
  final int next;
  const _GraphStop(this.line,this.index,this.next);
  BusStop get stop=>line.stops[index];
}
class _GraphLabel {
  final int vertex,vehicles;
  final double minutes,distance,score;
  final List<_Ride> rides;
  const _GraphLabel(this.vertex,this.vehicles,this.minutes,this.distance,this.score,this.rides);
}
class _GraphHeap {
  final _items=<_GraphLabel>[];
  bool get isNotEmpty=>_items.isNotEmpty;
  bool _less(_GraphLabel a,_GraphLabel b){
    if(a.score!=b.score)return a.score<b.score;
    if(a.minutes!=b.minutes)return a.minutes<b.minutes;
    if(a.vehicles!=b.vehicles)return a.vehicles<b.vehicles;
    return a.vertex<b.vertex;
  }
  void add(_GraphLabel value){
    _items.add(value);
    var i=_items.length-1;
    while(i>0){
      final p=(i-1)~/2;
      if(!_less(_items[i],_items[p]))break;
      final tmp=_items[p];_items[p]=_items[i];_items[i]=tmp;i=p;
    }
  }
  _GraphLabel removeFirst(){
    final result=_items.first;
    final last=_items.removeLast();
    if(_items.isEmpty)return result;
    _items[0]=last;
    var i=0;
    while(true){
      final left=2*i+1;
      if(left>=_items.length)break;
      final right=left+1;
      final child=right<_items.length&&_less(_items[right],_items[left])?right:left;
      if(!_less(_items[child],_items[i]))break;
      final tmp=_items[child];_items[child]=_items[i];_items[i]=tmp;i=child;
    }
    return result;
  }
}

class _TransitGraph {
  final vertices=<_GraphStop>[];
  final _boards=<(int,int),List<int>>{};
  final _transfers=<int,List<({int board,double km})>>{};
  final Map<BusLine,List<double>> prefix;
  _TransitGraph(List<BusLine> lines,this.prefix){
    for(final line in lines){
      final offset=vertices.length;
      for(var i=0;i<line.stops.length;i++){
        final next=i+1<line.stops.length?offset+i+1:-1;
        vertices.add(_GraphStop(line,i,next));
        if(next>=0&&line.stops[i].canBoard){
          (_boards[_cell(line.stops[i].point)]??=[]).add(offset+i);
        }
      }
    }
  }
  (int,int) _cell(LatLng p)=>((p.latitude*400).floor(),(p.longitude*300).floor());
  double _walk(double km)=>km*1.25/4.5*60;
  double _edge(_GraphStop v)=>prefix[v.line]![v.index+1]-prefix[v.line]![v.index];
  List<({int board,double km})> _nearTransfers(int vertex){
    return _transfers.putIfAbsent(vertex,(){
      final current=vertices[vertex];
      final cell=_cell(current.stop.point);
      final result=<({int board,double km})>[];
      for(var x=-2;x<=2;x++){
        for(var y=-2;y<=2;y++){
          for(final i in _boards[(cell.$1+x,cell.$2+y)]??const <int>[]){
            final next=vertices[i];
            // Do not switch into a disconnected piece of the same service.
            if(TransitService._lineKey(current.line)==TransitService._lineKey(next.line))continue;
            final d=TransitService.km(current.stop.point,next.stop.point);
            if(d<=.45)result.add((board:i,km:d));
          }
        }
      }
      return result;
    });
  }
  ({List<_Ride> rides,double minutes})? solve(LatLng start,LatLng target,{
    required double distanceWeight,required String? firstLineKey,required int maxVehicles,
  }){
    if(maxVehicles<1||distanceWeight<0)throw ArgumentError('Invalid transit search cost');
    final heap=_GraphHeap();
    final labels=<(int,int),_GraphLabel>{};
    double score(double minutes,double distance,int vehicles)=>minutes+distanceWeight*distance+(vehicles-1)*4;
    void offer(int vertex,int vehicles,double minutes,double distance,List<_Ride> rides){
      final cost=score(minutes,distance,vehicles);
      final key=(vertex,vehicles);
      final old=labels[key];
      if(old!=null&&(old.score<cost-1e-8||((old.score-cost).abs()<1e-8&&old.minutes<=minutes)))return;
      final label=_GraphLabel(vertex,vehicles,minutes,distance,cost,rides);
      labels[key]=label;heap.add(label);
    }
    // Boarding traverses at least one actual directed edge, so a zero-stop
    // ride cannot masquerade as a transport trip.
    for(var i=0;i<vertices.length;i++){
      final v=vertices[i];
      if(v.next<0||!v.stop.canBoard)continue;
      if(firstLineKey!=null&&TransitService._lineKey(v.line)!=firstLineKey)continue;
      final d=TransitService.km(start,v.stop.point);
      if(d>1.6)continue;
      final edge=_edge(v);
      offer(v.next,1,_walk(d)+v.line.kind.wait+edge/v.line.kind.speed*60,
        d*1.25+edge,[_Ride(v.line,v.index,v.index+1)]);
    }
    _GraphLabel? best;
    var bestScore=double.infinity,bestMinutes=double.infinity;
    while(heap.isNotEmpty){
      final label=heap.removeFirst();
      if(!identical(labels[(label.vertex,label.vehicles)],label))continue;
      if(label.score>bestScore+1e-8)break;
      final v=vertices[label.vertex];
      if(v.stop.canExit){
        final d=TransitService.km(v.stop.point,target);
        if(d<=1.6){
          final minutes=label.minutes+_walk(d);
          final cost=score(minutes,label.distance+d*1.25,label.vehicles);
          if(cost<bestScore-1e-8||((cost-bestScore).abs()<1e-8&&minutes<bestMinutes)){
            best=label;bestScore=cost;bestMinutes=minutes;
          }
        }
        if(label.vehicles<maxVehicles){
          for(final transfer in _nearTransfers(label.vertex)){
            final b=vertices[transfer.board];
            final edge=_edge(b);
            offer(b.next,label.vehicles+1,
              label.minutes+_walk(transfer.km)+b.line.kind.wait+edge/b.line.kind.speed*60,
              label.distance+transfer.km*1.25+edge,
              [...label.rides,_Ride(b.line,b.index,b.index+1)]);
          }
        }
      }
      if(v.next>=0){
        final edge=_edge(v);
        final previous=label.rides.last;
        offer(v.next,label.vehicles,label.minutes+edge/v.line.kind.speed*60,
          label.distance+edge,[...label.rides.take(label.rides.length-1),_Ride(v.line,previous.from,v.index+1)]);
      }
    }
    return best==null?null:(rides:best.rides,minutes:bestMinutes);
  }
}
