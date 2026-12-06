import os

import psycopg
from dotenv import load_dotenv
from psycopg import Connection
from psycopg.rows import TupleRow

load_dotenv()
def get_connection() -> Connection[TupleRow]:
    return psycopg.connect(host=os.environ['PG_HOST'], port =os.environ['PG_PORT'], dbname=os.environ['PG_DBNAME'], user=os.environ['PG_USER'], password=os.environ['PG_PASSWORD'], connect_timeout = 3)




def count_rows(conn: Connection[TupleRow], table: str) -> int:
    with conn.cursor() as cur:
        query = psycopg.sql.SQL("Select count(*) from {}").format(psycopg.sql.Identifier(*table.split('.')))
        cur.execute(query)
        row = cur.fetchone()
        if row is None:
            raise RuntimeError(f"Count(*) from {table} returned an unexpected value")
        return row[0]
    
