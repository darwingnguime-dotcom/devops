FROM nginxinc/nginx-unprivileged:1.29-alpine

COPY pharmacie-v2/index.html /usr/share/nginx/html/index.html
COPY pharmacie-v2/style.css /usr/share/nginx/html/style.css
COPY pharmacie-v2/images/ /usr/share/nginx/html/images/
COPY docker/default.conf /etc/nginx/conf.d/default.conf

EXPOSE 8080
