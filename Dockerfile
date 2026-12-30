# The recipe for the app image. Each line adds a layer on top of the one before.
# Docker reuses layers that have not changed, which is why a second build is much faster.

# Start from a small Linux system that already has Python.
FROM python:3.13-slim
WORKDIR /srv
# The libraries change rarely, so they go before the code, which changes often.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app app
COPY static static
COPY local local
# The version, which the app shows in every reply. It is near the end, because it changes every time.
ARG VERSION=unknown
ENV APP_VERSION=$VERSION
# Run as an ordinary user, not as root.
RUN useradd --system --no-create-home shortener
USER shortener
# A note for people. It does not open the port by itself.
EXPOSE 8000
# Two workers means two copies of the app, so a busy moment in one does not stop the other.
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "2"]
