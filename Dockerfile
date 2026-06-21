# nginx-unprivileged: official image built specifically to run as a non-root
# user out of the box, required for OpenShift, which assigns random non-root
# UIDs to containers by default. Listens on 8080 instead of 80.
FROM nginxinc/nginx-unprivileged:1.27-alpine

ENV CANDIDATE_NAME="Arturs"

# Copy only what's needed, keeps the image small and the build cache effective
COPY app/index.html.template /usr/share/nginx/html/index.html.template
COPY --chmod=755 app/entrypoint.sh /entrypoint.sh

# Works locally (owned by the nginx user) AND on OpenShift, which assigns a
# random UID but always includes group 0 (root) as a supplementary group —
# granting write access via group permissions too.
USER root
RUN chown -R nginx:0 /usr/share/nginx/html && \
    chmod -R 770 /usr/share/nginx/html
USER nginx

EXPOSE 8080

ENTRYPOINT ["/entrypoint.sh"]