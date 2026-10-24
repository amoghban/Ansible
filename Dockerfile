# Red Hat Enterprise Linux 9 based image for the master/node lab.
#
# Default base is Red Hat's freely redistributable UBI 9 image (no
# subscription needed). Packages missing from the enabled repos are skipped
# instead of failing the build. Any RHEL-compatible base also works, e.g.:
#   BASE_IMAGE=rockylinux:9 ./setup.sh
ARG BASE_IMAGE=registry.access.redhat.com/ubi9/ubi:latest
FROM ${BASE_IMAGE}

# strict=0 -> skip packages that are not available in the enabled repos
RUN dnf install -y --setopt=strict=0 --setopt=install_weak_deps=0 \
        iputils iproute hostname procps-ng bind-utils net-tools \
        nmap-ncat less vim-minimal sudo \
        openssh-server openssh-clients \
    && dnf clean all \
    && rm -rf /var/cache/dnf

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 22
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]