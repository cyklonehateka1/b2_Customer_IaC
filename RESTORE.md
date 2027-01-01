# Restoring the B2 database

Plan and reasons: `plans/32-offsite-backups.md`. What exists:

| Copy | Where | How fresh |
|---|---|---|
| Nightly backup | Contabo, `/opt/b2-shopping/backups/nightly` (14 days) | Up to 24 hours old |
| 12-hour backup | R2 `b2-db-backups/dumps/YYYY/MM/` (locked 30 days, removed after 35) | Up to 12 hours old |
| Continuous archive | R2 `b2-db-backups/pgbackrest/` (35 days) | About 1 minute behind, restorable to any minute |
| Live copy | Google Cloud `b2-replica` (us-east1), container `b2-replica` | About 1 second behind |

Keys you need, kept in the owner's password manager:
- `age.key` opens the 12-hour backups.
- `pgbackrest.pass` opens the continuous archive.
- The R2 keys are in `secrets.env` on each server.

Without `age.key` and `pgbackrest.pass` the off-site copies can't be opened.

## Which one to use

- **Someone deleted or changed the wrong rows:** restore the archive to the minute before into a scratch database (section 2), then copy the lost rows back. Don't touch the live database while doing it.
- **Contabo is down for a short time:** wait. Nothing is lost.
- **Contabo is gone or down for a long time:** promote the live copy (section 3). If the copy is broken too, restore the archive onto any new server (section 2), or the newest 12-hour backup (section 1).

## 1. Restore a 12-hour backup anywhere

On any machine with Docker, rclone and age:

```bash
# list and fetch (R2 keys from secrets.env, set as RCLONE_CONFIG_R2_* like backup-lib.sh does)
rclone lsf -R r2:b2-db-backups/dumps | sort | tail -5
rclone copyto r2:b2-db-backups/dumps/2026/12/b2-20261230-1200.dump.age b2.dump.age
age -d -i age.key -o b2.dump b2.dump.age

# load it into a fresh Postgres with the same image
docker run -d --name b2-restore -e POSTGRES_USER=b2user -e POSTGRES_PASSWORD=change-me \
  -e POSTGRES_DB=b2_prod_v1 postgres:16.11-alpine3.23
docker exec -i b2-restore pg_restore -U b2user -d b2_prod_v1 --no-owner --no-acl < b2.dump
```

## 2. Restore the continuous archive to a chosen minute

Use the image from `docker/postgres-backup` and the server's `secrets.env`, which holds the R2 keys and the archive passphrase.

```bash
docker build -t b2-postgres-backup:16.11 b2_devops/docker/postgres-backup
docker volume create b2_restore
docker run --rm --env-file secrets.env -v b2_restore:/var/lib/postgresql/data b2-postgres-backup:16.11 sh -euc '
  chown postgres:postgres /var/lib/postgresql/data; chmod 700 /var/lib/postgresql/data
  su-exec postgres pgbackrest --stanza=b2 --type=time "--target=2026-12-30 14:05:00+00" \
    --target-action=promote restore'
docker run -d --name b2-restore --env-file secrets.env -v b2_restore:/var/lib/postgresql/data \
  b2-postgres-backup:16.11 postgres -c archive_mode=off
```

Leave out `--type` and `--target` to restore up to the newest change. `pgbackrest --stanza=b2 info` lists what's in the archive.

Times are in UTC, which is the same as Ghana time.

## 3. Switch the shop to the live copy

Only when Contabo is gone or down for a long time. After this the copy no longer follows Contabo.

1. On the Google server, make the copy a normal database:
   `sudo docker exec -u postgres b2-replica pg_ctl promote -D /var/lib/postgresql/data`
2. Let the apps reach it:
   - restart the container with `-c listen_addresses='*'` on a private Docker network;
   - start the three API containers there, with the same `.env` and `secrets.env` as on Contabo and `DB_HOST` set to the database container. The images aren't in any registry: build them from the backend folders on your machine and send them with `docker save cyklonehateka1/b2-customer-backend:<tag> | gzip | ssh <server> 'gunzip | docker load'` (same for vendor and admin).
3. In Cloudflare DNS, point `customer-api`, `vendor-api` and `amba-anto-api` at the Google server, and open ports 80 and 443 in its firewall.
4. The e2-micro is small. Resize it in the Google console (Edit → machine type) before sending real traffic; that part is paid.
5. When Contabo is back, don't start its old database alongside. Make a new copy from the promoted one, or move the data back with a fresh backup.

## Checks that run by themselves

- **VPS, every 5 minutes (`backup-watch.sh`):**
  - 12-hour backups on time;
  - archive receiving changes;
  - base backups on time;
  - live copy connected and less than 5 minutes behind.

  Turn checks on or off in `/opt/b2-shopping/backup/watch.conf`.
- **Google, every 5 minutes (`replica-watch.sh`):** the copy is running and hearing from Contabo. This also warns when Contabo can't be reached.
- **Google, Sundays at 04:00 UTC (`restore-test.sh`):** restores the newest 12-hour backup and the whole archive into scratch databases, then reports to Telegram.

Every alert goes to the same Telegram chat as the nightly backup.
