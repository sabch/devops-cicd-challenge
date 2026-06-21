# nginx-unprivileged: official image built specifically to run as a non-root
# user out of the box, required for OpenShift, which assigns random non-root
# UIDs to containers by default. Listens on 8080 instead of 80.
FROM nginxinc/nginx-unprivileged:1.27-alpine

ENV CANDIDATE_NAME="Arturs"

# Copy only what's needed, keeps the image small and the build cache effective
COPY app/index.html.template /usr/share/nginx/html/index.html.template
COPY --chmod=755 app/entrypoint.sh /entrypoint.sh

# Works locally (owned by the nginx user) AND on OpenShift, which assigns a
# random UID at runtime but always sets group 0 (root) as the primary group.
# Granting group-write access here means either context can write the
# generated index.html at startup.
# tzdata is also installed so the container's clock reflects local time
# instead of UTC.
USER root
RUN apk add --no-cache tzdata && \
    chown -R nginx:0 /usr/share/nginx/html && \
    chmod -R 770 /usr/share/nginx/html
ENV TZ=Europe/Amsterdam
USER nginx

EXPOSE 8080

ENTRYPOINT ["/entrypoint.sh"]