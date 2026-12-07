FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1
WORKDIR /app
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY puck.py healthcheck.py ./
COPY tests/ ./tests/
RUN python -m unittest discover -s tests -v
USER 99:100
CMD ["python", "/app/puck.py"]
