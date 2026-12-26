"""Snowpark check that runs before anything is merged into STAGING.

It writes a REJECT_REASON on each bad row of OPS.BATCH_<ENTITY>. Rows without a reason are safe to merge.
Only UPDATE statements are used: DDL would commit the caller's transaction.
"""

from snowflake.snowpark import Session
from snowflake.snowpark.functions import col, lit, try_cast
from snowflake.snowpark.types import DateType, DecimalType, TimestampType

NUMBER = DecimalType(38, 4)

# key column, required numbers that can't be negative, dates, parent table and its key
RULES = {
    "HOSTS": ("HOST_ID", ["RESPONSE_RATE"], ["HOST_SINCE"], None),
    "LISTINGS": ("LISTING_ID", ["PRICE_PER_NIGHT"], [], ("HOSTS", "HOST_ID")),
    "BOOKINGS": (
        "BOOKING_ID",
        ["NIGHTS_BOOKED", "BOOKING_AMOUNT", "CLEANING_FEE", "SERVICE_FEE"],
        ["BOOKING_DATE"],
        ("LISTINGS", "LISTING_ID"),
    ),
}


def check_batch(session: Session, entity: str, ops: str, staging: str) -> int:
    """Flag the bad rows of one batch and return how many there are."""
    if entity not in RULES:
        raise ValueError(f"Unknown entity: {entity}")
    key, numbers, dates, parent = RULES[entity]
    batch = session.table(f"{ops}.BATCH_{entity}")

    def reject(condition, reason: str) -> None:
        # The first reason wins, so each bad row has exactly one.
        batch.update({"REJECT_REASON": lit(reason)}, col("REJECT_REASON").is_null() & condition)

    reject(col(key).is_null(), f"missing {key}")
    if entity != "BOOKINGS":  # booking ids are text (UUIDs), the others are numbers
        reject(try_cast(col(key), NUMBER).is_null(), f"bad {key}")
    reject(try_cast(col("CREATED_AT"), TimestampType()).is_null(), "bad CREATED_AT")
    for name in dates:
        reject(try_cast(col(name), DateType()).is_null(), f"bad {name}")
    for name in numbers:
        reject(try_cast(col(name), NUMBER).is_null(), f"bad {name}")
        reject(try_cast(col(name), NUMBER) < 0, f"negative {name}")
    if entity == "HOSTS":
        reject(try_cast(col("RESPONSE_RATE"), NUMBER) > 100, "RESPONSE_RATE over 100")
    if parent:
        table, parent_key = parent
        known = [str(row[0]) for row in session.table(f"{staging}.{table}").select(parent_key).collect()]
        reject(col(parent_key).is_null() | ~col(parent_key).in_(known or [""]), f"unknown {parent_key}")

    return batch.filter(col("REJECT_REASON").is_not_null()).count()


def main(session: Session, entity: str) -> int:
    """What Snowflake calls. A handler can't have optional arguments, so the real schemas are set here."""
    return check_batch(session, entity, "AIRBNB.OPS", "AIRBNB.STAGING")
