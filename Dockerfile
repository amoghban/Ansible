# Red Hat Enterprise Linux 9 based images for the master/node lab.
#
# Default base is Red Hat's freely redistributable UBI 9 image (no
# subscription needed). Packages missing from the enabled repos are skipped
# instead of failing the build. Any RHEL-compatible base also works, e.g.:
#   BASE_IMAGE=rockylinux:9 ./setup.sh
#
# Two build targets:
#   node   - managed host: SSH + Python (all Ansible needs on a target)
#   master - node + Ansible control node tooling
ARG BASE_IMAGE=registry.access.redhat.com/ubi9/ubi:latest

FROM ${BASE_IMAGE} AS node

# strict=0 -> skip packages that are not available in the enabled repos
RUN dnf install -y --setopt=strict=0 --setopt=install_weak_deps=0 \
        iputils iproute hostname procps-ng bind-utils net-tools \
        nmap-ncat less vim-minimal sudo python3 \
        openssh-server openssh-clients \
    && dnf clean all \
    && rm -rf /var/cache/dnf

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 22
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]

FROM node AS master

# Current Ansible releases need a newer Python than RHEL 9's default 3.9,
# so install Python 3.12 alongside it and put Ansible in its own venv.
RUN dnf install -y --setopt=install_weak_deps=0 python3.12 python3.12-pip git-core \
    && dnf clean all \
    && rm -rf /var/cache/dnf \
    && python3.12 -m venv /opt/ansible \
    && /opt/ansible/bin/pip install --no-cache-dir --upgrade pip \
    && /opt/ansible/bin/pip install --no-cache-dir ansible ansible-lint

ENV PATH=/opt/ansible/bin:$PATH \
    ANSIBLE_CONFIG=/root/ansible/ansible.cfg

# `docker exec -it master bash` lands in the Ansible workspace
WORKDIR /root/ansible
