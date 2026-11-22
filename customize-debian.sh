#!/bin/bash

DIRECTORIO_ORIGINAL="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"

cd /tmp

echo "=== Habilitando Debian Trixie Backports ==="

cat > /etc/apt/sources.list.d/trixie-backports.sources <<'EOF'
Types: deb
URIs: http://deb.debian.org/debian
Suites: trixie-backports
Components: main
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg
EOF

apt update

echo "=== Configurando sincronización horaria NTP ==="

timedatectl set-timezone America/Lima
apt install -y systemd-timesyncd util-linux-extra

mkdir -p /etc/systemd/timesyncd.conf.d
cat > /etc/systemd/timesyncd.conf.d/90-customize-debian.conf <<'EOF'
[Time]
NTP=0.debian.pool.ntp.org 1.debian.pool.ntp.org 2.debian.pool.ntp.org
FallbackNTP=pool.ntp.org
EOF

systemctl enable --now systemd-timesyncd
systemctl restart systemd-timesyncd

echo "=== Esperando respuesta NTP (hasta 90 segundos) ==="
ntp_confirmado=false
for (( intento=1; intento<=45; intento++ )); do
    paquetes=$(LC_ALL=C timedatectl timesync-status 2>/dev/null | awk '/Packet count:/ {print $3}')
    if [[ "$paquetes" =~ ^[0-9]+$ ]] && (( paquetes > 0 )); then
        ntp_confirmado=true
        break
    fi
    sleep 2
done

if [[ "$ntp_confirmado" == true ]] && \
   [[ "$(timedatectl show -p NTPSynchronized --value)" == yes ]]; then
    echo "=== NTP confirmado; actualizando reloj de hardware (UTC) ==="
    if [[ -x /usr/sbin/hwclock ]]; then
        /usr/sbin/hwclock --systohc --utc || echo "Aviso: no se pudo actualizar el RTC."
    else
        echo "Aviso: hwclock no está disponible incluso después de instalar util-linux-extra."
    fi
else
    echo "Aviso: no se confirmó una respuesta NTP nueva en 90 segundos."
    echo "El servicio seguirá intentando sincronizar; no se modificó el RTC."
fi

timedatectl status
timedatectl timesync-status || true

echo "=== Configuración horaria finalizada ==="

TARGET_USER="oky"
TARGET_HOME="/home/${TARGET_USER}"

apt update && apt upgrade -y && apt install -y \
linux-headers-$(uname -r) \
firmware-linux \
sudo \
mesa-utils \
net-tools \
dnsutils \
traceroute \
whois \
tcpdump \
libsecret-tools \
dconf-cli \
openjdk-21-jdk \
python3 \
python3-pip \
python3-venv \
python3-tk \
gir1.2-gsound-1.0 \
gstreamer1.0-opencv \
build-essential \
android-sdk-platform-tools \
zsh \
zsh-syntax-highlighting \
zsh-autosuggestions \
wget \
curl \
git \
gh \
jq \
unzip \
desktop-file-utils \
gdm3 \
gnome-text-editor \
gnome-console \
gnome-calculator \
gimp \
papers \
loupe \
showtime \
snapshot

pip3 install librosa --break-system-packages

wget -qO- https://dl.google.com/linux/linux_signing_key.pub \
| gpg --dearmor -o /etc/apt/keyrings/google-chrome.gpg

echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/google-chrome.gpg] \
https://dl.google.com/linux/chrome/deb/ stable main" \
> /etc/apt/sources.list.d/google-chrome.list

wget -qO- https://packages.microsoft.com/keys/microsoft.asc \
| gpg --dearmor -o /etc/apt/keyrings/microsoft.gpg

echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/microsoft.gpg] \
https://packages.microsoft.com/repos/code stable main" \
> /etc/apt/sources.list.d/vscode.list

wget -qO- https://www.virtualbox.org/download/oracle_vbox_2016.asc \
| gpg --dearmor -o /etc/apt/keyrings/virtualbox.gpg

echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/virtualbox.gpg] \
https://download.virtualbox.org/virtualbox/debian trixie contrib" \
> /etc/apt/sources.list.d/virtualbox.list

wget -qO- https://keys.anydesk.com/repos/DEB-GPG-KEY \
| gpg --dearmor -o /etc/apt/keyrings/anydesk.gpg

echo "deb [signed-by=/etc/apt/keyrings/anydesk.gpg] \
http://deb.anydesk.com/ all main" \
> /etc/apt/sources.list.d/anydesk.list

wget -qO- https://download.onlyoffice.com/GPG-KEY-ONLYOFFICE \
| gpg --dearmor -o /etc/apt/keyrings/onlyoffice.gpg

echo "deb [signed-by=/etc/apt/keyrings/onlyoffice.gpg] \
https://download.onlyoffice.com/repo/debian squeeze main" \
> /etc/apt/sources.list.d/onlyoffice.list

apt update && apt install -y \
google-chrome-stable \
onlyoffice-desktopeditors \
code \
virtualbox-7.2 \
anydesk

urls=(
"https://zoom.us/client/latest/zoom_amd64.deb"
"https://github.com/Friends-of-Apache-NetBeans/netbeans-installers/releases/download/nb29-sans/apache-netbeans_29-1_all.deb"
"https://archive.org/download/cisco-packet-tracer-901-mac-os-64bit/CiscoPacketTracer_901_Ubuntu_64bit.deb"
"https://raw.githubusercontent.com/oscargfloresb/customize-debian/refs/heads/main/pitivi_2023.03-2%2Bgtksink_amd64.deb"
"https://raw.githubusercontent.com/oscargfloresb/customize-debian/refs/heads/main/hercules_4.9.1-1_amd64.deb"
"https://raw.githubusercontent.com/oscargfloresb/customize-debian/refs/heads/main/pw3270_5.5.0_amd64.deb"
"https://raw.githubusercontent.com/oscargfloresb/customize-debian/refs/heads/main/decibels_48.0-1_amd64.deb"
)


for url in "${urls[@]}"; do

    file="$(basename "${url%%\?*}")"
    file="${file//%2B/+}"

    ruta_local="${DIRECTORIO_ORIGINAL}/${file}"
    ruta_tmp="/tmp/${file}"
    descargado=false

    echo "========================================"
    echo "Procesando: ${file}"

    if [[ -s "$ruta_local" ]]; then

        echo "Archivo encontrado localmente."
        archivo_instalacion="$ruta_local"

    elif [[ -s "$ruta_tmp" ]] &&
         dpkg-deb --info "$ruta_tmp" >/dev/null 2>&1; then

        echo "Archivo encontrado en /tmp."
        archivo_instalacion="$ruta_tmp"

    else

        echo "Archivo no encontrado."
        echo "Descargando en /tmp..."

        rm -f "$ruta_tmp"


        if ! wget -4 --inet4-only \
            --timeout=30 \
            --tries=3 \
            --retry-connrefused \
            -O "$ruta_tmp" "$url"; then

            echo "ERROR: No se pudo descargar ${file}"
            rm -f "$ruta_tmp"
            continue
        fi

        descargado=true
        archivo_instalacion="$ruta_tmp"
    fi

    if ! dpkg-deb --info "$archivo_instalacion" \
        >/dev/null 2>&1; then

        echo "ERROR: Paquete inválido: ${file}"
        continue
    fi

    echo "Instalando: ${file}"

    if ! DEBIAN_FRONTEND=noninteractive \
        apt install -y "$archivo_instalacion"; then

        echo "ERROR: Falló la instalación de ${file}"
        continue
    fi

    echo "Instalación finalizada: ${file}"

    if [[ "${file}" == CiscoPacketTracer_*_Ubuntu_64bit.deb ]]; then
        echo "=== Aceptando EULA de Cisco Packet Tracer ==="

        mkdir -p "${TARGET_HOME}/.local/.packettracer"

        cat > "${TARGET_HOME}/.local/.packettracer/eula-Cisco_Packet_Tracer_9.0.1" <<'EOF'
Cisco Packet Tracer Software License Agreement
 
DOWNLOADING, INSTALLING, OR USING THE CISCO PACKET TRACER SOFTWARE CONSTITUTES ACCEPTANCE OF THE CISCO END USER LICENSE AGREEMENT ("EULA" https://www.cisco.com/c/en/us/about/legal/cloud-and-software/end_user_license_agreement.html) AND THE SUPPLEMENTAL END USER LICENSE AGREEMENT FOR CISCO PACKET TRACER ("SEULA" https://www.cisco.com/c/dam/en_us/about/doing_business/legal/seula/cisco-packet-tracer-software.pdf). IF YOU DO NOT AGREE TO ALL OF THE TERMS OF THE EULA AND SEULA, THEN CISCO SYSTEMS, INC. ("CISCO") IS UNWILLING TO LICENSE THE SOFTWARE TO YOU AND YOU ARE NOT AUTHORIZED TO DOWNLOAD, INSTALL OR USE THE SOFTWARE.

EOF

        chown -R "${TARGET_USER}:${TARGET_USER}" "${TARGET_HOME}/.local/.packettracer"

        echo "EULA aceptado."

        echo "=== Eliminando launcher PTSA ==="

        rm -f /usr/share/applications/CiscoPacketTracerPtsa-*.desktop

        rm -f "${TARGET_HOME}/.local/share/applications/"CiscoPacketTracerPtsa-*.desktop

        update-desktop-database /usr/share/applications 2>/dev/null || true

        if [[ -d "${TARGET_HOME}/.local/share/applications" ]]; then
            update-desktop-database "${TARGET_HOME}/.local/share/applications" 2>/dev/null || true
        fi

        echo "=== Packet Tracer configurado ==="
    fi

    if [[ "$descargado" == true ]]; then
        echo "Eliminando archivo descargado: ${ruta_tmp}"
        rm -f -- "$ruta_tmp"
    fi

done

echo "=== Configurando capacidades de red para Hercules ==="

apt install -y libcap2-bin

setcap cap_net_admin+ep /usr/bin/hercules
setcap cap_net_admin+ep /usr/bin/hercifc

echo "=== Capacidades configuradas ==="

getcap /usr/bin/hercules
getcap /usr/bin/hercifc


github_install_latest_deb() {
    local owner repo match
    local arch url file

    arch="$(dpkg --print-architecture)"

    while (( $# >= 3 )); do
        owner="$1"
        repo="$2"
        match="$3"

        shift 3

        echo "Descargando ${owner}/${repo}..."

        url=$(
            curl -fsSL \
                "https://api.github.com/repos/${owner}/${repo}/releases?per_page=20" |
            jq -r \
                --arg arch "$arch" \
                --arg match "$match" '
                .[]
                | .assets[]
                | select(
                    (.name | endswith(".deb")) and
                    (.name | contains($match)) and
                    (
                        (.name | contains("_" + $arch + ".deb")) or
                        (.name | contains("-" + $arch + ".deb")) or
                        (.name | contains("_all.deb"))
                    )
                )
                | .browser_download_url
                ' |
            head -n1
        )

        if [[ -z "$url" ]]; then
            echo "No se encontró un paquete para ${owner}/${repo}"
            continue
        fi

        echo "URL encontrada: $url"

        file="/tmp/$(basename "$url")"

        wget -q --show-progress -O "$file" "$url"

        DEBIAN_FRONTEND=noninteractive dpkg -i "$file" || \
        DEBIAN_FRONTEND=noninteractive apt install -fy

        rm -f "$file"
    done
}

github_install_latest_deb \
raspberrypi rpi-imager rpi-imager_ \
obsidianmd obsidian-releases obsidian

if [[ ! -d /etc/skel/.oh-my-zsh ]]; then
git clone https://github.com/ohmyzsh/ohmyzsh.git /etc/skel/.oh-my-zsh
fi

wget -O /etc/skel/.oh-my-zsh/themes/debian-shell.zsh-theme \
https://raw.githubusercontent.com/oscargfloresb/customize-debian/refs/heads/main/debian-shell.zsh-theme

cat > /etc/skel/.zshrc <<'EOF'
export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="debian-shell"

plugins=(
git
)

source $ZSH/oh-my-zsh.sh

source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
EOF

if [[ ! -d /root/.oh-my-zsh ]]; then
cp -r /etc/skel/.oh-my-zsh /root/
fi

cp /etc/skel/.zshrc /root/.zshrc

mkdir -p /root/.oh-my-zsh/themes

cp /etc/skel/.oh-my-zsh/themes/debian-shell.zsh-theme \
/root/.oh-my-zsh/themes/

chsh -s /usr/bin/zsh root

for home in /home/*; do
user="$(basename "$home")"

[[ ! -d "$home" ]] && continue

if [[ ! -d "$home/.oh-my-zsh" ]]; then
cp -r /etc/skel/.oh-my-zsh "$home/"
fi

cp /etc/skel/.zshrc "$home/.zshrc"

mkdir -p "$home/.oh-my-zsh/themes"

cp /etc/skel/.oh-my-zsh/themes/debian-shell.zsh-theme \
"$home/.oh-my-zsh/themes/"

chown -R "$user:$user" "$home/.oh-my-zsh"
chown "$user:$user" "$home/.zshrc"

chsh -s /usr/bin/zsh "$user"
done

mkdir -p /usr/share/images/custom
mkdir -p /usr/share/gnome-shell/extensions
mkdir -p /etc/dconf/profile
mkdir -p /etc/dconf/db/local.d

wget -q -O /usr/share/images/custom/desktop-grub.png \
https://raw.githubusercontent.com/oscargfloresb/customize-debian/main/desktop-grub.png

wget -q -O /usr/share/images/custom/desktop-background \
https://raw.githubusercontent.com/oscargfloresb/customize-debian/main/desktop-background

wget -q -O /tmp/tilingshell@ferrarodomenico.com.zip \
https://github.com/domferr/tilingshell/releases/latest/download/tilingshell@ferrarodomenico.com.zip

unzip -oq /tmp/tilingshell@ferrarodomenico.com.zip \
-d /usr/share/gnome-shell/extensions/tilingshell@ferrarodomenico.com

echo "=== Compilando esquemas de Tiling Shell ==="

glib-compile-schemas \
/usr/share/gnome-shell/extensions/tilingshell@ferrarodomenico.com/schemas

rm -f /tmp/tilingshell@ferrarodomenico.com.zip

cat > /etc/dconf/profile/user <<'EOF'
user-db:user
system-db:local
EOF

cat > /etc/dconf/db/local.d/00-gnome-desktop <<'EOF'
[org/gnome/shell]
enabled-extensions=['tilingshell@ferrarodomenico.com']

[org/gnome/desktop/background]
picture-uri='file:///usr/share/images/custom/desktop-background'
picture-uri-dark='file:///usr/share/images/custom/desktop-background'
picture-options='zoom'

[org/gnome/desktop/screensaver]
picture-uri='file:///usr/share/images/custom/desktop-background'
lock-enabled=true
lock-delay=uint32 0

[org/gnome/desktop/session]
idle-delay=uint32 300

[org/gnome/settings-daemon/plugins/power]
sleep-inactive-ac-type='nothing'
sleep-inactive-battery-type='nothing'
power-button-action='interactive'

[org/gnome/desktop/wm/preferences]
button-layout=':minimize,maximize,close'

[org/gnome/Console]
theme='auto'
EOF

dconf update

archive=".backup-$(date +'%Y%m%d%H%M%S')"

sed -i"${archive}" 's|^WALLPAPER=.*|WALLPAPER=/usr/share/images/custom/desktop-grub.png|' /usr/share/desktop-base/ceratopsian-theme/grub/grub_background.sh

sed -i"${archive}" 's/managed=false/managed=true/g' /etc/NetworkManager/NetworkManager.conf

sed -i"${archive}" '13d;14d' /etc/network/interfaces

update-grub

cat > /etc/udisks2/mount_options.conf <<'EOF'
[defaults]
ntfs_drivers=ntfs
EOF

echo "=== Instalando/comprobando Waydroid ==="
if ! dpkg-query -W -f='${Status}' waydroid 2>/dev/null | grep -qx 'install ok installed'; then
    apt update || exit 1
    apt install -t trixie-backports -y waydroid || exit 1
fi
waydroid --version || exit 1

: "${DIRECTORIO_ORIGINAL:?Define DIRECTORIO_ORIGINAL antes de cd /tmp}"
LOCAL_DIR="$(realpath "$DIRECTORIO_ORIGINAL")" || exit 1
EXTRA_DIR="/etc/waydroid-extra/images"

if [[ -s /var/lib/waydroid/waydroid.cfg && \
      -s /var/lib/waydroid/images/system.img && \
      -s /var/lib/waydroid/images/vendor.img ]]; then
    echo "Waydroid ya está inicializado: se conservan las imágenes existentes."
else
    local_system="$LOCAL_DIR/system.img"
    local_vendor="$LOCAL_DIR/vendor.img"
    selected_system=""
    selected_vendor=""
    temp_dir=""

    if [[ -s "$local_system" && -s "$local_vendor" ]]; then
        echo "Encontrado par IMG local; comprueba que ambas imágenes sean compatibles."
        selected_system="$local_system"
        selected_vendor="$local_vendor"
    else
        echo "Buscando pares ZIP locales Android TV x86_64 VANILLA/MAINLINE..."
        shopt -s nullglob
        candidates=("$LOCAL_DIR"/lineage-*-VANILLA-waydroid_tv_x86_64-system.zip)
        shopt -u nullglob
        best_key=""
        best_sys=""
        best_ven=""
        for syszip in "${candidates[@]}"; do
            base="${syszip##*/}"
            if [[ "$base" =~ ^lineage-([0-9]+\.[0-9]+)-([0-9]{8})-VANILLA-waydroid_tv_x86_64-system\.zip$ ]]; then
                version="${BASH_REMATCH[1]}"
                date="${BASH_REMATCH[2]}"
                venzip="$LOCAL_DIR/lineage-${version}-${date}-MAINLINE-waydroid_tv_x86_64-vendor.zip"
                [[ -s "$venzip" ]] || continue
                key="${date}-${version}"
                if [[ -z "$best_key" || "$key" > "$best_key" ]]; then
                    best_key="$key"
                    best_sys="$syszip"
                    best_ven="$venzip"
                fi
            fi
        done

        if [[ -n "$best_sys" ]]; then
            echo "Comprobando integridad ZIP: $best_sys y $best_ven"
            if unzip -tq "$best_sys" >/dev/null && unzip -tq "$best_ven" >/dev/null; then
                sys_entry="$(unzip -Z -1 "$best_sys" | grep -E '(^|/)system\.img$' | head -n1)"
                ven_entry="$(unzip -Z -1 "$best_ven" | grep -E '(^|/)vendor\.img$' | head -n1)"
                if [[ -n "$sys_entry" && -n "$ven_entry" ]]; then
                    temp_dir="$(mktemp -d /tmp/waydroid-images.XXXXXX)" || exit 1
                    echo "Extrayendo imágenes en $temp_dir"
                    if unzip -p "$best_sys" "$sys_entry" > "$temp_dir/system.img" && \
                       unzip -p "$best_ven" "$ven_entry" > "$temp_dir/vendor.img" && \
                       [[ -s "$temp_dir/system.img" && -s "$temp_dir/vendor.img" ]]; then
                        selected_system="$temp_dir/system.img"
                        selected_vendor="$temp_dir/vendor.img"
                    else
                        echo "Advertencia: falló la extracción local; se usará OTA."
                    fi
                else
                    echo "Advertencia: ZIP sin system.img/vendor.img; se usará OTA."
                fi
            else
                echo "Advertencia: ZIP corrupto; se usará OTA."
            fi
        fi
    fi

    if [[ -n "$selected_system" && -n "$selected_vendor" ]]; then
        echo "=== Inicializando Waydroid con imágenes locales ==="
        mkdir -p "$EXTRA_DIR" || exit 1
        install -m 0644 "$selected_system" "$EXTRA_DIR/system.img" || exit 1
        install -m 0644 "$selected_vendor" "$EXTRA_DIR/vendor.img" || exit 1
        waydroid init -f -i "$EXTRA_DIR" || exit 1
    else
        echo "=== Sin par local válido; inicializando desde OTA Android TV ==="
        waydroid init \
            -c https://waydroid-atv.github.io/ota/a16-tv/system \
            -v https://waydroid-atv.github.io/ota/a16-tv/vendor \
            -r lineage -s VANILLA || exit 1
    fi
    if [[ -n "$temp_dir" ]]; then rm -rf -- "$temp_dir"; fi
fi

echo "=== Estado de Waydroid ==="
waydroid status || true


usermod -aG sudo ${TARGET_USER}
usermod -aG vboxusers ${TARGET_USER}
usermod -aG dialout ${TARGET_USER}

echo "=== Corrigiendo permisos del usuario ${TARGET_USER} ==="

mkdir -p \
    "${TARGET_HOME}/.local/share" \
    "${TARGET_HOME}/.local/state" \
    "${TARGET_HOME}/.config" \
    "${TARGET_HOME}/.cache"

chown -R "${TARGET_USER}:${TARGET_USER}" \
    "${TARGET_HOME}/.local" \
    "${TARGET_HOME}/.config" \
    "${TARGET_HOME}/.cache"

echo "=== Configurando KVM Intel para evitar conflictos con VirtualBox ==="
echo "blacklist kvm_intel" | sudo tee /etc/modprobe.d/kvm-intel-blacklist.conf

apt update
apt install --no-install-recommends -y obs-studio

echo "=== Personalización de Debian finalizada ==="
