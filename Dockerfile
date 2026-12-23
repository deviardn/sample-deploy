FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PIP_NO_CACHE_DIR=1
WORKDIR /srv
COPY requirements.txt .
RUN pip install -r requirements.txt
COPY app ./app
# Non-root dan kompatibel OpenShift (UID acak, GID 0): UID numerik, berkas group-writable, HOME ke /tmp.
RUN useradd -r -u 10001 -g 0 app && chown -R 10001:0 /srv && chmod -R g=u /srv
ENV HOME=/tmp
USER 10001
EXPOSE 8000
ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION}
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
