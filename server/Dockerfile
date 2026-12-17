FROM python:3.12-slim
WORKDIR /app
ENV PYTHONUNBUFFERED=1 DATA_DIR=/data
RUN useradd --system --uid 10001 --no-create-home app && mkdir /data && chown app /data
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY gpxprofile.py main.py qrhex.py store.py surface.py web.py ./
COPY fonts ./fonts
# A Railway volume is mounted root-owned: start as root only to fix ownership of $DATA_DIR, then drop to the app user.
CMD ["sh", "-c", "chown app \"$DATA_DIR\" 2>/dev/null; exec setpriv --reuid=app --regid=app --clear-groups uvicorn main:app --host 0.0.0.0 --port ${PORT:-8000} --no-access-log"]
