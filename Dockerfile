# Stage 1: build the React app; only dist/ leaves this stage
FROM node:24.14.0-slim AS frontend
WORKDIR /frontend
COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci
COPY frontend/ ./
RUN npm run build

# Stage 2: the image that runs the app, locally and in the cloud
FROM python:3.14.10-slim
COPY --from=ghcr.io/astral-sh/uv:0.13.7 /uv /bin/
WORKDIR /app
# The lock files come before the code, so a code change reuses the installed packages
COPY backend/pyproject.toml backend/uv.lock ./
RUN uv sync --locked --no-dev
COPY backend/app ./app
# main.py is /app/app/main.py and looks for the build two folders up: /frontend/dist
COPY --from=frontend /frontend/dist /frontend/dist
# The app only reads its files, so it runs without root rights
RUN useradd --system app
USER app
# Port 8080: Cloud Run's default; other platforms take the port from their settings
CMD ["/app/.venv/bin/fastapi", "run", "app/main.py", "--port", "8080"]
