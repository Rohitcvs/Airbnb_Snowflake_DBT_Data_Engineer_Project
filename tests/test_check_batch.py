"""Runs the Snowpark check on Snowpark's local emulator, so no Snowflake account is needed."""

import inspect
import sys
from pathlib import Path

import pytest
from snowflake.snowpark import Session

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "snowpark"), str(ROOT / "scripts")]

from check_batch import check_batch, main
from render_procedure import SQL_FILE, render

TS = "2026-12-25 10:00:00"
HOST = {"HOST_ID": "1", "HOST_NAME": "Ann", "HOST_SINCE": "2020-01-01", "IS_SUPERHOST": "True",
        "RESPONSE_RATE": "90", "CREATED_AT": TS}  # fmt: skip
LISTING = {"LISTING_ID": "10", "HOST_ID": "1", "PRICE_PER_NIGHT": "84", "CREATED_AT": TS}
BOOKING = {"BOOKING_ID": "b1", "LISTING_ID": "10", "BOOKING_DATE": "2026-12-25", "NIGHTS_BOOKED": "3",
           "BOOKING_AMOUNT": "591", "CLEANING_FEE": "70", "SERVICE_FEE": "23", "CREATED_AT": TS}  # fmt: skip


@pytest.fixture(scope="module")
def session():
    with Session.builder.config("local_testing", True).create() as local:
        yield local


def run(session, entity, row):
    columns = [*row, "REJECT_REASON"]
    types = ", ".join(f"{c} string" for c in columns)
    session.create_dataframe([[*row.values(), None]], schema=types).write.save_as_table(
        f"BATCH_{entity}", mode="overwrite"
    )
    session.create_dataframe([[1]], schema=["HOST_ID"]).write.save_as_table("HOSTS", mode="overwrite")
    session.create_dataframe([[10]], schema=["LISTING_ID"]).write.save_as_table("LISTINGS", mode="overwrite")
    db, schema = session.get_current_database(), session.get_current_schema()
    where = f"{db}.{schema}".replace('"', "")
    count = check_batch(session, entity, where, where)
    reason = session.table(f"BATCH_{entity}").collect()[0]["REJECT_REASON"]
    assert count == (reason is not None)
    return reason


@pytest.mark.parametrize("entity,row", [("HOSTS", HOST), ("LISTINGS", LISTING), ("BOOKINGS", BOOKING)])
def test_good_row_passes(session, entity, row):
    assert run(session, entity, row) is None


@pytest.mark.parametrize(
    "entity,row,change,reason",
    [
        ("HOSTS", HOST, {"HOST_ID": None}, "missing HOST_ID"),
        ("HOSTS", HOST, {"HOST_ID": "abc"}, "bad HOST_ID"),
        ("HOSTS", HOST, {"RESPONSE_RATE": "140"}, "RESPONSE_RATE over 100"),
        ("HOSTS", HOST, {"HOST_SINCE": "soon"}, "bad HOST_SINCE"),
        ("LISTINGS", LISTING, {"PRICE_PER_NIGHT": "cheap"}, "bad PRICE_PER_NIGHT"),
        ("LISTINGS", LISTING, {"HOST_ID": "99"}, "unknown HOST_ID"),
        ("BOOKINGS", BOOKING, {"BOOKING_AMOUNT": "-5"}, "negative BOOKING_AMOUNT"),
        ("BOOKINGS", BOOKING, {"CREATED_AT": None}, "bad CREATED_AT"),
        ("BOOKINGS", BOOKING, {"LISTING_ID": None}, "unknown LISTING_ID"),
        ("BOOKINGS", BOOKING, {"LISTING_ID": "77"}, "unknown LISTING_ID"),
        ("BOOKINGS", BOOKING, {"BOOKING_ID": None, "LISTING_ID": "77"}, "missing BOOKING_ID"),
    ],
)
def test_bad_row_gets_one_reason(session, entity, row, change, reason):
    assert run(session, entity, row | change) == reason


def test_unknown_entity_is_refused(session):
    with pytest.raises(ValueError):
        check_batch(session, "GUESTS", "OPS", "STAGING")


def test_handler_takes_only_what_the_procedure_passes():
    parameters = inspect.signature(main).parameters
    assert list(parameters) == ["session", "entity"]


def test_deployed_sql_matches_the_python_file():
    assert SQL_FILE.read_text() == render()
