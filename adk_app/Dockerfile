FROM python:3.12-slim

WORKDIR /app

COPY adk_app/requirements.txt ./adk_app/requirements.txt
RUN pip install --no-cache-dir -r adk_app/requirements.txt

COPY ca_agent ./ca_agent
COPY adk_app ./adk_app
COPY eval ./eval

ENV PORT=8080
EXPOSE 8080

CMD ["uvicorn", "adk_app.server:app", "--host", "0.0.0.0", "--port", "8080"]
