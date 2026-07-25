FROM nginx:alpine

COPY ./index.html /usr/share/nginx/html/index.html
COPY ./runtime-config.js /usr/share/nginx/html/runtime-config.js
COPY ./nginx.conf /etc/nginx/nginx.conf
