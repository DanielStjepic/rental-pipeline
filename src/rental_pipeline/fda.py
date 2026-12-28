import datetime
import functools
import logging
import sys
import time
from typing import Any

import requests
from psycopg import Connection
from psycopg.rows import TupleRow
from psycopg.types.json import Jsonb

from rental_pipeline.db import count_rows, get_connection
from rental_pipeline.retry import run_with_retry
from rental_pipeline.sql_files import PROJECT_ROOT, read_sql

SILVER_STEP_FILE_PATH = PROJECT_ROOT / 'sql' / 'fda' / '02_merge_fda_silver.sql'



FDA_API_URL = 'https://api.fda.gov/drug/enforcement.json'

logger = logging.getLogger(__name__)

class TransientApiException(Exception):
    """The API had a temporary problem (429 or 5xx); safe to retry."""


def fetch_page(limit: int, skip: int, search: None | str = None) -> list[dict[str, Any]]:
    payload = {'limit': limit, 'skip': skip, 'search': search, 'sort': 'report_date:asc'}
    r = requests.get(FDA_API_URL, params=payload, timeout=5)
    if r.status_code == 429 or (r.status_code > 499 and r.status_code < 600):
        raise TransientApiException(r.status_code)   
    r.raise_for_status()
    data = r.json()
    return data['results']


def fetch_all_pages(limit: int, max_pages: int = 5, search: None | str = None) -> list[dict[str, Any]]:
    skip = 0
    records: list[dict[str, Any]] = []
    for _ in range(max_pages):
        try:
            page = run_with_retry(functools.partial(fetch_page, limit, skip, search), retry_on=(TransientApiException, requests.Timeout, requests.ConnectionError))
            records.extend(page)
        except requests.HTTPError as err:
            if err.response is None:    
                raise
            if err.response.status_code == 404:
                if len(records) == 0:
                    raise
                else:
                    break
            else:
                raise
        logger.info("Skip: %s, total on page: %s", skip,len(page))            
        skip += limit
        if len(page) < limit:
            break
        time.sleep(0.4)
    else:
        if records[0]['report_date'] == records[-1]['report_date']:
            raise RuntimeError(f"The report date {records[0]['report_date']} has more than {limit*max_pages} records")
        else:
            logger.info("The run has reached the %s record limit", limit*max_pages)
    return records




def insert_fda(records: list[dict[str, Any]], conn: Connection[TupleRow]) -> int:
    inserted = 0
    with conn.cursor() as curr:

        with curr.copy("COPY raw.fda_drug_enforcement (raw_data, recall_number) from STDIN") as copy:
            for record in records:
                copy.write_row( (Jsonb(record), record["recall_number"]))
                inserted += 1
    return inserted

def run_silver_step(conn: Connection[TupleRow]) -> None:
    with conn.cursor() as cur:
        query = read_sql(SILVER_STEP_FILE_PATH)
        cur.execute(query)

def count_open_rejects(conn: Connection[TupleRow]) -> None | int:
    with conn.cursor() as cur:
        query = "Select count(*) from silver.fda_drug_enforcement_rejected where resolved_at is null"
        result = cur.execute(query)
        row = result.fetchone()
        if row is None:
            raise RuntimeError("Count(*) from silver.fda_drug_enforcement_rejected where resolved_at is null returned an unexpected value")
        return row[0]
    return row[0]

def read_watermark_report_date(conn: Connection[TupleRow]) -> None | datetime.date:
    with conn.cursor() as cur:
        query = 'Select max(report_date) from silver.fda_drug_enforcement_candidates'
        result = cur.execute(query)
        row = result.fetchone()
        if row is None:
            raise RuntimeError("Select max(report_date) from silver.fda_drug_enforcement_candidates returned an unexpected value")
        return row[0]
        




def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s | %(levelname)s %(name)s | %(message)s")
    limit = 100
    if len(sys.argv) == 2:
        date = datetime.datetime.strptime(sys.argv[1], '%Y%m%d')
        search_filter: str | None = f'report_date:[{date.strftime('%Y%m%d')} TO 20991231]'
        logger.info('Command line report date used: %s', date.strftime('%Y%m%d'))
    else:
        with get_connection() as conn:
            watermark_date_raw = read_watermark_report_date(conn)
        if watermark_date_raw is not None:
            search_filter = f'report_date:[{watermark_date_raw.strftime("%Y%m%d")} TO 20991231]'
            logger.info('Watermark report date used: %s', watermark_date_raw.strftime("%Y%m%d"))
        else:
            search_filter = None
            logger.info('Full load, no date used')
       
    records = fetch_all_pages(limit, search = search_filter, max_pages=50)
    logger.info("Fetched records: %s", len(records))
    with get_connection() as conn:       
        rows = insert_fda(records, conn)
    logger.info("Inserted rows: %s", rows)
    #silver step
    with get_connection() as conn:
        rows_before = count_rows(conn, 'silver.fda_drug_enforcement_rejected')
        run_silver_step(conn)
        current_open = count_open_rejects(conn)
        rows_after = count_rows(conn, 'silver.fda_drug_enforcement_rejected')
       
    logger.info("New rejected rows: %s", rows_after - rows_before)
    logger.info("Unresolved rejects: %s.", current_open)
        

    


if __name__ == "__main__":
    main()

  
