# Local services

Development data stores and their admin tools, as Docker Compose apps. They come
with the `docker` module and nothing runs until you add a service and start it: a machine has
exactly the services it was given by hand.

```bash
tess services list                  # the added services, running or not, then the predefined ones
tess services add postgres          # add a predefined service
tess services add api --file ~/work/api/compose.yml   # add your own compose file as "api"
tess services up postgres           # create its network and volumes, then start it
tess services status [postgres]     # docker compose ps
tess services logs postgres         # follow its logs
tess services open pgadmin          # open its web page
tess services down postgres         # stop it; its volumes stay
tess services remove postgres       # forget a stopped service; its volumes stay
```

## The panel

`SUPER + CTRL + ALT + S` opens a panel with the added services, whether each is running, and below
them the predefined ones not added yet. The arrows or `j`/`k` move, `Enter` adds a predefined
service, or starts or stops an added one, `o` opens the selected service's web page and `Esc`
closes it. It refreshes every 5 seconds while open.

It does one thing at a time: `Enter` on another service while one is starting queues it, and `Enter`
on a queued one takes it out of the queue. `Enter` on the one starting cancels it, and the panel
then takes it down, so no container is left half started. The queue keeps going with the panel
closed.

A service's first start, which enables `docker.service` with sudo, has to happen in a terminal.

## In the app launcher

Every added predefined service with a web page (pgAdmin, phpMyAdmin, Redis Insight and RabbitMQ)
has an entry in the app launcher, `SUPER + SPACE`, under the `title` of its `service.yml`. The entry runs `tess services open`, which starts the service first
when it is stopped and waits up to a minute for the page to answer; a failure shows as a
notification. Its icon is the app's own favicon, fetched from its page the first time it is
running into `~/.local/share/icons/tess-services/`; until then it is a generic globe. Each `tess services` command brings the entries in line with the added services, in
`~/.local/share/applications/tess-services-NAME.desktop`, and disabling the module removes them.

## The predefined services

They live in `roles/docker/files/services/<name>/`: a
`compose.yml` and a `service.yml` with its description, its URLs, its settings and its secrets. The
role installs them, root-owned, in `/usr/local/share/tess/services/`, and an added predefined
service runs from there, so a new image version in the repo reaches it on the next bootstrap and the
next `tess services up`.

| Service | Containers | Listens on |
| --- | --- | --- |
| `postgres` | `postgres` (18, TLS on with a snakeoil certificate) | `127.0.0.1:5432` |
| `mariadb` | `mysqldb` | `127.0.0.1:3306` |
| `mongo` | `mongodb` | `127.0.0.1:27017` |
| `redis` | `redis`, no password | `127.0.0.1:6379` |
| `rabbitmq` | `rabbitmq` | `127.0.0.1:5672` AMQP, <http://127.0.0.1:15672> management, `:15692` metrics |
| `pgadmin` | `pgadmin`, no login, the `postgres` service already saved | <http://127.0.0.1:5050> |
| `phpmyadmin` | `phpmyadmin`, log in as `root` | <http://127.0.0.1:8382> |
| `redis-insight` | `redis-insight`, the `redis` service already saved | <http://127.0.0.1:5540> |

Every port is bound to loopback only. The services join one bridge network, `local-services`, and
reach each other by container name, so an admin tool finds its store once both are up; each is
started on its own.

The images are pulled from Docker Hub for local development, each under its own licence, and not
all of them are open source: MongoDB is under the SSPL, Redis 8 under RSALv2, SSPL or AGPLv3 at the
user's choice, and Redis Insight under its own licence. Using them on one's own machine is what
those licences allow; offering them as a service to others is where they differ.

## Your own services

`tess services add NAME --file compose.yml` copies the file to
`~/.config/tesserarch/services/NAME/compose.yml`, where you edit it; paths in it are
relative to that folder. It joins `local-services` if it lists that network as external, and `up`
creates its external volumes, as for the predefined ones.

## One service, its own volumes

Each service keeps its data in volumes that are its alone. The predefined ones declare them
`external`, so `docker compose down -v` cannot delete them, with plain names (`postgres18_data`,
`mysql_data`, `mongo_data` and `mongo_config`, `redis_data`, `rabbitmq_data`, `pgadmin_data`,
`redis_insight_data`), so a backup of them restores on another machine unchanged. `add` refuses a service that names a volume another added service
already has. Volumes only go with an explicit
`docker volume rm`.

The volumes live in `/var/lib/docker`, the `@docker` subvolume, out of the snapshots of `/`.

```bash
tess volumes list                       # each volume, whether it exists and who uses it
tess volumes backup                     # every volume of the added services
tess volumes backup redis_data          # only these
tess volumes restore                    # inside a backup folder: every archive in it
tess volumes restore redis_data --yes   # only this one, replacing it without asking
```

`backup` writes `tess-volumes-YYYYMMDDHHmmss/<volume>.tar.gz` under the current folder, stopping
the running containers that use a volume while it copies it and starting them again afterwards.
`restore` refuses while a running container uses a volume it would replace, and asks before
replacing one that exists. The archives are plain `tar.gz`, owners and modes kept, and hold the
services' passwords: keep them somewhere private. Postgres is copied as files, so an archive
restores only into Postgres 18.

## Settings and secrets

Two files in `~/.config/tesserarch/services/`, outside the clone:

- `settings.env`: users and database names. `add` writes a predefined service's defaults when they
  are missing.
- `secrets.env`, mode `0600`: the passwords. `add` generates each one a predefined service needs and
  the file lacks, 40 letters and digits. A value may instead be an `op://vault/item/field`
  reference, which `up` reads from 1Password through `op` each time it starts the service; nothing
  read from 1Password is written to disk.

The images read a password only when they initialise an empty volume; after that it lives in the
database. To keep using data restored from another machine, put the password it was created with
(or its `op://` reference) in `secrets.env` before the first `up`. A new value later would not
change the password, only stop matching it.

`up` names every value the compose file needs (`${NAME:?}`) that neither file has, and stops.
`PUID`, `PGID` and `TZ` come from the machine.

## Starting at boot

`up` enables `docker.service` the first time, with sudo: `docker.socket` alone starts the daemon on
first use but never at boot, and `restart: unless-stopped` needs a running daemon to bring a service
back. A service that is up stays up across reboots until `down`.

## Connecting

```bash
psql "postgresql://postgres:PASSWORD@127.0.0.1:5432/postgres"
mariadb -h 127.0.0.1 -u root -p
mongosh "mongodb://root:PASSWORD@127.0.0.1:27017/"
redis-cli -h 127.0.0.1 ping
docker exec -it postgres psql -U postgres     # without the clients installed
```

## When containers lose the internet

Containers reach the internet through the host's forwarding. A VPN client that sets
`net.ipv4.ip_forward=0` cuts every container off while they still reach each other.
`cat /proc/sys/net/ipv4/ip_forward` shows `0`; Docker turns it back on when it starts, so
`sudo systemctl restart docker` restores it.
