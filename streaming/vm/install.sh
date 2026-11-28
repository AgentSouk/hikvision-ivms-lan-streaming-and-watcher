#!/bin/sh
# Adds one stream on a Debian VM.
# Usage:   sudo ./install.sh NAME IP RTSP_UDP HLS_UDP WEB_PORT
# Example: sudo ./install.sh cam1 192.0.2.10 5004 5006 8091
set -eu
[ "$#" -eq 5 ] || { sed -n '2,4p' "$0"; exit 1; }
name=$1 ip=$2 rtsp=$3 hls=$4 web=$5
case $name in *[!A-Za-z0-9_-]*|'') echo "NAME may use letters, numbers, - and _ only"; exit 1;; esac
for p in "$rtsp" "$hls" "$web"; do
  case $p in *[!0-9]*|'') echo "Ports must be numbers"; exit 1;; esac
done
here=$(cd "$(dirname "$0")" && pwd)
ip -4 -o addr show | grep -qF " $ip/" || { echo "$ip is not on this machine yet; add it first (see README)."; exit 1; }
apt-get update
apt-get install -y python3-gi gir1.2-gstreamer-1.0 gir1.2-gst-rtsp-server-1.0 \
  gstreamer1.0-plugins-base gstreamer1.0-plugins-good gstreamer1.0-plugins-bad
install -d /opt/camrelay
install -m 755 "$here/camrelay.py" /opt/camrelay/
install -m 644 "$here/camrelay@.service" /etc/systemd/system/
install -d -o nobody -g nogroup "/opt/camrelay/www-$name"
install -m 644 "$here/index.html" "/opt/camrelay/www-$name/"
cat > "/opt/camrelay/$name.env" <<CONF
CAM_IP=$ip
RTSP_UDP=$rtsp
HLS_UDP=$hls
WWW=/opt/camrelay/www-$name
WEB_PORT=$web
CONF
systemctl daemon-reload
systemctl enable "camrelay@$name"
systemctl restart "camrelay@$name"
echo "Done: rtsp://$ip:554/cams and http://$ip/"
