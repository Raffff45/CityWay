"""CityWay community API. Python 3.11+, stdlib only. Serve behind HTTPS."""
import argparse
import base64
import hashlib
import hmac
import json
import os
import re
import secrets
import sqlite3
import threading
import time
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit, parse_qs

SCHEMA = """
CREATE TABLE IF NOT EXISTS users(id INTEGER PRIMARY KEY, username TEXT UNIQUE NOT NULL, salt BLOB NOT NULL, password BLOB NOT NULL);
CREATE TABLE IF NOT EXISTS sessions(token TEXT PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE, expires INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS posts(id INTEGER PRIMARY KEY, user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE, place TEXT NOT NULL, place_name TEXT NOT NULL, body TEXT NOT NULL, rating INTEGER CHECK(rating BETWEEN 1 AND 5), photo TEXT, created TEXT NOT NULL);
CREATE UNIQUE INDEX IF NOT EXISTS one_review ON posts(user_id,place) WHERE rating IS NOT NULL;
CREATE TABLE IF NOT EXISTS reports(post_id INTEGER REFERENCES posts(id) ON DELETE CASCADE, user_id INTEGER REFERENCES users(id) ON DELETE CASCADE, created TEXT NOT NULL, PRIMARY KEY(post_id,user_id));
"""
def now():
    return datetime.now(timezone.utc).isoformat()
def digest(token):
    return hashlib.sha256(token.encode()).hexdigest()
def password_hash(password, salt):
    return hashlib.scrypt(password.encode(), salt=salt, n=16384, r=8, p=1)
def connect(path):
    db=sqlite3.connect(path, timeout=10)
    db.row_factory=sqlite3.Row
    db.execute("PRAGMA foreign_keys=ON")
    return db
class ApiError(Exception):
    def __init__(self,status,message): self.status=status; self.message=message
def validate_post(data):
    place=data.get("place"); name=data.get("placeName"); body=data.get("body")
    rating=data.get("rating"); photo=data.get("photo")
    if not isinstance(place,str) or not re.fullmatch(r"[A-Za-z0-9_/-]{1,120}",place):
        raise ApiError(400,"Некорректное место")
    if not isinstance(name,str) or not 1<=len(name.strip())<=200 or not isinstance(body,str) or not 1<=len(body.strip())<=500:
        raise ApiError(400,"Укажите место и текст от 1 до 500 символов")
    if rating is not None and (type(rating) is not int or not 1<=rating<=5):
        raise ApiError(400,"Оценка от 1 до 5")
    if photo is not None:
        try:
            if not isinstance(photo,str) or len(photo)>1000000: raise ValueError()
            raw=base64.b64decode(photo,validate=True)
            if not (raw.startswith(b'\xff\xd8\xff') or raw.startswith(b'\x89PNG\r\n\x1a\n')): raise ValueError()
        except (ValueError,TypeError):
            raise ApiError(400,"Допустимо фото JPEG или PNG до 750 КБ")
    return place,name.strip(),body.strip(),rating,photo
class Server(ThreadingHTTPServer):
    daemon_threads=True
    def __init__(self,address,db_path):
        self.db_path=db_path
        with connect(db_path) as db: db.executescript(SCHEMA)
        self.limits={}; self.limit_lock=threading.Lock()
        super().__init__(address,Handler)
    def rate(self,key,limit,window):
        t=time.monotonic()
        with self.limit_lock:
            if len(self.limits)>10000: self.limits={k:v for k,v in self.limits.items() if v[1]>t}
            count,end=self.limits.get(key,(0,t+window))
            if t>=end: count,end=0,t+window
            if count>=limit: raise ApiError(429,"Слишком много запросов. Попробуйте позже.")
            self.limits[key]=(count+1,end)
class Handler(BaseHTTPRequestHandler):
    server_version="CityWay/1"
    timeout=15
    def log_message(self,fmt,*args):
        # Never log tokens or request bodies.
        super().log_message(fmt,*args)
    def reply(self,status,data):
        raw=json.dumps(data,ensure_ascii=False,separators=(",",":")).encode()
        self.send_response(status)
        self.send_header("Content-Type","application/json; charset=utf-8")
        self.send_header("Content-Length",str(len(raw)))
        self.send_header("Cache-Control","no-store")
        self.send_header("X-Content-Type-Options","nosniff")
        self.end_headers()
        self.wfile.write(raw)
    def body(self):
        try:
            n=int(self.headers.get("Content-Length","0"))
            if not 0<n<=1050000: raise ApiError(400,"Некорректный размер запроса")
            value=json.loads(self.rfile.read(n))
            if not isinstance(value,dict): raise ValueError()
            return value
        except (ValueError,UnicodeError): raise ApiError(400,"Некорректный JSON")
    def user(self,db):
        auth=self.headers.get("Authorization","")
        if not auth.startswith("Bearer "): raise ApiError(401,"Войдите в аккаунт")
        row=db.execute("SELECT u.id,u.username FROM sessions s JOIN users u ON u.id=s.user_id WHERE s.token=? AND s.expires>?",(digest(auth[7:]),int(time.time()))).fetchone()
        if not row: raise ApiError(401,"Сессия завершена. Войдите снова.")
        return row
    def do_GET(self): self.handle_api("GET")
    def do_POST(self): self.handle_api("POST")
    def do_DELETE(self): self.handle_api("DELETE")
    def handle_api(self,method):
        db=None
        try:
            path=urlsplit(self.path); route=path.path
            self.server.rate(("all",self.client_address[0]),240,60)
            db=connect(self.server.db_path)
            with db:
                if method != "GET": db.execute("BEGIN IMMEDIATE")
                status,data=self.dispatch(db,method,route,parse_qs(path.query))
            self.reply(status,data)
        except ApiError as e: self.reply(e.status,{"error":e.message})
        except (BrokenPipeError,ConnectionResetError): pass
        except Exception:
            self.log_error("Internal API failure")
            self.reply(500,{"error":"Ошибка сервера"})
        finally:
            if db is not None: db.close()
    def dispatch(self,db,method,path,query):
        if method=="GET" and path=="/health": return 200,{"ok":True}
        if method=="POST" and path in ("/v1/register","/v1/login"):
            self.server.rate(("auth",self.client_address[0]),12,60)
            data=self.body(); user=data.get("username"); password=data.get("password")
            if not isinstance(user,str) or not re.fullmatch(r"[A-Za-z0-9_]{3,30}",user) or not isinstance(password,str) or not 10<=len(password)<=128:
                raise ApiError(400,"Логин: 3–30 латинских букв, цифр или _. Пароль: 10–128 символов.")
            user=user.lower()
            if path.endswith("register"):
                salt=secrets.token_bytes(16)
                try: uid=db.execute("INSERT INTO users(username,salt,password) VALUES(?,?,?)",(user,salt,password_hash(password,salt))).lastrowid
                except sqlite3.IntegrityError: raise ApiError(409,"Логин уже занят")
            else:
                row=db.execute("SELECT * FROM users WHERE username=?",(user,)).fetchone()
                candidate=password_hash(password,row["salt"] if row else b'\x00'*16)
                if row is None or not hmac.compare_digest(candidate,row["password"]): raise ApiError(401,"Неверный логин или пароль")
                uid=row["id"]
            token=secrets.token_urlsafe(32)
            db.execute("DELETE FROM sessions WHERE expires<=?",(int(time.time()),))
            db.execute("INSERT INTO sessions VALUES(?,?,?)",(digest(token),uid,int(time.time())+86400*7))
            return 200,{"token":token,"username":user}
        if method=="GET" and path=="/v1/feed":
            place=query.get("place",[None])[0]
            where="WHERE p.place=?" if place else ""; args=(place,) if place else ()
            rows=db.execute("SELECT p.id,u.username,p.place,p.place_name AS placeName,p.body,p.rating,p.photo,p.created FROM posts p JOIN users u ON u.id=p.user_id "+where+" ORDER BY p.id DESC LIMIT 20",args).fetchall()
            avg=db.execute("SELECT AVG(p.rating),COUNT(p.rating) FROM posts p "+where,args).fetchone()
            return 200,{"posts":[dict(r) for r in rows],"average":avg[0],"count":avg[1]}
        if method=="POST" and path=="/v1/logout":
            self.user(db); db.execute("DELETE FROM sessions WHERE token=?",(digest(self.headers["Authorization"][7:]),)); return 200,{"ok":True}
        if method=="POST" and path=="/v1/posts":
            user=self.user(db); self.server.rate(("post",user["id"]),12,60)
            place,name,body,rating,photo=validate_post(self.body())
            if rating is not None:
                existing=db.execute("SELECT id FROM posts WHERE user_id=? AND place=? AND rating IS NOT NULL",(user["id"],place)).fetchone()
                if existing:
                    db.execute("UPDATE posts SET place_name=?,body=?,rating=?,photo=?,created=? WHERE id=?",(name,body,rating,photo,now(),existing[0]))
                    return 200,{"id":existing[0]}
            ident=db.execute("INSERT INTO posts(user_id,place,place_name,body,rating,photo,created) VALUES(?,?,?,?,?,?,?)",(user["id"],place,name,body,rating,photo,now())).lastrowid
            return 201,{"id":ident}
        m=re.fullmatch(r"/v1/posts/([0-9]+)(/report)?",path)
        if m:
            user=self.user(db); ident=int(m[1])
            row=db.execute("SELECT user_id FROM posts WHERE id=?",(ident,)).fetchone()
            if not row: raise ApiError(404,"Публикация не найдена")
            if method=="DELETE" and not m[2]:
                if row[0]!=user["id"]: raise ApiError(403,"Нельзя удалить чужую публикацию")
                db.execute("DELETE FROM posts WHERE id=?",(ident,)); return 200,{"ok":True}
            if method=="POST" and m[2]:
                if row[0]==user["id"]: raise ApiError(400,"Нельзя пожаловаться на свою публикацию")
                self.server.rate(("report",user["id"]),10,60)
                db.execute("INSERT OR IGNORE INTO reports VALUES(?,?,?)",(ident,user["id"],now())); return 200,{"ok":True}
        raise ApiError(404,"Не найдено")
def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--host",default="127.0.0.1")
    parser.add_argument("--port",type=int,default=8765)
    parser.add_argument("--db",default="cityway-community.sqlite")
    args=parser.parse_args()
    if args.host not in ("127.0.0.1","localhost"): print("Use an HTTPS reverse proxy before exposing the service.")
    server=Server((args.host,args.port),args.db)
    print(f"CityWay community: http://{args.host}:{args.port}",flush=True)
    try: server.serve_forever()
    except KeyboardInterrupt: pass
    finally: server.server_close()
if __name__=="__main__": main()
