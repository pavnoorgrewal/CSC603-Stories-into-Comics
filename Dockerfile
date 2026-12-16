FROM python:3.11-slim

WORKDIR /app
COPY index.html server.py ./
RUN mkdir /app/data && useradd -r -u 10001 comic && chown -R comic:comic /app
USER comic
ENV HOST=0.0.0.0 PORT=8000 COOKIE_SECURE=on
EXPOSE 8000
CMD ["python", "server.py"]
