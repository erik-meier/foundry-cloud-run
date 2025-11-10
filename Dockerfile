# Multi-stage build for Foundry VTT on Cloud Run
FROM node:18-slim AS base

# Install dependencies for downloading and running Foundry
RUN apt-get update && apt-get install -y \
    wget \
    unzip \
    curl \
    && rm -rf /var/lib/apt/lists/*

# Create foundry user
RUN useradd -r -s /bin/bash foundry

# Set up directories
RUN mkdir -p /foundry/app /foundry/data && \
    chown -R foundry:foundry /foundry

WORKDIR /foundry

# Copy scripts
COPY --chown=foundry:foundry entrypoint.sh /foundry/
COPY --chown=foundry:foundry healthcheck.sh /foundry/
RUN chmod +x /foundry/entrypoint.sh /foundry/healthcheck.sh

# Switch to foundry user
USER foundry

# Expose Cloud Run port (will be remapped from Foundry's 30000)
EXPOSE 8080

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD /foundry/healthcheck.sh

# Set environment defaults
ENV FOUNDRY_VERSION="" \
    FOUNDRY_PORT=8080 \
    FOUNDRY_DATA=/foundry/data \
    FOUNDRY_HOSTNAME="" \
    FOUNDRY_ROUTE_PREFIX="" \
    FOUNDRY_PROXY_SSL=false \
    FOUNDRY_PROXY_PORT=""

# Data directory as volume (for local testing)
VOLUME ["/foundry/data"]

ENTRYPOINT ["/foundry/entrypoint.sh"]
