# Atlantis with Overmind CLI
FROM ghcr.io/runatlantis/atlantis:latest

# Switch to root to install
USER root

# Install Overmind CLI from GitHub releases
RUN curl -fsSL https://github.com/overmindtech/cli/releases/download/v1.11.1/overmind_cli_Linux_x86_64.tar.gz -o /tmp/overmind.tar.gz && \
    tar -xzf /tmp/overmind.tar.gz -C /usr/local/bin && \
    rm /tmp/overmind.tar.gz && \
    chmod +x /usr/local/bin/overmind

# Verify installation
RUN overmind --version

# Switch back to atlantis user
USER atlantis
