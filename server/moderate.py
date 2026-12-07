"""Local administrator CLI. Run on the server host; no remote admin API."""
import argparse
from server import connect

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--db",default="cityway-community.sqlite")
    sub=parser.add_subparsers(dest="command",required=True)
    sub.add_parser("reports")
    remove=sub.add_parser("remove-post")
    remove.add_argument("id",type=int)
    args=parser.parse_args()
    db=connect(args.db)
    try:
        with db:
            if args.command=="reports":
                rows=db.execute("SELECT p.id,u.username,p.body,COUNT(r.user_id) AS reports FROM reports r JOIN posts p ON p.id=r.post_id JOIN users u ON u.id=p.user_id GROUP BY p.id ORDER BY reports DESC").fetchall()
                for row in rows: print(dict(row))
            elif args.command=="remove-post":
                print("Removed:",db.execute("DELETE FROM posts WHERE id=?",(args.id,)).rowcount)
    finally: db.close()
if __name__=="__main__": main()
