FROM python:3.12-slim
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1
WORKDIR /app
COPY server.py moderate.py railway_start.py ./
EXPOSE 8080
CMD ["python", "railway_start.py"]
