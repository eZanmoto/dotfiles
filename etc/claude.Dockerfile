ARG BUILD_IMG=scratch
FROM ${BUILD_IMG}

SHELL ["bash", "-o", "errexit", "-o", "pipefail", "-c"]

RUN \
    echo 'exec curl --fail --silent --show-error --location "$@"' \
        > /tmp/curl.sh

ARG USER_ID=1000
ARG GROUP_ID=1000

USER root

RUN \
    apt-get update \
    && apt-get install \
        -y \
        curl \
        git \
        jq

# We set the user and group ID as late as possible in this script to minimise
# build cache misses due to changing user IDs.
RUN \
    if \
        getent passwd hostuser \
            && [ $(getent passwd hostuser | cut -d: -f3) = "$USER_ID" ] ; \
    then \
        echo "user already exists, skipping creation" ; \
        exit 0 ; \
    fi ; \
    if \
        [ -z "$USER_ID" ] || [ $USER_ID -eq 0 ] \
            || [ -z "$GROUP_ID" ] || [ $GROUP_ID -eq 0 ] ; \
    then \
        echo "non-root 'USER_ID' and 'GROUP_ID' must be provided" ; \
        false ; \
    fi ; \
    groupadd \
        --gid "$GROUP_ID" \
        hostuser \
        ; \
    useradd \
        --no-log-init \
        --uid "$USER_ID" \
        --gid "$GROUP_ID" \
        --create-home \
        hostuser

USER hostuser

RUN \
    bash /tmp/curl.sh https://claude.ai/install.sh \
        | bash

ENV \
    HOME=/home/hostuser \
    CLAUDE_CONFIG_DIR=/home/hostuser/.claude \
    PATH=$PATH:/home/hostuser/.local/bin
