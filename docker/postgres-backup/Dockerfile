# The live database image plus pgBackRest. Keep the base tag identical to the
# image the server runs, so the sort order of text indexes never changes.
FROM postgres:16.11-alpine3.23

RUN apk add --no-cache pgbackrest age \
 && mkdir -p /var/spool/pgbackrest /var/log/pgbackrest /tmp/pgbackrest \
 && chown postgres:postgres /var/spool/pgbackrest /var/log/pgbackrest /tmp/pgbackrest

COPY --chown=postgres:postgres pgbackrest.conf /etc/pgbackrest/pgbackrest.conf
