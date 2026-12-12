"""
The SQL of the post routes.

Each function takes the request's connection and returns models, ids or None.
None or False means "no row": the route decides which HTTP status that is.
Transactions stay in the routes, because a route decides which statements
belong together.
"""

import asyncpg

from app.posts_data import PostDetail, PostSummary, minutes_to_read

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

# One post, and the answer to POST and PUT. Each subquery collects the post's
# link rows into a JSON list of { id, label }; json_agg gives NULL when there
# are no rows, and COALESCE turns that into [].
SELECT_POST_DETAIL = f"""
    SELECT post.id, post.title, post.summary, post.body, post.published_on,
        post.updated_at, {AUTHOR},
        COALESCE(
            (SELECT json_agg(
                        json_build_object('id', category.id, 'label', category.label)
                        ORDER BY category.id)
             FROM post_category
             JOIN category ON category.id = post_category.category_id
             WHERE post_category.post_id = post.id),
            '[]'
        ) AS categories,
        COALESCE(
            (SELECT json_agg(
                        json_build_object('id', tag.id, 'label', tag.label)
                        ORDER BY tag.id)
             FROM post_tag
             JOIN tag ON tag.id = post_tag.tag_id
             WHERE post_tag.post_id = post.id),
            '[]'
        ) AS tags
    FROM post
    JOIN person ON person.id = post.author_id
    WHERE post.id = $1
"""


async def list_posts(db: asyncpg.Connection) -> list[PostSummary]:
    """Return all posts, newest first."""
    rows = await db.fetch(SELECT_POST_LIST)
    return [PostSummary(**dict(row)) for row in rows]


async def find_post_detail(db: asyncpg.Connection, post_id: int) -> PostDetail | None:
    """Return one post with its author, categories and tags, or None."""
    row = await db.fetchrow(SELECT_POST_DETAIL, post_id)
    if row is None:
        return None
    # minutes_to_read is calculated in Python, not in SQL.
    return PostDetail(**dict(row), minutes_to_read=minutes_to_read(row["body"]))
