ARG PYTHON_VERSION=3.12-slim
FROM python:${PYTHON_VERSION}

# Prevent .pyc generation and enable unbuffered logs
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    FLASK_APP=run.py

WORKDIR /app

# Install libpq runtime/build headers for psycopg2
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq-dev \
    gcc \
    && rm -rf /var/lib/apt/lists/*

# Create a non-root user and group with UID/GID 1000
RUN groupadd -g 1000 appgroup && \
    useradd -u 1000 -g appgroup -m -s /bin/sh appuser

# Install Python dependencies with layer caching
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# Copy backend source code without modifications
COPY guess/ ./guess/
COPY repository/ ./repository/
COPY run.py .

# Set ownership to the non-root user
RUN chown -R appuser:appgroup /app

# Switch to non-root user
USER appuser

EXPOSE 5000

# Bind Flask to 0.0.0.0 so NGINX proxy can reach it across the Kubernetes network
CMD ["flask", "run", "--host=0.0.0.0", "--port=5000"]