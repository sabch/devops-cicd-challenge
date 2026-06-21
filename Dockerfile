# nginx-unprivileged: official image built specifically to run as a non-root
# user out of the box, required for OpenShift, which assigns random non-root
# UIDs to containers by default. Listens on 8080 instead of 80.
FROM nginxinc/nginx-unprivileged:1.27-alpine

# Allow the non-root nginx user to write the generated index.html at startup
USER root
RUN chown -R nginx:nginx /usr/share/nginx/html
USER nginx

ENV CANDIDATE_NAME="Arturs"

# Copy only what's needed, keeps the image small and the build cache effective
COPY app/index.html.template /usr/share/nginx/html/index.html.template
COPY --chmod=755 app/entrypoint.sh /entrypoint.sh

EXPOSE 8080

ENTRYPOINT ["/entrypoint.sh"]