FROM alpine:3.20
RUN apk add --no-cache bash stunnel openssh-client
COPY entrypoint.sh /entrypoint.sh
COPY known_hosts /etc/toolbox/known_hosts
COPY . /kit/
RUN chmod +x /entrypoint.sh \
 && rm -f /kit/Dockerfile /kit/entrypoint.sh /kit/known_hosts /kit/README.md \
        /kit/stunnel-portable.zip \
 && rm -rf /kit/.git /kit/.github /kit/host
ENTRYPOINT ["/entrypoint.sh"]
