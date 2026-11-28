#!/usr/bin/env python3
"""Re-serves one H.264 MPEG-TS UDP feed as RTSP and as a web page (HLS) on its own address.

  RTSP: rtsp://CAM_IP:554/cams   (also /cam/realmonitor, and RTSP on port 80)
  Web:  http://CAM_IP/

Settings come from the environment: CAM_IP, RTSP_UDP, HLS_UDP, WWW, WEB_PORT.
There is no password: use on a trusted home or office network only."""
import os, socket, threading, functools
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
import gi
gi.require_version("Gst", "1.0")
gi.require_version("GstRtspServer", "1.0")
from gi.repository import Gst, GstRtspServer, GLib

IP = os.environ["CAM_IP"]
WWW = os.environ["WWW"]
RTSP_UDP = os.environ["RTSP_UDP"]
HLS_UDP = os.environ["HLS_UDP"]
WEB_PORT = int(os.environ["WEB_PORT"])
Gst.init(None)

# --- RTSP for players and indoor monitors ---
RTSP_PIPE = (f"( udpsrc port={RTSP_UDP} buffer-size=4194304 caps=video/mpegts ! tsdemux ! "
             f"h264parse config-interval=1 ! rtph264pay name=pay0 pt=96 config-interval=1 )")
server = GstRtspServer.RTSPServer()
server.set_address(IP)
server.set_service("554")
fac = GstRtspServer.RTSPMediaFactory()
fac.set_launch(RTSP_PIPE)
fac.set_shared(True)
mp = server.get_mount_points()
mp.add_factory("/cams", fac)
mp.add_factory("/cam/realmonitor", fac)   # path some indoor monitors ask for
server.attach(None)

# --- HLS for TV / phone browsers ---
os.makedirs(WWW, exist_ok=True)
HLS_PIPE = (f"udpsrc port={HLS_UDP} buffer-size=4194304 caps=video/mpegts ! tsdemux ! h264parse ! "
            f"hlssink2 location={WWW}/seg%05d.ts playlist-location={WWW}/live.m3u8 "
            f"target-duration=2 playlist-length=4 max-files=8")
hls = None


def start_hls():
    """(Re)build the HLS pipeline from scratch; a restart of the sender can jam it."""
    global hls
    if hls is not None:
        hls.set_state(Gst.State.NULL)
    hls = Gst.parse_launch(HLS_PIPE)
    bus = hls.get_bus()
    bus.add_signal_watch()
    bus.connect("message", on_msg)
    hls.set_state(Gst.State.PLAYING)
    return False


def on_msg(bus, msg):
    if msg.type in (Gst.MessageType.ERROR, Gst.MessageType.EOS):
        why = msg.parse_error()[0].message if msg.type == Gst.MessageType.ERROR else "EOS"
        print("HLS pipeline stopped:", why, "- rebuilding in 3 s", flush=True)
        GLib.timeout_add_seconds(3, start_hls)


start_hls()


# --- port 80: web page + HLS, and RTSP pass-through for monitors that use port 80 ---
class Web(SimpleHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def end_headers(self):
        self.send_header("Cache-Control", "no-cache")
        self.send_header("Access-Control-Allow-Origin", "*")
        super().end_headers()


web = ThreadingHTTPServer(("127.0.0.1", WEB_PORT), functools.partial(Web, directory=WWW))
threading.Thread(target=web.serve_forever, daemon=True).start()


def pipe(a, b):
    try:
        while True:
            d = a.recv(65536)
            if not d:
                break
            b.sendall(d)
    except OSError:
        pass
    for x in (a, b):
        try:
            x.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass


def front(c):
    try:
        c.settimeout(10)
        head = c.recv(4096, socket.MSG_PEEK)
        c.settimeout(None)
        rtsp = b"RTSP/1.0" in head.split(b"\r\n", 1)[0]
        u = socket.create_connection((IP, 554) if rtsp else ("127.0.0.1", WEB_PORT))
    except OSError:
        c.close()
        return
    threading.Thread(target=pipe, args=(c, u), daemon=True).start()
    pipe(u, c)


def listen80():
    ls = socket.socket()
    ls.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    ls.bind((IP, 80))
    ls.listen(32)
    while True:
        c, _ = ls.accept()
        threading.Thread(target=front, args=(c,), daemon=True).start()


threading.Thread(target=listen80, daemon=True).start()
print(f"cams: rtsp://{IP}:554/cams  web: http://{IP}/", flush=True)
GLib.MainLoop().run()
