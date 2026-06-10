FROM globalartltd/ownlate-cli:1.0.6

RUN apk --no-cache add curl git git-lfs jq gnupg su-exec

COPY . .
COPY entrypoint.sh /entrypoint.sh

RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]