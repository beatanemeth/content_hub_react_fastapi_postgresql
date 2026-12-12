"""
The read-only lists that the clients load.

Paths here are relative to where main.py mounts the router (/api).
"""

from fastapi import APIRouter

from app.posts_data import STAFF, Author

option_router = APIRouter(tags=["options"])


@option_router.get("/authors", summary="List the staff", response_model=list[Author])
async def list_authors() -> list[Author]:
    """List the staff: the only people who can sign in and write posts. Public."""
    return STAFF
