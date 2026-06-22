# nginx-unprivileged: official image built specifically to run as a non-root
# user out of the box, required for OpenShift, which assigns random non-root
# UIDs to containers by default. Listens on 8080 instead of 80.
FROM nginxinc/nginx-unprivileged:1.27-alpine

ENV CANDIDATE_NAME="Arturs"

COPY app/index.html.template /usr/share/nginx/html/index.html.template
COPY app/ziggo.png" /usr/share/nginx/html/ziggo.png
COPY --chmod=755 app/entrypoint.sh /entrypoint.sh

USER root
RUN apk add --no-cache tzdata && \
    chown -R nginx:0 /usr/share/nginx/html && \
    chmod -R 770 /usr/share/nginx/html
ENV TZ=Europe/Amsterdam
USER nginx

EXPOSE 8080

ENTRYPOINT ["/entrypoint.sh"]