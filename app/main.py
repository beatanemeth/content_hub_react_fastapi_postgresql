from fastapi import FastAPI

from app.db import lifespan
from app.mock_session import session_router
from app.options import option_router
from app.post_routes import post_router

app = FastAPI(title="Content Hub API", lifespan=lifespan)
app.include_router(post_router, prefix="/api/blog")
app.include_router(session_router, prefix="/api")
app.include_router(option_router, prefix="/api")
