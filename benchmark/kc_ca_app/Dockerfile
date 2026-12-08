FROM python:3.12-slim

WORKDIR /app

COPY kc_ca_app/requirements.txt ./kc_ca_app/requirements.txt
RUN pip install --no-cache-dir -r kc_ca_app/requirements.txt

COPY ca_agent ./ca_agent
COPY ca_app ./ca_app
COPY kc_ca_app ./kc_ca_app
COPY eval ./eval

ENV PORT=8080
EXPOSE 8080

CMD ["streamlit", "run", "kc_ca_app/app.py", "--server.port=8080", "--server.address=0.0.0.0", "--server.headless=true"]
