"""Extract named visitor-relevant OSM nodes/ways into the app's Overpass JSON shape.
Input must be an OSM PBF with referenced node locations. Never invent records.
"""
import argparse
import json
import math

BBOX=(43.05,76.62,43.46,77.22)
AMENITIES=set("restaurant cafe fast_food food_court ice_cream theatre cinema library arts_centre marketplace community_centre bank pharmacy clinic hospital university college school place_of_worship post_office fuel charging_station social_centre".split())
LEISURE=set("park garden sports_centre fitness_centre swimming_pool playground stadium pitch recreation_ground nature_reserve water_park".split())
TOURISM=set("museum gallery attraction viewpoint zoo theme_park hotel guest_house hostel artwork information".split())
TAGS=("name","name:ru","name:kk","amenity","leisure","tourism","shop","historic","craft","addr:street","addr:housenumber","opening_hours","cuisine")

def relevant(tags):
    return bool((tags.get("name:ru") or tags.get("name") or "").strip()) and (
        tags.get("amenity") in AMENITIES or tags.get("leisure") in LEISURE or tags.get("tourism") in TOURISM or
        any(tags.get(k) not in (None,"","no","vacant","closed") for k in ("shop","historic","craft"))
    )

def inside(lat,lon):
    south,west,north,east=BBOX
    return math.isfinite(lat) and math.isfinite(lon) and south<=lat<=north and west<=lon<=east

def rank(row):
    tags=row["tags"]
    # Prefer travel/food/cultural objects over administrative and routine services
    # when the source has more than the app's catalog capacity.
    important=(tags.get("amenity") in {"restaurant","cafe","fast_food","theatre","cinema","library","arts_centre","ice_cream","food_court"} or tags.get("leisure") in LEISURE or tags.get("tourism") in TOURISM or bool(tags.get("historic")))
    core=43.15<=row["lat"]<=43.36 and 76.78<=row["lon"]<=77.10
    return (not core,not important,(row["lat"]-43.25)**2+(row["lon"]-76.945)**2,row["type"],row["id"])

def main():
    import osmium
    parser=argparse.ArgumentParser()
    parser.add_argument("pbf");parser.add_argument("output")
    args=parser.parse_args()
    class Handler(osmium.SimpleHandler):
        def __init__(self):
            super().__init__();self.records={}
        def add(self,obj,kind,lat,lon,tags):
            if not inside(lat,lon):return
            self.records[(kind,obj.id)]={"type":kind,"id":obj.id,"lat":round(lat,7),"lon":round(lon,7),"tags":{k:tags[k] for k in TAGS if k in tags}}
        def node(self,n):
            tags=dict(n.tags)
            if relevant(tags) and n.location.valid():self.add(n,"node",n.location.lat,n.location.lon,tags)
        def way(self,w):
            tags=dict(w.tags)
            if not relevant(tags):return
            points=[(n.location.lat,n.location.lon) for n in w.nodes if n.location.valid()]
            if not points or len(points)!=len(w.nodes):return
            # Bounding box center matches the semantics of Overpass out center.
            lat=(min(p[0] for p in points)+max(p[0] for p in points))/2
            lon=(min(p[1] for p in points)+max(p[1] for p in points))/2
            self.add(w,"way",lat,lon,tags)
    h=Handler();h.apply_file(args.pbf,locations=True,idx="flex_mem")
    rows=sorted(h.records.values(),key=rank)
    if not rows:raise SystemExit("No named source records; bundled catalog left unchanged.")
    with open(args.output,"w",encoding="utf-8") as out:json.dump({"elements":rows},out,ensure_ascii=False)
    print(f"Extracted {len(rows)} named OSM nodes and ways inside the Almaty area",flush=True)

if __name__=="__main__":main()
