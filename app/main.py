from fastapi import FastAPI

from app.mock_session import session_router
from app.options import option_router

app = FastAPI(title="Content Hub API")
app.include_router(session_router, prefix="/api")
app.include_router(option_router, prefix="/api")
