"""Adds one account per role to a local courierflow-api, for the live tests.

Run from a checkout of courierflow-api, with its environment active:

    LIVE_TEST_PASSWORD=... PYTHONPATH=. python path/to/seed_live_api.py

The API's own seed script creates `@courierflow.local` accounts. Its login
endpoint rejects that reserved domain, so those accounts cannot sign in.
"""

import os

from app.core.config import get_settings
from app.core.security import hash_password
from app.db.models import User, UserRole
from app.db.session import get_session_factory
from sqlalchemy import select


def main() -> None:
    if get_settings().app_env not in {"development", "test"}:
        raise SystemExit("Refusing to add test accounts outside development.")
    password = os.environ["LIVE_TEST_PASSWORD"]
    with get_session_factory()() as db:
        for role in UserRole:
            email = f"{role.value}@example.com"
            if db.scalar(select(User).where(User.email == email)) is None:
                db.add(
                    User(
                        email=email,
                        full_name=f"Demo {role.value.title()}",
                        password_hash=hash_password(password),
                        role=role,
                    )
                )
        db.commit()


if __name__ == "__main__":
    main()
