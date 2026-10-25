# RHEL 9 Docker Lab: 1 master + 3 nodes

Four Red Hat Enterprise Linux 9 containers that can reach each other by
fully-qualified hostname, reach the internet, and are reachable over SSH from
your local network. The master is an **Ansible control node** and the three
nodes are managed hosts, ready for learning Ansible.

| Container | Hostname (FQDN)      | Internal IP   | SSH from host / LAN |
|-----------|----------------------|---------------|---------------------|
| master    | `master.example.com` | `172.30.0.10` | `<host-ip>:2220`    |
| node1     | `node1.example.com`  | `172.30.0.11` | `<host-ip>:2221`    |
| node2     | `node2.example.com`  | `172.30.0.12` | `<host-ip>:2222`    |
| node3     | `node3.example.com`  | `172.30.0.13` | `<host-ip>:2223`    |

```
                 Internet
                    │  (outbound via Docker NAT; inbound via router port-forward)
           ┌────────┴────────┐
 LAN ──────┤   Docker host   ├── ports 2220-2223 → container port 22
           └────────┬────────┘
                    │ bridge network "rhnet" 172.30.0.0/24
   ┌────────────┬───┴────────┬────────────┐
 master       node1        node2        node3
 .10          .11          .12          .13
```

## Files

| File                 | Purpose                                                        |
|----------------------|----------------------------------------------------------------|
| `Dockerfile`         | RHEL 9 (UBI) images: `node` target (SSH + Python) and `master` target (+ Ansible) |
| `ansible/`           | Ansible workspace, mounted at `/root/ansible` on master        |
| `entrypoint.sh`      | Installs the shared SSH key and runs `sshd` in the foreground  |
| `docker-compose.yml` | Defines the 4 containers, hostnames, fixed IPs, network, ports |
| `setup.sh`           | One-shot: checks Docker, makes SSH keys, builds, starts, verifies |
| `verify.sh`          | Ping + SSH between every pair, internet, and Ansible checks    |
| `teardown.sh`        | Stops and removes everything                                   |

## Prerequisites

- Docker Engine 20.10+ or Docker Desktop (macOS / Windows / Linux)
- Docker Compose v2 (`docker compose version`)
- `ssh-keygen` (ships with macOS and Linux)
- Internet access for the first build (pulls `registry.access.redhat.com/ubi9/ubi`)

No Red Hat subscription is needed: UBI images are free to use and redistribute.

## Quick start

```bash
git clone <this-repo> rhel-lab
cd rhel-lab
chmod +x *.sh
./setup.sh
```

A successful run ends with `All checks passed.`

## Step by step (what `setup.sh` does)

**1. Check Docker is installed and running**

```bash
docker info
docker compose version
```

**2. Create a shared SSH key pair** (stored in `./keys`, which is git-ignored)

```bash
mkdir -p keys
ssh-keygen -t ed25519 -N "" -C "rhel-lab" -f keys/id_ed25519
```

The key is mounted read-only into every container at `/keys`. On start-up,
`entrypoint.sh` copies it to `/root/.ssh/` and adds it to `authorized_keys`,
so every host can SSH to every other host as root without a password.

**3. Build the image**

```bash
docker compose build
```

**4. Start the four containers**

```bash
docker compose up -d
docker compose ps
```

**5. Verify connectivity**

```bash
./verify.sh
```

## Using the lab

Open a shell on a container:

```bash
docker exec -it master bash
```

From inside any container, reach the others by FQDN or short name:

```bash
ping -c2 node1.example.com
ssh node2.example.com hostname
ssh node3 'cat /etc/redhat-release'
```

Run a command on all nodes from the master:

```bash
docker exec master bash -c 'for n in node1 node2 node3; do ssh $n.example.com uptime; done'
```

SSH from your Docker host:

```bash
ssh -i keys/id_ed25519 -p 2220 root@localhost   # master
ssh -i keys/id_ed25519 -p 2221 root@localhost   # node1
```

## Learning Ansible

The master has the latest Ansible (installed with pip under Python 3.12 in
`/opt/ansible`) plus `ansible-lint`. The nodes only need SSH and Python, which
is all Ansible requires on a managed host.

### Workspace layout

```
ansible/
├── ansible.cfg                 # inventory path, root user, no host-key prompts
├── inventory.ini               # groups: control, web (node1-2), db (node3), nodes
└── playbooks/
    ├── 01-ping.yml             # lesson 1: connectivity and facts
    ├── 02-users-and-files.yml  # lesson 2: packages, users, files, idempotency
    ├── 03-web-server.yml       # lesson 3: templates, handlers, uri checks
    └── templates/
        └── index.html.j2
```

The `ansible/` folder is mounted into master at `/root/ansible`. Edit
playbooks on your Mac with any editor; the changes appear inside the
container immediately, and you can commit them to git.

### Get started

```bash
docker exec -it master bash      # opens in /root/ansible
```

Ad-hoc commands:

```bash
ansible all --list-hosts                 # what's in the inventory
ansible nodes -m ping                    # connectivity
ansible web -a 'uptime'                  # run a command on a group
ansible db -m setup -a 'filter=ansible_distribution*'   # facts
ansible nodes -m dnf -a 'name=tree state=present'       # install a package
```

Playbooks:

```bash
ansible-playbook playbooks/01-ping.yml
ansible-playbook playbooks/02-users-and-files.yml       # run twice: changed=0 the 2nd time
ansible-playbook playbooks/03-web-server.yml
ansible-playbook playbooks/02-users-and-files.yml --check --diff   # dry run
ansible-lint playbooks/
```

### Containers vs real servers

These containers have no systemd, so `ansible.builtin.service` /
`systemd` modules cannot start services. Lesson 3 starts Apache directly
instead. Everything else (packages, users, files, templates, handlers,
facts, roles, variables, loops, conditionals) works as on a real RHEL server.

## Networking explained

### Container to container
All four containers share the user-defined bridge network `rhnet`
(`172.30.0.0/24`) with fixed IPs. Names resolve two ways:

- Docker's embedded DNS (network aliases `master.example.com`, etc.)
- Static `/etc/hosts` entries from `extra_hosts` in `docker-compose.yml`

Inside each container `hostname` returns the short name and `hostname -f`
returns the FQDN.

### Container to internet
Outbound traffic (`dnf install`, `curl`, `ping 8.8.8.8`) is NATed through the
Docker host automatically.

### Local network to container
Each container's port 22 is published on all host interfaces (`0.0.0.0`).
From another machine on your LAN:

```bash
ssh -i keys/id_ed25519 -p 2221 root@<docker-host-lan-ip>
```

Copy `keys/id_ed25519` to that machine first (or add its public key to
`/root/.ssh/authorized_keys` in the container). You may need to allow
ports 2220-2223 in the host firewall (`firewalld`, `ufw`, or macOS firewall).

### Internet to container
To reach the containers from the internet, forward ports 2220-2223 on your
router to the Docker host's LAN IP, then connect to your public IP. Only do
this with key-based auth (already enforced: password login is disabled), and
consider restricting source IPs. To publish other services (e.g. a web server
on master), add a mapping under that service's `ports:` such as `"8080:80"`.

### Changing the published ports
Override any port with an environment variable or a `.env` file:

```bash
MASTER_SSH_PORT=3000 NODE1_SSH_PORT=3001 docker compose up -d
```

## Using a different RHEL-compatible base image

The default base is `registry.access.redhat.com/ubi9/ubi:latest`. To use
another RHEL 9 compatible image:

```bash
BASE_IMAGE=rockylinux:9 ./setup.sh
# or
BASE_IMAGE=almalinux:9 ./setup.sh
```

On a subscribed RHEL host, UBI containers inherit the host's subscription and
get access to the full RHEL repositories for `dnf install`.

## Managing the lab

| Task                       | Command                          |
|----------------------------|----------------------------------|
| Status                     | `docker compose ps`              |
| Logs for one host          | `docker compose logs -f node1`   |
| Stop (keep containers)     | `docker compose stop`            |
| Start again                | `docker compose start`           |
| Restart one host           | `docker compose restart node2`   |
| Rebuild after changes      | `docker compose up -d --build`   |
| Remove containers/network  | `./teardown.sh`                  |
| Remove everything + keys   | `./teardown.sh --all`            |

Containers use `restart: unless-stopped`, so they come back after a Docker or
host restart.

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `Pool overlaps with other one on this host` | Another network uses `172.30.0.0/24`. Change the subnet and the IPs in `docker-compose.yml`. |
| `port is already allocated` | Change the port with `MASTER_SSH_PORT=...` etc. |
| SSH `Permission denied (publickey)` | Use `-i keys/id_ed25519`, and run `chmod 600 keys/id_ed25519`. |
| `REMOTE HOST IDENTIFICATION HAS CHANGED` after a rebuild | Host keys are regenerated on each new container: `ssh-keygen -R "[localhost]:2220"`. |
| No internet inside containers | Check the host's internet and Docker Desktop's proxy/DNS settings. |
| Log says `openssh-server not installed` | Your base image lacks it; use `BASE_IMAGE=rockylinux:9 ./setup.sh`. |
