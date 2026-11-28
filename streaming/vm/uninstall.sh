#!/bin/sh
# Removes one stream. Usage: sudo ./uninstall.sh NAME
set -eu
[ "$#" -eq 1 ] || { echo "Usage: $0 NAME"; exit 1; }
case $1 in *[!A-Za-z0-9_-]*|'') echo "Bad name"; exit 1;; esac
systemctl disable --now "camrelay@$1"
rm -rf "/opt/camrelay/www-$1" "/opt/camrelay/$1.env"
