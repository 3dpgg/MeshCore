FROM docker.io/debian:trixie-20260202@sha256:2c91e484d93f0830a7e05a2b9d92a7b102be7cab562198b984a84fdbc7806d91
ARG USER="vagrant"

# Install OpenSSH server
RUN DEBIAN_FRONTEND=noninteractive apt-get update && \
   apt-get install --no-install-recommends -y openssh-server
ENTRYPOINT ["/usr/sbin/sshd", "-De"]
EXPOSE 22

# Create user and configure SSH access
RUN useradd --create-home -s /bin/bash $USER
WORKDIR /home/$USER
COPY .bashrc /home/$USER
RUN mkdir -p /home/$USER/.ssh && \
   printf "ssh-rsa AAAAB3NzaC1yc2EAAAABIwAAAQEA6NF8iallvQVp22WDkTkyrtvp9eWW6A8YVr+kz4TjGYe7gHzIw+niNltGEFHzD8+v1I2YJ6oXevct1YeS0o9HZyN1Q9qgCgzUFtdOKLv6IedplqoPkcmF0aYet2PkEDo3MlTBckFXPITAMzF8dJSIFo9D8HfdOV0IAdx4O7PtixWKn5y2hMNG0zQPyUecp4pzC6kivAIhyfHilFR61RGL+GPXQ2MWZWFYbAGjyiYJnAmCP3NOTd0jMZEnDkbUvxhMmBYSdETk1rRgm+R4LOzFUGaHqHDLKLX+FIPKcF96hrucXzcWyLbIbEgE98OHlnVYCzRdK8jlqm8tehUc9c9WhQ== vagrant insecure public key\n" > /home/$USER/.ssh/authorized_keys && \
   chown -R $USER: /home/$USER/.ssh && \
   chown $USER: /home/$USER/.bashrc && \
   printf -n "$USER:$USER" | chpasswd && \
   touch /home/$USER/.hushlogin

# Enable passwordless sudo for the user
RUN mkdir -p /etc/sudoers.d && \
   install -b -m 0440 /dev/null /etc/sudoers.d/$USER && \
   printf "$USER ALL=NOPASSWD: ALL\n" >> /etc/sudoers.d/$USER

# Appease Vagrant by making fstab world-writable
RUN chmod 666 /etc/fstab

# Remove MOTD
RUN rm /etc/motd

# Install PlatformIO
RUN DEBIAN_FRONTEND=noninteractive apt-get update && apt-get install --no-install-recommends -y \
   curl \
   locales-all \
   python3 \
   python3-venv && \
   printf "LANG=en_US.UTF-8\n" >> /etc/environment && \
   printf "LC_ALL=en_US.UTF-8\n" >> /etc/environment
USER $USER
RUN curl -fsSL -o /tmp/get-platformio.py https://raw.githubusercontent.com/platformio/platformio-core-installer/master/get-platformio.py && \
   python3 /tmp/get-platformio.py && \
   rm /tmp/get-platformio.py && \
   printf 'PATH=/home/vagrant/.platformio/penv/bin:$PATH'"\n" >> ~/.profile
USER root

# Install utilities
RUN DEBIAN_FRONTEND=noninteractive apt-get update && apt-get install --no-install-recommends -y \
   git \
   less \
   make \
   sudo \
   vim

# Clean up apt
RUN apt-get clean && rm -rf /var/lib/apt/lists/*
