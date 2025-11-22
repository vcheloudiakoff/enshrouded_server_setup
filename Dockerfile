# ---------------------------------------------
# Enshrouded Dedicated Server - Ubuntu 24.04 (noble)
# WineHQ (staging) + SteamCMD + mode Windows 11 (fallback Win10)
# WSL2/Windows 11 OK + Linux natif OK
# ---------------------------------------------
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive
ENV STEAMCMDDIR="/usr/games"
ENV SERVERDIR="/home/enshrouded/enshroudedserver"

# 1) Base + i386 + outils
RUN dpkg --add-architecture i386 && \
    apt update && \
    apt install -y --no-install-recommends \
      ca-certificates wget curl gnupg2 software-properties-common lsb-release debconf-utils \
      cabextract winbind xvfb unzip p7zip-full && \
    rm -rf /var/lib/apt/lists/*

# 2) WineHQ (noble) + Wine staging
RUN mkdir -pm755 /etc/apt/keyrings && \
    wget -O /etc/apt/keyrings/winehq-archive.key https://dl.winehq.org/wine-builds/winehq.key && \
    echo "Types: deb\nURIs: https://dl.winehq.org/wine-builds/ubuntu/\nSuites: noble\nComponents: main\nArchitectures: amd64 i386\nSigned-By: /etc/apt/keyrings/winehq-archive.key" > /etc/apt/sources.list.d/winehq.sources && \
    apt update && \
    apt install -y --install-recommends winehq-staging && \
    apt clean && rm -rf /var/lib/apt/lists/*

# 3) Universe/Multiverse + EULA Steam + SteamCMD + winetricks
RUN add-apt-repository universe -y && \
    add-apt-repository multiverse -y && \
    apt update && \
    echo steam steam/question select "I AGREE" | debconf-set-selections && \
    echo steam steam/license note '' | debconf-set-selections && \
    apt install -y steamcmd winetricks && \
    apt clean && rm -rf /var/lib/apt/lists/*

# 4) PATH vers WineHQ (souvent /opt/wine-staging/bin)
ENV PATH="/opt/wine-staging/bin:/opt/wine-devel/bin:/opt/wine-stable/bin:${PATH}"

# 5) Utilisateur non-root
RUN useradd -m enshrouded
USER enshrouded
WORKDIR /home/enshrouded

# 6) Prefix Wine 64-bit + Win11 (fallback Win10)
ENV WINEDEBUG=-all
ENV WINEARCH=win64
ENV WINEPREFIX=/home/enshrouded/.wine
RUN wineboot -u || true && \
    (winetricks -q win11 || winetricks -q win10 || true)

# 7) Télécharger le serveur (binaire Windows) via SteamCMD
RUN ${STEAMCMDDIR}/steamcmd +@sSteamCmdForcePlatformType windows \
    +force_install_dir ${SERVERDIR} +login anonymous +app_update 2278520 +quit

# 8) Config serveur
COPY enshrouded_server.json ${SERVERDIR}/enshrouded_server.json

# 9) Travailler dans le dossier serveur + env XDG
WORKDIR /home/enshrouded/enshroudedserver
ENV XDG_RUNTIME_DIR=/tmp

# 10) Garantir les droits d'écriture
USER root
RUN chown -R enshrouded:enshrouded /home/enshrouded/enshroudedserver && \
    chmod -R u+rwX,g+rwX /home/enshrouded/enshroudedserver
USER enshrouded

# 11) Ports + lancement
EXPOSE 15636/tcp
EXPOSE 15637/udp
ENTRYPOINT ["wine", "./enshrouded_server.exe"]

ENV DEBIAN_FRONTEND=dialog
