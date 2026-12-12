"""
The read-only lists that the clients load.

Paths here are relative to where main.py mounts the router (/api).
"""

from fastapi import APIRouter

from app.db import DbConnection
from app.posts_data import Author, Label

option_router = APIRouter(tags=["options"])


@option_router.get("/authors", summary="List the staff", response_model=list[Author])
async def list_authors(db: DbConnection) -> list[Author]:
    """List the staff: the only people who can sign in and write posts. Public."""
    # JOIN staff keeps only the persons who have a staff row.
    rows = await db.fetch(
        """SELECT person.id, person.full_name
           FROM person
           JOIN staff ON staff.person_id = person.id
           ORDER BY person.id"""
    )
    return [Author(**dict(row)) for row in rows]


@option_router.get(
    "/categories", summary="List the categories", response_model=list[Label]
)
async def list_categories(db: DbConnection) -> list[Label]:
    """List the post categories. Public."""
    rows = await db.fetch("SELECT id, label FROM category ORDER BY id")
    return [Label(**dict(row)) for row in rows]


@option_router.get("/tags", summary="List the tags", response_model=list[Label])
async def list_tags(db: DbConnection) -> list[Label]:
    """List the post tags. Public."""
    rows = await db.fetch("SELECT id, label FROM tag ORDER BY id")
    return [Label(**dict(row)) for row in rows]
