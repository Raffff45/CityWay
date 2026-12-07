import json
import tempfile
import threading
import unittest
from pathlib import Path
from urllib.request import Request,urlopen
from urllib.error import HTTPError
from server import Server

class CommunityTests(unittest.TestCase):
    def test_two_users_review_and_ownership(self):
        with tempfile.TemporaryDirectory() as folder:
            server=Server(("127.0.0.1",0),str(Path(folder)/"test.sqlite"))
            thread=threading.Thread(target=server.serve_forever,daemon=True);thread.start()
            self.addCleanup(thread.join,2);self.addCleanup(server.server_close);self.addCleanup(server.shutdown)
            base=f"http://127.0.0.1:{server.server_port}"
            def req(path,method="GET",body=None,token=None):
                headers={"Content-Type":"application/json"}
                if token: headers["Authorization"]="Bearer "+token
                request=Request(base+path,data=json.dumps(body).encode() if body is not None else None,headers=headers,method=method)
                try:
                    with urlopen(request,timeout=5) as r: return r.status,json.load(r)
                except HTTPError as e:
                    with e: return e.code,json.load(e)
            a=req("/v1/register","POST",{"username":"alice","password":"securepass01"})[1]["token"]
            b=req("/v1/register","POST",{"username":"bobby","password":"securepass02"})[1]["token"]
            post={"place":"park","placeName":"Park","body":"Great","rating":5}
            self.assertEqual(req("/v1/posts","POST",post)[0],401)
            status,data=req("/v1/posts","POST",post,a); self.assertEqual(status,201); ident=data["id"]
            self.assertEqual(req("/v1/posts","POST",{**post,"rating":3},a)[0],200)
            self.assertEqual(req("/v1/posts","POST",{**post,"rating":5},b)[0],201)
            feed=req("/v1/feed?place=park")[1];self.assertEqual(feed["average"],4);self.assertEqual(feed["count"],2)
            self.assertEqual(req(f"/v1/posts/{ident}","DELETE",token=b)[0],403)
            self.assertEqual(req(f"/v1/posts/{ident}/report","POST",token=b)[0],200)
            self.assertEqual(req("/v1/profile","POST",{"displayName":"Alice A","bio":"Guide"},a)[0],200)
            self.assertEqual(req("/v1/profiles/alice")[1]["displayName"],"Alice A")
            self.assertEqual(req(f"/v1/posts/{ident}/like","POST",{"liked":True},b)[1]["likes"],1)
            self.assertEqual(req(f"/v1/posts/{ident}/like","POST",{"liked":True},b)[1]["likes"],1)
            liked=req("/v1/feed?author=alice",token=b)[1]["posts"][0]
            self.assertEqual(liked["liked"],1)
            self.assertEqual(liked["displayName"],"Alice A")
            self.assertEqual(req(f"/v1/posts/{ident}/like","POST",{"liked":False},b)[1]["likes"],0)
            self.assertEqual(req(f"/v1/posts/{ident}/comments","POST",{"body":"Nice"},b)[0],201)
            comment=req(f"/v1/posts/{ident}/comments")[1]["comments"][0]["id"]
            self.assertEqual(req(f"/v1/comments/{comment}","DELETE",token=a)[0],403)
            self.assertEqual(req(f"/v1/comments/{comment}/report","POST",token=a)[0],200)
            self.assertEqual(req(f"/v1/comments/{comment}","DELETE",token=b)[0],200)
            self.assertEqual(req(f"/v1/posts/{ident}/comments")[1]["comments"],[])
            self.assertEqual(req(f"/v1/posts/{ident}","DELETE",token=a)[0],200)
            self.assertEqual(req("/v1/feed?place=park")[1]["average"],5)
            self.assertEqual(req("/v1/logout","POST",token=b)[0],200)
            self.assertEqual(req("/v1/posts","POST",post,b)[0],401)
if __name__=="__main__": unittest.main()
