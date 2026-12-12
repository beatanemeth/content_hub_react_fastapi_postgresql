"""
The SQL of the post routes.

Each function takes the request's connection and returns models, ids or None.
None or False means "no row": the route decides which HTTP status that is.
Transactions stay in the routes, because a route decides which statements
belong together.
"""

import asyncpg

from app.posts_data import PostSummary

# json_build_object turns the author's two columns into one { id, full_name }
# object; the JSON codec of db.py decodes it into a dict.
AUTHOR = "json_build_object('id', person.id, 'full_name', person.full_name) AS author"

# Only the columns the listing page needs, newest first; the id orders posts
# of the same day.
SELECT_POST_LIST = f"""
    SELECT post.id, post.title, post.summary, post.published_on, {AUTHOR}
    FROM post
    JOIN person ON person.id = post.author_id
    ORDER BY post.published_on DESC, post.id DESC
"""


async def list_posts(db: asyncpg.Connection) -> list[PostSummary]:
    """Return all posts, newest first."""
    rows = await db.fetch(SELECT_POST_LIST)
    return [PostSummary(**dict(row)) for row in rows]
