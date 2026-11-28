# Broadcast the iVMS screen on your network

Unofficial; not affiliated with Hikvision.

A Windows PC captures its screen with ffmpeg and sends one stream per view (whole screen or crop) to a small Linux VM. The VM serves each one as RTSP and as a web page on its own address.

    Windows PC (iVMS) --UDP--> Debian VM --> rtsp://ADDRESS:554/cams
                                         --> http://ADDRESS/

**Status: untested as packaged.** Designed for Windows 10, Hyper-V and Debian 12; these scripts have not been installed from scratch.

**Security:** the streams have no password, and anyone on the network can watch. Use a trusted network and never forward these ports to the internet. The VM also accepts video from any device on the network, so another device could replace the picture; limit the UDP ports to the Windows PC with a firewall if that matters. Only broadcast cameras you are allowed to share.

## 1. Virtual machine
1. Create a Debian 12 VM (Hyper-V: connect it to an *External* switch). 2 vCPUs and 4 GB RAM are enough for four streams.
2. Give the VM one unused address per stream, outside your router's DHCP range, and make them permanent in its network settings. To try one temporarily: `sudo ip addr add ADDRESS/24 dev eth0`.
3. Copy the `vm` folder to it and run once per stream:

       sudo ./install.sh all  192.0.2.150 5004 5006 8090
       sudo ./install.sh cam1 192.0.2.151 5014 5016 8091
       sudo ./install.sh cam2 192.0.2.152 5024 5026 8092
       sudo ./install.sh cam3 192.0.2.153 5034 5036 8093

   `all` is the whole screen; `cam1` to `cam3` are one camera tile each.

   Use different names, UDP ports and web ports for each.

## 2. Windows PC
1. Download [ffmpeg](https://ffmpeg.org/download.html) (a build with libx264).
2. In `windows`, copy `settings.example.ps1` to `settings.ps1` and edit it.
3. Put iVMS in full screen, then run from the logged-in desktop:

       powershell -ExecutionPolicy Bypass -File Start-Cameras.ps1

4. To start it at logon, add a Task Scheduler task for that command, set to run only when the user is logged on.

Crops follow screen positions, not cameras: if the tiles are rearranged, the streams change too.

## Remove
On the VM: `sudo ./uninstall.sh NAME`. On Windows: close the window and delete your task.

The web page loads [hls.js](https://github.com/video-dev/hls.js) from a public CDN, so viewing in some browsers needs internet access.

See also: [the watcher](../watcher/README.md), which keeps iVMS full screen so the crops stay in place.
