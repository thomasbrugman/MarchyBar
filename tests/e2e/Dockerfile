# The computer that the end-to-end tests run on: Arch with Omarchy's shell, without a Mac.
# The packages come from one day of the Arch archive, so a pull request only fails because of
# what it changes. ARCH_SNAPSHOT=latest gives today's packages; the weekly run uses that.
FROM docker.io/library/archlinux:base-devel@sha256:b24d40a3edadc14246e3a45f250e92e4f3b64a2ba56d0ba9af91e22e3f5f9dd8
ARG ARCH_SNAPSHOT=2027/01/01
# Omarchy v4.6.3, a commit of github.com/omacom/omarchy.
ARG OMARCHY_COMMIT=470ba00c2fc246eaa5903863d9a81c48225687e1
RUN if [[ $ARCH_SNAPSHOT == latest ]]; then server='https://geo.mirror.pkgbuild.com/$repo/os/$arch'; \
    else server="https://archive.archlinux.org/repos/$ARCH_SNAPSHOT/\$repo/os/\$arch"; fi; \
  echo "Server = $server" > /etc/pacman.d/mirrorlist; \
  pacman -Syyuu --noconfirm --needed \
    quickshell qt6-declarative qt6-imageformats qt6-multimedia qt6-svg qt6-wayland \
    nodejs npm cairo libdrm pango librsvg python git jq socat \
    sway grim wtype wlr-protocols python-pywayland imagemagick ttf-jetbrains-mono-nerd >/dev/null \
  && rm -rf /var/cache/pacman/pkg/*
# Sway may raise its priority, which a container refuses, so it gives that up.
# Omarchy only locks the screen when it knows how to check the password.
RUN mkdir -p /usr/share/omarchy /opt/wlr \
  && curl -fsSL --retry 3 "https://codeload.github.com/omacom/omarchy/tar.gz/$OMARCHY_COMMIT" \
    | tar -xz -C /usr/share/omarchy --strip-components 1 \
  && pywayland-scanner -o /opt/wlr -i /usr/share/wayland/wayland.xml \
    /usr/share/wlr-protocols/unstable/wlr-virtual-pointer-unstable-v1.xml \
  && setcap -r /usr/bin/sway \
  && useradd --create-home user \
  && cp /etc/pam.d/system-auth /etc/pam.d/omarchy-lock-password
ENV OMARCHY_PATH=/usr/share/omarchy
USER user
