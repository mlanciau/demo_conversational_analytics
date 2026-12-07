FROM python:3.12-slim

WORKDIR /app

COPY mcp_app/requirements.txt ./mcp_app/requirements.txt
RUN pip install --no-cache-dir -r mcp_app/requirements.txt

COPY ca_agent ./ca_agent
COPY mcp_app ./mcp_app
COPY eval ./eval

ENV PORT=8080
EXPOSE 8080

CMD ["streamlit", "run", "mcp_app/app.py", "--server.port=8080", "--server.address=0.0.0.0", "--server.headless=true"]
