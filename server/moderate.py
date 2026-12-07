"""Local administrator CLI. Run on the server host; no remote admin API."""
import argparse
from server import connect

def main():
    parser=argparse.ArgumentParser()
    parser.add_argument("--db",default="cityway-community.sqlite")
    sub=parser.add_subparsers(dest="command",required=True)
    sub.add_parser("reports")
    sub.add_parser("comment-reports")
    remove_comment=sub.add_parser("remove-comment")
    remove_comment.add_argument("id",type=int)
    remove=sub.add_parser("remove-post")
    remove.add_argument("id",type=int)
    args=parser.parse_args()
    db=connect(args.db)
    try:
        with db:
            if args.command=="reports":
                rows=db.execute("SELECT p.id,u.username,p.body,COUNT(r.user_id) AS reports FROM reports r JOIN posts p ON p.id=r.post_id JOIN users u ON u.id=p.user_id GROUP BY p.id ORDER BY reports DESC").fetchall()
                for row in rows: print(dict(row))
            elif args.command=="comment-reports":
                for row in db.execute("SELECT c.id,u.username,c.body,COUNT(r.user_id) AS reports FROM comment_reports r JOIN comments c ON c.id=r.comment_id JOIN users u ON u.id=c.user_id GROUP BY c.id ORDER BY reports DESC"): print(dict(row))
            elif args.command=="remove-comment":
                print("Removed:",db.execute("DELETE FROM comments WHERE id=?",(args.id,)).rowcount)
            elif args.command=="remove-post":
                print("Removed:",db.execute("DELETE FROM posts WHERE id=?",(args.id,)).rowcount)
    finally: db.close()
if __name__=="__main__": main()
