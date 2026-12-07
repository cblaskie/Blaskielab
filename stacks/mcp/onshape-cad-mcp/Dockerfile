FROM node:22-bookworm-slim@sha256:be979e5523c76fa4d5ca4ebd3099078f220aa47ec39c48ad5b5df9314debd6eb
RUN apt-get update && apt-get install -y --no-install-recommends python3 python3-venv git ca-certificates tesseract-ocr && rm -rf /var/lib/apt/lists/*
COPY --from=ghcr.io/astral-sh/uv:latest@sha256:b22461f453ec935bce4a4c3f81f6a0b108868936a28d19ba268187a561bb27af /uv /uvx /usr/local/bin/
ARG JARVIS_REF=main
WORKDIR /opt/onshape-mcp
RUN git init && git remote add origin https://github.com/ReshefElisha/jarvis-onshape-mcp.git && git fetch --depth=1 origin "$JARVIS_REF" && git checkout --detach FETCH_HEAD && uv lock && uv sync --locked --no-dev && test -x /opt/onshape-mcp/.venv/bin/onshape-mcp
RUN npm install -g supergateway
ENV PYTHONUNBUFFERED=1 HOME=/data
RUN mkdir -p /data && chown 99:100 /data
USER 99:100
EXPOSE 3000
CMD ["supergateway","--stdio","/opt/onshape-mcp/.venv/bin/onshape-mcp","--outputTransport","streamableHttp","--port","3000","--streamableHttpPath","/mcp"]
